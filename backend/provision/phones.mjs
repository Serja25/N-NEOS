import {randomBytes, randomUUID, createHash} from 'node:crypto';

const digest = value => createHash('sha256').update(value).digest('hex');
const validKey = key => typeof key === 'string' && /^[A-Za-z0-9+/]{42}[AEIMQUYcgkosw048]=$/.test(key)
  && Buffer.from(key, 'base64').some(Boolean);
const fail = (res, status, message) => res.status(status).json({error: {message}});

export function installPhones(app, db, requireAdmin, allowOperation, parseOwner) {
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
  const cleanup = () => db.prepare('DELETE FROM phones WHERE token_hash IS NULL AND expires<=?').run(Date.now());
  const keys = db.prepare(`SELECT k.pub FROM phone_keys k LEFT JOIN phone_profiles p ON k.pub=p.pub
    WHERE k.phone=? AND p.peer IS NULL`);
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
    const rows = db.prepare('SELECT id,label,owner_name,email,seen FROM phones WHERE token_hash IS NOT NULL ORDER BY seen DESC').all();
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
        !Array.isArray(publicKeys) || publicKeys.length!==8 || !publicKeys.every(validKey) ||
        new Set(publicKeys).size!==8) return fail(res,400,'Проверьте код и ключи.');
    const hash=digest(token);
    const previous=db.prepare('SELECT label FROM phones WHERE token_hash=?').get(hash);
    if (previous) return res.json({data:previous});
    const phone=db.prepare('SELECT id,label FROM phones WHERE code_hash=? AND expires>?').get(digest(code),Date.now());
    if (!phone) return fail(res,403,'Код неверный, использован или истёк.');
    try {
      db.transaction(()=>{
        db.prepare('UPDATE phones SET token_hash=?,code_hash=NULL,seen=? WHERE id=?').run(hash,Date.now(),phone.id);
        const insert=db.prepare('INSERT INTO phone_keys(pub,phone) VALUES (?,?)');
        for (const pub of publicKeys) insert.run(pub,phone.id);
      })();
    } catch { return fail(res,409,'Ключи уже использованы. Создайте новую привязку.'); }
    res.json({data:{label:phone.label}});
  });
  function auth(req,res,next) {
    const token=/^Bearer ([A-Za-z0-9_-]{43})$/.exec(req.get('authorization')||'')?.[1];
    const phone=token && db.prepare('SELECT id,label FROM phones WHERE token_hash=?').get(digest(token));
    if (!phone) return fail(res,401,'Привязка отключена.');
    req.phone=phone;
    next();
  }
  app.get('/api/v1/phones/profiles',auth,(req,res)=>{
    const profiles=db.prepare(`SELECT p.peer AS id,p.pub,p.endpoint,p.server_key,w.name,w.address,s.name AS server
      FROM phone_profiles p JOIN phone_keys k ON k.pub=p.pub JOIN wireguard_peers w ON w.id=p.peer
      JOIN servers s ON s.id=w.server_id WHERE k.phone=? AND w.status='active' ORDER BY w.created_at DESC`).all(req.phone.id);
    db.prepare('UPDATE phones SET seen=? WHERE id=?').run(Date.now(),req.phone.id);
    res.json({data:{label:req.phone.label,profiles,available:keys.all(req.phone.id).length}});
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
    recipient(id) { return typeof id==='string' && active.get(id); },
    nextKey(id) {
      const pub=keys.get(id)?.pub;
      if (!pub) throw new Error('Откройте НЕОСЬ на iPhone для обновления ключей и повторите отправку.');
      return pub;
    },
    assign(peer,phone,server) {
      if (!active.get(phone.id)) throw new Error('Привязка отменена.');
      db.prepare('INSERT INTO phone_profiles(peer,pub,endpoint,server_key) VALUES (?,?,?,?)')
        .run(peer.id,peer.publicKey,server.endpoint,server.wg_public_key);
    },
    status(id) {
      return db.prepare('SELECT p.received,f.label FROM phone_profiles p JOIN phone_keys k ON p.pub=k.pub JOIN phones f ON f.id=k.phone WHERE peer=?').get(id);
    }
  };
}
