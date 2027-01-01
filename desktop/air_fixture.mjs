import {randomBytes,randomUUID} from 'node:crypto';
import express from 'express';
import Database from 'better-sqlite3';
import {installPhones} from './provision/phones.mjs';
const db=new Database(':memory:');
db.exec(`CREATE TABLE users(id TEXT PRIMARY KEY, name TEXT, email TEXT UNIQUE, state TEXT, created_at TEXT, updated_at TEXT, devices INTEGER DEFAULT 0);
 CREATE TABLE servers(id TEXT PRIMARY KEY,name TEXT,country TEXT,code TEXT);
 INSERT INTO servers VALUES('a','Тестовый сервер','Netherlands','NL');
 CREATE TABLE wireguard_peers(id TEXT PRIMARY KEY,name TEXT,server_id TEXT,address TEXT,status TEXT,created_at TEXT,protocol TEXT,public_key TEXT,source TEXT,user_id TEXT);`);
const app=express();app.use(express.json());
const api=installPhones(app,db,(_q,r)=>r.sendStatus(403),()=>true,()=>({}),undefined,null,{managed:()=>true,busy:new Set(),recount:()=>{},remove:async()=>{throw Error('offline')}});
const key=()=>randomBytes(32).toString('base64');
app.post('/issue',(_q,res)=>{
 const phone=db.prepare('SELECT * FROM phones').get();
 if(!phone?.label.startsWith('Windows · '))return res.sendStatus(400);
 for(const protocol of ['wg','awg']){
  const awg=protocol==='awg',address=awg?'10.8.1.3':'10.77.0.3',pub=api.nextKey(phone.id),id=randomUUID();
  db.prepare("INSERT INTO wireguard_peers VALUES(?,?,'a',?,'active','now',?,?,'iphone','u')").run(id,protocol,address,protocol,pub);
  api.assign({id,publicKey:pub},phone,{endpoint:'192.0.2.1:51820',wg_public_key:key()},awg?{hostName:'192.0.2.2',port:5858,server_pub_key:key(),psk_key:key(),client_ip:address,
  Jc:'5',Jmin:'15',Jmax:'65',S1:'32',S2:'21',S3:'12',S4:'8',H1:'101-120',H2:'201-220',H3:'301-320',H4:'401-420',HeaderProtectionKey:key(),RekeyAfterTime:'120',RekeyTimeout:'5',RejectAfterTime:'180',KeepaliveTimeout:'10',MaxHandshakeAttempts:'20',DisableCookies:'off',RandomTrailers:'off'}:null);
 }
 res.sendStatus(200);
});
app.get('/check',(_q,r)=>r.sendStatus(db.prepare("SELECT count(*) n FROM phone_profiles WHERE received IS NOT NULL").get().n===2?200:409));
const listener=app.listen(0,'127.0.0.1',()=>console.log(listener.address().port));
setTimeout(()=>process.exit(),30000).unref();
