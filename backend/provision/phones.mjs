import {installUpdates} from './android-updates.mjs';
import {randomBytes, randomUUID, createHash, createCipheriv, createPublicKey, generateKeyPairSync, diffieHellman, hkdfSync} from 'node:crypto';

// Seal AWG parameters for one pre-registered iPhone key. No client private key on the server.
function sealAwg(peer, settings) {
  const recipient = createPublicKey({format:'jwk',key:{
    kty:'OKP',crv:'X25519',x:Buffer.from(peer.publicKey,'base64').toString('base64url'),
  }});
  const ephemeral = generateKeyPairSync('x25519');
  const shared = diffieHellman({privateKey:ephemeral.privateKey,publicKey:recipient});
  const key = hkdfSync('sha256',shared,peer.id,'neos/awg-air/v1',32);
  const nonce = randomBytes(12);
  const cipher = createCipheriv('aes-256-gcm',key,nonce);
  const ciphertext = Buffer.concat([cipher.update(JSON.stringify(settings),'utf8'),cipher.final()]);
  return Buffer.concat([Buffer.from(ephemeral.publicKey.export({format:'jwk'}).x,'base64url'),
    nonce,ciphertext,cipher.getAuthTag()]).toString('base64');
}

const digest = value => createHash('sha256').update(value).digest('hex');
const validKey = key => typeof key === 'string' && /^[A-Za-z0-9+/]{42}[AEIMQUYcgkosw048]=$/.test(key)
  && Buffer.from(key, 'base64').some(Boolean);
const fail = (res, status, message) => res.status(status).json({error: {message}});

function validEmail(value) {
  if (value.length > 254 || !/^[^\s@<>\x00-\x1f\x7f]+@[^\s@<>\x00-\x1f\x7f]+\.[^\s@<>\x00-\x1f\x7f]+$/.test(value)) return false;
  const [name, domain] = value.split('@');
  return name.length <= 64 && !name.startsWith('.') && !name.endsWith('.') &&
    !value.includes('..') && domain.split('.').every(part =>
      part.length && part.length <= 63 && /^[\p{L}\p{N}-]+$/u.test(part) &&
      !part.startsWith('-') && !part.endsWith('-'));
}

export function installPhones(app, db, requireAdmin, allowOperation, parseOwner, locate = () => ({}), updateDir = null, removal = null) {
  db.exec(`
    CREATE TABLE IF NOT EXISTS phones (
      id TEXT PRIMARY KEY, label TEXT NOT NULL, owner_name TEXT NOT NULL, email TEXT NOT NULL,
      code_hash TEXT UNIQUE, expires INTEGER NOT NULL, token_hash TEXT UNIQUE, seen INTEGER
    );
    CREATE TABLE IF NOT EXISTS phone_keys (
      pub TEXT PRIMARY KEY, phone TEXT NOT NULL REFERENCES phones(id) ON DELETE CASCADE
    );
    CREATE TABLE IF NOT EXISTS phone_profiles (
      peer TEXT PRIMARY KEY REFERENCES wireguard_peers(id) ON DELETE CASCADE,
      pub TEXT UNIQUE NOT NULL REFERENCES phone_keys(pub) ON DELETE CASCADE,
      endpoint TEXT NOT NULL, server_key TEXT NOT NULL, received INTEGER
    );
  `);
  if (!db.pragma('table_info(phone_profiles)').some(c => c.name === 'awg_box')) {
    db.exec('ALTER TABLE phone_profiles ADD COLUMN awg_box TEXT');
  }
  // A device registration is not an account login. A supplied email is only
  // a contact address. Profiles are still delivered by phone ID and key.
  if (!db.pragma('table_info(phones)').some(c => c.name === 'origin')) {
    db.exec("ALTER TABLE phones ADD COLUMN origin TEXT NOT NULL DEFAULT 'code'");
  }
  db.exec(`CREATE TABLE IF NOT EXISTS phone_qr_claims (
    peer TEXT PRIMARY KEY REFERENCES wireguard_peers(id) ON DELETE CASCADE,
    claim_hash TEXT NOT NULL UNIQUE,
    phone TEXT REFERENCES phones(id) ON DELETE SET NULL,
    scanned_at INTEGER, account TEXT REFERENCES users(id) ON DELETE SET NULL,
    device TEXT, client TEXT, server_name TEXT, country TEXT, city TEXT
  );
  CREATE INDEX IF NOT EXISTS phone_keys_by_phone ON phone_keys(phone);
  CREATE INDEX IF NOT EXISTS phones_by_email ON phones(email);`);

  const validKeys = keys => Array.isArray(keys) && keys.length === 8 &&
    keys.every(validKey) && new Set(keys).size === keys.length;
  const registerKeys = (id, keys) => {
    const insert = db.prepare('INSERT INTO phone_keys(pub,phone) VALUES (?,?)');
    for (const pub of keys) insert.run(pub, id);
  };

  function contact(email, name) {
    // Never rename, activate, authenticate or otherwise change an existing user.
    const now = new Date().toISOString();
    db.prepare(`INSERT INTO users (id,name,email,state,created_at,updated_at)
      VALUES (?,?,?,'pending',?,?) ON CONFLICT(email) DO NOTHING`)
      .run(randomUUID(), name, email, now, now);
    return db.prepare('SELECT id,state FROM users WHERE email=?').get(email);
  }

  // Backfill older code-paired iPhones even if no profile was sent yet.
  db.transaction(() => {
    const missing = db.prepare(`SELECT p.email,p.owner_name FROM phones p
      LEFT JOIN users u ON u.email=p.email WHERE p.token_hash IS NOT NULL AND u.id IS NULL
      ORDER BY p.seen`).all();
    for (const phone of missing) contact(phone.email, phone.owner_name);
  })();

  const conflict = () => { throw new Error('registration-conflict'); };
  const enroll = db.transaction(({hash, email, publicKeys, origin, claim, address, platform}) => {
    let phone = db.prepare('SELECT id,label,email,owner_name FROM phones WHERE token_hash=?').get(hash);
    if (!phone) {
      if (!email || !validKeys(publicKeys)) conflict();
      const id = randomUUID();
      const name = email.split('@')[0].slice(0, 64);
      const kind = platform === 'android' ? 'Android' : platform === 'ios' ? 'iPhone' : 'НЕОСЬ';
      const label = kind + ' · ' + id.slice(0, 8).toUpperCase();
      phone = {id, label, email, owner_name:name};
      db.prepare(`INSERT INTO phones(id,label,owner_name,email,expires,token_hash,seen,origin)
        VALUES (?,?,?,?,0,?,?,?)`).run(id,label,name,email,hash,Date.now(),origin);
      registerKeys(id, publicKeys);
    } else if (email && email !== phone.email) {
      conflict();
    }
    const user = contact(phone.email, phone.owner_name);
    if (user.state === 'disabled') conflict();
    if (claim) {
      const row = db.prepare(`SELECT c.peer,c.phone,c.scanned_at,w.user_id,s.name AS server_name
        FROM phone_qr_claims c JOIN wireguard_peers w ON w.id=c.peer JOIN servers s ON s.id=w.server_id
        WHERE c.claim_hash=? AND w.status='active' AND w.source='qr'
          AND w.protocol='wg' AND w.device_type='mobile'`).get(digest(claim));
      if (!row || (row.scanned_at && row.phone !== phone.id) ||
          (row.user_id && row.user_id !== user.id)) conflict();
      if (!row.scanned_at) {
        const {country,city} = locate(address);
        const device = phone.label + (phone.label.includes(phone.id.slice(0,8).toUpperCase())
          ? '' : ' · ' + phone.id.slice(0,8).toUpperCase());
        const client = platform === 'ios' ? 'НЕОСЬ для iPhone' :
          platform === 'android' ? 'НЕОСЬ для Android' : 'НЕОСЬ';
        db.prepare(`UPDATE phone_qr_claims SET phone=?,scanned_at=?,account=?,device=?,
          client=?,server_name=?,country=?,city=? WHERE peer=?`)
          .run(phone.id, Date.now(), user.id, device, client, row.server_name, country ?? null, city ?? null, row.peer);
        db.prepare('UPDATE wireguard_peers SET user_id=? WHERE id=? AND user_id IS NULL')
          .run(user.id,row.peer);
        db.prepare(`UPDATE users SET devices=(SELECT count(*) FROM wireguard_peers
          WHERE user_id=? AND status='active'),updated_at=? WHERE id=?`)
          .run(user.id,new Date().toISOString(),user.id);
      }
    }
    db.prepare('UPDATE phones SET seen=? WHERE id=?').run(Date.now(),phone.id);
    return {label:phone.label, device:phone.id.slice(0,8).toUpperCase()};
  });

  app.post('/api/v1/phones/enroll', (req,res) => {
    if (!allowOperation('enroll:'+req.ip,20,600000)) return fail(res,429,'Повторите через 10 минут.');
    const token = /^Bearer ([A-Za-z0-9_-]{43})$/.exec(req.get('authorization')||'')?.[1];
    if (!token) return fail(res,401,'Нужен ключ устройства.');
    const {email:raw, publicKeys, origin, claim, platform} = req.body || {};
    const email = typeof raw === 'string' ? raw.trim().toLowerCase() : '';
    if (!['email','qr'].includes(origin) ||
        (claim != null && (origin !== 'qr' || typeof claim !== 'string' || !/^[A-Za-z0-9_-]{43}$/.test(claim))) ||
        (raw !== undefined && (!validEmail(email) || !validKeys(publicKeys))) ||
        (raw === undefined && (origin !== 'qr' || publicKeys !== undefined))) {
      return fail(res,400,'Проверьте адрес почты и QR-код.');
    }
    const hash = digest(token);
    if (!email && !db.prepare('SELECT 1 FROM phones WHERE token_hash=?').get(hash)) {
      return fail(res,401,'Привязка отключена.');
    }
    try {
      return res.json({data:enroll({hash,email,publicKeys,origin,claim,address:req.ip,platform})});
    } catch (error) {
      if (error.message === 'registration-conflict' || error.code?.startsWith('SQLITE_CONSTRAINT')) {
        return fail(res,409,'Не удалось привязать устройство. Проверьте почту и QR-код у администратора.');
      }
      console.error('Phone registration failed',error.code || 'database error');
      return fail(res,500,'Не удалось сохранить привязку.');
    }
  });

  const cleanup = () => db.prepare('DELETE FROM phones WHERE token_hash IS NULL AND expires<=?').run(Date.now());
  // Mobile clients accept at most eight spare keys. Keep surplus keys in storage.
  const keys = db.prepare(`SELECT k.pub FROM phone_keys k LEFT JOIN phone_profiles p ON k.pub=p.pub
    WHERE k.phone=? AND p.peer IS NULL LIMIT 8`);
  const active = db.prepare('SELECT id,label,owner_name,email,seen FROM phones WHERE id=? AND token_hash IS NOT NULL');
  app.post('/api/admin/phones', requireAdmin, (req,res) => {
    cleanup();
    let owner;
    try { owner = parseOwner(req.body || {}); } catch { return fail(res,400,'Укажите имя и email владельца.'); }
    const label = String(req.body.label || '').trim();
    if (!label || label.length>60) return fail(res,400,'Укажите название iPhone.');
    const code = randomBytes(6).toString('hex').toUpperCase();
    const expires = Date.now()+600000;
    const id = randomUUID();
    db.prepare('INSERT INTO phones(id,label,owner_name,email,code_hash,expires) VALUES (?,?,?,?,?,?)')
      .run(id,label,owner.ownerName,owner.ownerEmail,digest(code),expires);
    res.status(201).json({data:{id,code,expires}});
  });
  app.get('/api/admin/phones', requireAdmin, (_req,res) => {
    cleanup();
    const rows = db.prepare('SELECT id,label,owner_name,email,seen,origin FROM phones WHERE token_hash IS NOT NULL ORDER BY seen DESC').all();
    res.json({data:rows.map(phone=>({...phone,available:keys.all(phone.id).length}))});
  });
  app.delete('/api/admin/phones/:id',requireAdmin,(req,res)=>{
    const remaining = db.prepare(`SELECT 1 FROM phone_keys k JOIN phone_profiles p ON k.pub=p.pub
      JOIN wireguard_peers w ON w.id=p.peer WHERE k.phone=? AND w.status!='revoked'`).get(req.params.id);
    if (remaining) return fail(res,409,'Сначала отзовите все действующие профили этого iPhone на серверах.');
    db.prepare('DELETE FROM phones WHERE id=?').run(req.params.id);
    res.json({data:true});
  });
  app.post('/api/v1/phones/pair',(req,res)=>{
    if (!allowOperation('phone:'+req.ip,12,600000)) return fail(res,429,'Повторите через 10 минут.');
    const {code,token,publicKeys} = req.body || {};
    if (typeof code!=='string' || !/^[0-9A-F]{12}$/.test(code) ||
        typeof token!=='string' || !/^[A-Za-z0-9_-]{43}$/.test(token) ||
        !validKeys(publicKeys)) return fail(res,400,'Проверьте код и ключи.');
    const hash=digest(token);
    const previous=db.prepare('SELECT label FROM phones WHERE token_hash=?').get(hash);
    if (previous) return res.json({data:previous});
    const phone=db.prepare('SELECT id,label,email,owner_name FROM phones WHERE code_hash=? AND expires>?').get(digest(code),Date.now());
    if (!phone) return fail(res,403,'Код неверный, использован или истёк.');
    try {
      db.transaction(()=>{
        db.prepare('UPDATE phones SET token_hash=?,code_hash=NULL,seen=? WHERE id=?').run(hash,Date.now(),phone.id);
        registerKeys(phone.id,publicKeys);
        if (contact(phone.email, phone.owner_name).state === 'disabled') conflict();
      })();
    } catch { return fail(res,409,'Ключи уже использованы. Создайте новую привязку.'); }
    res.json({data:{label:phone.label}});
  });
  function auth(req,res,next) {
    const token=/^Bearer ([A-Za-z0-9_-]{43})$/.exec(req.get('authorization')||'')?.[1];
    const phone=token && db.prepare('SELECT id,label,email FROM phones WHERE token_hash=?').get(digest(token));
    if (!phone) return fail(res,401,'Привязка отключена.');
    req.phone=phone;
    next();
  }
  const iosOffered = updateDir ? installUpdates(app, updateDir, requireAdmin, auth, allowOperation, 'ios') : () => ({});
  const offered = updateDir ? installUpdates(app, updateDir, requireAdmin, auth, allowOperation) : () => ({});
  app.delete('/api/v1/phones/profiles/:peer',auth,async(req,res)=>{
    res.set('Cache-Control','no-store');
    res.once('finish',()=>{if(res.statusCode>=400)console.warn('Phone revocation failed',res.statusCode);});
    if (!allowOperation('phone-revoke:'+req.phone.id, 12, 60000)) return fail(res,429,'Повторите позже.');
    const peer=db.prepare(`SELECT w.* FROM phone_profiles p JOIN phone_keys k ON k.pub=p.pub
      JOIN wireguard_peers w ON w.id=p.peer AND w.public_key=p.pub
      WHERE k.phone=? AND p.peer=? AND w.source='iphone'`).get(req.phone.id,req.params.peer);
    if(!peer) return fail(res,404,'Профиль не найден.');
    if(peer.status==='revoked') return res.json({data:{revoked:true}});
    const server=db.prepare('SELECT * FROM servers WHERE id=?').get(peer.server_id);
    if(peer.status!=='active'||!server||!removal||!removal.managed(server)||
       !['wg','awg'].includes(peer.protocol)||removal.busy.has(peer.user_id))
      return fail(res,409,'Отзыв сейчас недоступен.');
    removal.busy.add(peer.user_id);
    try {
      await removal.remove(server,peer);
      db.transaction(()=>{
        db.prepare("UPDATE wireguard_peers SET status='revoked',revoked_at=? WHERE id=? AND status='active' AND public_key=?")
          .run(new Date().toISOString(),peer.id,peer.public_key);
        removal.recount(peer.user_id);
      })();
      res.json({data:{revoked:true}});
    } catch {
      fail(res,502,'Сервер не подтвердил отзыв.');
    } finally { removal.busy.delete(peer.user_id); }
  });
  app.get('/api/v1/phones/profiles',auth,(req,res)=>{
    res.set('Cache-Control','no-store');
    const supportsAwg = req.get('X-Neos-Awg') === '1';
    const profiles=db.prepare(`SELECT p.peer AS id,p.awg_box,p.pub,p.endpoint,p.server_key,w.name,w.address,s.name AS server,s.country AS server_country,s.code AS server_country_code
      FROM phone_profiles p JOIN phone_keys k ON k.pub=p.pub JOIN wireguard_peers w ON w.id=p.peer
      JOIN servers s ON s.id=w.server_id WHERE k.phone=? AND w.status='active' AND (p.awg_box IS NULL OR ?=1) ORDER BY w.created_at DESC`).all(req.phone.id,Number(supportsAwg));
    db.prepare('UPDATE phones SET seen=? WHERE id=?').run(Date.now(),req.phone.id);
    res.json({data:{androidUpdate:offered(),iosUpdate:iosOffered(),label:req.phone.label, email:req.phone.email,
      device:req.phone.id.slice(0,8).toUpperCase(), profiles, available:keys.all(req.phone.id).length}});
  });
  app.post('/api/v1/phones/received',auth,(req,res)=>{
    const ids=req.body?.ids;
    const extra=req.body?.publicKeys ?? [];
    if (!Array.isArray(extra) || extra.length>8 || !extra.every(validKey)) return fail(res,400,'Некорректные ключи.');
    if (!Array.isArray(ids)||ids.some(i=>typeof i!=='string')) return fail(res,400,'Некорректный список.');
    const mark=db.prepare(`UPDATE phone_profiles SET received=? WHERE received IS NULL AND peer=?
      AND pub IN (SELECT pub FROM phone_keys WHERE phone=?)`);
    db.transaction(()=>{
      for (const peer of ids) mark.run(Date.now(),peer,req.phone.id);
      const add=db.prepare('INSERT OR IGNORE INTO phone_keys(pub,phone) VALUES (?,?)');
      const room=Math.max(0,8-keys.all(req.phone.id).length);
      for (const pub of extra.slice(0,room)) add.run(pub,req.phone.id);
    })();
    res.json({data:true});
  });
  return {
    issueQr(peerId, claim) {
      db.prepare('INSERT INTO phone_qr_claims(peer,claim_hash) VALUES (?,?)').run(peerId,digest(claim));
    },
    qrStatus(peerId) {
      return db.prepare('SELECT scanned_at,device,client,server_name,country,city FROM phone_qr_claims WHERE peer=?').get(peerId);
    },
    withPhones(users) {
      const byEmail = new Map(users.map(user => [user.email,user]));
      for (const user of users) { user.phones = []; user.activations = []; }
      const byId = new Map(users.map(user => [user.id, user]));
      const scans = db.prepare(`SELECT c.account,c.device,c.scanned_at,c.client,c.server_name,c.country,c.city,w.name AS profile
        FROM phone_qr_claims c JOIN wireguard_peers w ON w.id=c.peer
        WHERE c.scanned_at IS NOT NULL AND c.account IS NOT NULL ORDER BY c.scanned_at DESC`).all();
      for (const {account,...scan} of scans) byId.get(account)?.activations.push(scan);
      const devices = db.prepare(`SELECT id,label,email,origin FROM phones
        WHERE token_hash IS NOT NULL ORDER BY id`).all();
      for (const {email,...device} of devices) byEmail.get(email)?.phones.push(device);
      return users;
    },
    recipient(id) { return typeof id==='string' && active.get(id); },
    nextKey(id) {
      const pub=keys.get(id)?.pub;
      if (!pub) throw new Error('Откройте НЕОСЬ на iPhone для обновления ключей и повторите отправку.');
      return pub;
    },
    assign(peer,phone,server,awg=null) {
      if (!active.get(phone.id)) throw new Error('Привязка отменена.');
      db.prepare('INSERT INTO phone_profiles(peer,pub,endpoint,server_key,awg_box) VALUES (?,?,?,?,?)')
        .run(peer.id,peer.publicKey,awg ? awg.hostName+':'+awg.port : server.endpoint,
          awg ? awg.server_pub_key : server.wg_public_key,awg ? sealAwg(peer,awg) : null);
    },
    status(id) {
      return db.prepare('SELECT p.received,f.label FROM phone_profiles p JOIN phone_keys k ON p.pub=k.pub JOIN phones f ON f.id=k.phone WHERE peer=?').get(id);
    }
  };
}
