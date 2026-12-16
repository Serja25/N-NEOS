import crypto from 'node:crypto';
import QRCode from 'qrcode';

export function smtp(env){
  if(!env.SITE_SMTP_HOST||!env.SITE_SMTP_USER||!env.SITE_SMTP_PASSWORD)return null;
  let transport;
  return async(email,code)=>{
    const port=Number(env.SITE_SMTP_PORT||465);
    if(![465,587].includes(port))throw Error();
    const {default:mail}=await import('nodemailer');
    transport??=mail.createTransport({host:env.SITE_SMTP_HOST,port,secure:port===465,requireTLS:true,
      tls:{minVersion:'TLSv1.2'},connectionTimeout:8000,greetingTimeout:8000,socketTimeout:15000,
      auth:{user:env.SITE_SMTP_USER,pass:env.SITE_SMTP_PASSWORD}});
    const result=await transport.sendMail({from:{name:'НЕОСЬ',address:env.SITE_SMTP_FROM||env.SITE_SMTP_USER},
      to:{address:email},subject:'Код входа в НЕОСЬ',
      text:'Код входа в НЕОСЬ — '+code+'. Срок действия 10 минут. Никому его не сообщайте. Если вы не запрашивали код, проигнорируйте письмо.'});
    if(!result.accepted?.length)throw Error();
  };
}

export function installSite({app,db,limit,keys,address,managed,issue,phones,owner,recount,activity,env=process.env,deliver=smtp(env)}){
  db.exec("CREATE TABLE IF NOT EXISTS site_profiles(uid TEXT PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,peer TEXT UNIQUE REFERENCES wireguard_peers(id) ON DELETE SET NULL,secret BLOB);"+
    "CREATE TRIGGER IF NOT EXISTS site_revoke AFTER UPDATE OF status ON wireguard_peers WHEN NEW.status='revoked' BEGIN UPDATE site_profiles SET secret=NULL WHERE peer=NEW.id; END;"+
    "CREATE TRIGGER IF NOT EXISTS site_forget BEFORE DELETE ON wireguard_peers BEGIN UPDATE site_profiles SET secret=NULL WHERE peer=OLD.id; END;");
  const master=Buffer.from(env.SITE_PROFILE_KEY||'','base64');
  const pending=new Map(),busy=new Set();
  const fail=(res,status,message)=>res.status(status).json({message});
  const digest=(id,code)=>crypto.createHmac('sha256',master).update('site-code/'+id+'/'+code).digest();
  function seal(aad,value){
    const iv=crypto.randomBytes(12),c=crypto.createCipheriv('aes-256-gcm',master,iv);
    c.setAAD(Buffer.from(aad));
    const data=Buffer.concat([c.update(value,'utf8'),c.final()]);
    return Buffer.concat([iv,c.getAuthTag(),data]);
  }
  function open(aad,secret){
    const b=Buffer.from(secret),c=crypto.createDecipheriv('aes-256-gcm',master,b.subarray(0,12));
    c.setAAD(Buffer.from(aad));c.setAuthTag(b.subarray(12,28));
    return Buffer.concat([c.update(b.subarray(28)),c.final()]).toString('utf8');
  }
  app.use('/api/site',(req,res,next)=>{
    res.set('Cache-Control','no-store');
    if(!req.is('application/json'))return fail(res,415,'Нужен JSON.');
    if(!deliver||master.length!==32||!env.SITE_VPN_HOST)return fail(res,503,'Регистрация пока закрыта. Отправка кодов ещё не настроена.');
    next();
  });
  const hour=3600000;
  app.post('/api/site/start',async(req,res)=>{
    const email=typeof req.body?.email==='string'?req.body.email.trim().toLowerCase():'';
    if(email.length>160||!/^[a-z0-9._%+-]{1,64}@[a-z0-9-]+(?:\.[a-z0-9-]+)*\.[a-z]{2,63}$/.test(email)||email.includes('..'))
      return fail(res,400,'Проверьте адрес почты.');
    for(const [k,v] of pending)if(v.until<=Date.now())pending.delete(k);
    if(!limit('site-start/'+req.ip,12,hour)||!limit('site-minute/'+email,1,60000)||!limit('site-mail/'+email,5,hour)||!limit('site-total',120,hour))
      return fail(res,429,'Слишком много запросов. Подождите перед повторной отправкой.');
    const challenge=crypto.randomBytes(24).toString('base64url');
    const code=String(crypto.randomInt(1000000)).padStart(6,'0');
    try{await deliver(email,code)}catch{return fail(res,503,'Не удалось доставить письмо. Повторите позже.')}
    for(const [k,v] of pending)if(v.email===email)pending.delete(k);
    pending.set(challenge,{email,login:req.body.login===true,hash:digest(challenge,code),until:Date.now()+600000,tries:5});
    res.json({ok:true,challenge});
  });
  app.post('/api/site/verify',async(req,res)=>{
    if(!limit('site-verify/'+req.ip,45,hour))return fail(res,429,'Превышено число попыток.');
    const {challenge,code}=req.body||{},record=pending.get(challenge);
    if(!record||record.until<=Date.now())return fail(res,400,'Код недействителен. Запросите новый.');
    if(--record.tries===0)pending.delete(challenge);
    if(typeof code!=='string'||!/^\d{6}$/.test(code)||!crypto.timingSafeEqual(record.hash,digest(challenge,code)))
      return fail(res,400,record.tries?'Неверный код. Проверьте письмо.':'Запросите новый код.');
    pending.delete(challenge);
    const {email}=record;
    if(busy.has(email))return fail(res,409,'Профиль уже создаётся.');
    busy.add(email);
    try{
      const existing=db.prepare('SELECT * FROM users WHERE email=?').get(email);
      if(existing?.state==='disabled')return fail(res,403,'Доступ отключён администратором.');
      const saved=existing&&db.prepare('SELECT a.*,p.status,p.user_id,s.name FROM site_profiles a LEFT JOIN wireguard_peers p ON p.id=a.peer LEFT JOIN servers s ON s.id=p.server_id WHERE a.uid=?').get(existing.id);
      if(saved){
        if(!saved.secret||saved.status!=='active'||saved.user_id!==existing.id)
          return fail(res,409,'Профиль отозван или недоступен. Обратитесь к администратору.');
        const config=open(saved.uid+'/'+saved.peer+'/'+email,saved.secret);
        return await present(saved.peer,saved.uid,saved.name,config,res);
      }
      if(record.login)return fail(res,404,'Профиль сайта не найден. Выберите «Получить доступ».');
      if(existing&&db.prepare("SELECT 1 FROM wireguard_peers WHERE user_id=?").get(existing.id))
        return fail(res,409,'У вас уже есть профиль от администратора. Используйте его или свяжитесь с администратором.');
      const server=db.prepare("SELECT * FROM servers WHERE ssh_host=? AND status='online' AND provisioned_at IS NOT NULL").get(env.SITE_VPN_HOST);
      if(!server||!managed(server)||!server.wg_public_key)return fail(res,503,'Сервер подключения временно недоступен.');
      const peer=crypto.randomUUID(),addr=address(server.id);
      const {privateKey,publicKey}=keys();
      const claim=crypto.randomBytes(32).toString('base64url');
      const config=['[Interface]','PrivateKey = '+privateKey,'Address = '+addr+'/32','DNS = 1.1.1.1','',
        '[Peer]','PublicKey = '+server.wg_public_key,'Endpoint = '+server.endpoint,
        'AllowedIPs = 0.0.0.0/0, ::/0','PersistentKeepalive = 25','# NEOS-QR: '+claim,''].join('\n');
      const uid=db.transaction(()=>{
        const u=owner(email.split('@')[0],email,false).user;
        db.prepare("UPDATE users SET email_verified=1,state='active' WHERE id=?").run(u.id);
        db.prepare("INSERT INTO wireguard_peers(id,server_id,name,device_type,address,public_key,status,created_at,user_id,source,protocol) VALUES(?,?,'НЕОСЬ · Сайт','mobile',?,?,'pending',?,?,'qr','wg')").run(peer,server.id,addr,publicKey,new Date().toISOString(),u.id);
        phones.issueQr(peer,claim);
        db.prepare('INSERT INTO site_profiles(uid,peer,secret) VALUES(?,?,?)').run(u.id,peer,seal(u.id+'/'+peer+'/'+email,config));
        return u.id;
      })();
      try{
        await issue(server,'wg',{pub:publicKey,addr});
      }catch{
        const listed=await issue(server,'wg-status',{}).catch(()=>null);
        if(!listed?.includes('NEOS_HANDSHAKES')||!listed.includes('NEOS_TRANSFERS'))throw Error('unknown');
        if(!listed.split(/\s+/).includes(publicKey)){
          db.transaction(()=>{
            db.prepare('DELETE FROM site_profiles WHERE peer=?').run(peer);
            db.prepare("DELETE FROM wireguard_peers WHERE id=? AND status='pending'").run(peer);
          })();
          throw Error('unavailable');
        }
      }
      db.transaction(()=>{
        db.prepare("UPDATE wireguard_peers SET status='active' WHERE id=?").run(peer);
        recount(uid);activity('Выдан профиль через сайт',server.name);
      })();
      return await present(peer,uid,server.name,config,res);
    }catch{return fail(res,503,'Профиль временно недоступен. Обратитесь к администратору.')}
    finally{busy.delete(email)}
  });
  async function present(peer,uid,server,config,res){
    const qr=await QRCode.toDataURL(config,{width:440,margin:4});
    if(!db.prepare("SELECT 1 FROM wireguard_peers w JOIN users u ON u.id=w.user_id WHERE w.id=? AND u.id=? AND w.status='active' AND u.state='active'").get(peer,uid))
      return fail(res,409,'Доступ изменился.');
    return res.json({ok:true,server,config,qr});
  }
}
