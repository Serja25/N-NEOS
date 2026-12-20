import fs from 'node:fs';
import path from 'node:path';
import {randomBytes,createHash} from 'node:crypto';
import QRCode from 'qrcode';

export function installUpdates(app, dir, admin, auth, limit) {
  const links=new Map();
  const marker=path.join(dir,'android-published.json');
  const release=path.join(dir,'android-release.json');
  function current(){
    if(!fs.existsSync(release))return null;
    const {version,build,size,sha256}=JSON.parse(fs.readFileSync(release,'utf8'));
    if(!Number.isSafeInteger(build)||build<1||!/^\d+\.\d+\.\d+$/.test(version)||
      !Number.isSafeInteger(size)||size<=0||size>250*1024*1024||!/^[a-f0-9]{64}$/.test(sha256))return null;
    const file=path.join(dir,'android-'+build+'.apk');
    if(!fs.existsSync(file)||fs.statSync(file).size!==size)return null;
    return {version,build,size,sha256};
  }
  function offered() {
    const info=current();
    return info && fs.existsSync(marker) && fs.readFileSync(marker,'utf8')===info.sha256 ? info : {};
  }
  function send(res,info){
    res.set({'Cache-Control':'private, no-store','X-Content-Type-Options':'nosniff','Referrer-Policy':'no-referrer'});
    res.type('application/vnd.android.package-archive');
    return res.download(path.join(dir,'android-'+info.build+'.apk'),'NEOS-Android-'+info.version+'-'+info.build+'.apk');
  }
  app.get('/api/admin/android',admin,(req,res)=>{
    const info=current();
    res.set('Cache-Control','no-store').json({data:{info,enabled:!!offered().build}});
  });
  app.post('/api/admin/android',admin,async(req,res)=>{
    const info=current();
    const fail=(status,message)=>res.status(status).json({error:{message}});
    if(!info||req.body?.sha256!==info.sha256)return fail(409,'Обновите информацию о сборке.');
    if(!limit('android-update:'+req.admin.id,40,3600000))return fail(429,'Попробуйте позже.');
    res.set('Cache-Control','no-store');
    if(req.body.action==='disable'){
      links.clear();
      if(fs.existsSync(marker))fs.unlinkSync(marker);
      return res.json({data:{enabled:false}});
    }
    if(req.body.action==='enable'){
      const hash=createHash('sha256');
      for await(const part of fs.createReadStream(path.join(dir,'android-'+info.build+'.apk')))hash.update(part);
      if(hash.digest('hex')!==info.sha256)return fail(409,'Контрольная сумма APK не совпала.');
      fs.writeFileSync(marker,info.sha256,{mode:0o600});
      return res.json({data:{enabled:true}});
    }
    if(req.body.action!=='qr'||!offered().build)return fail(409,'Сначала включите выдачу обновления.');
    for(const [key,val] of links)if(val.until<=Date.now())links.delete(key);
    const token=randomBytes(24).toString('base64url');
    const url='https://150.251.143.107/api/android/download/'+token;
    const qr=await QRCode.toDataURL(url,{width:320,margin:4});
    links.set(token,{until:Date.now()+900000,hash:info.sha256});
    return res.json({data:{url,qr}});
  });
  app.get('/api/android/download/:token',(req,res)=>{
    const item=links.get(req.params.token),info=offered();
    if(!item||item.until<=Date.now()||info.sha256!==item.hash)return res.sendStatus(404);
    return send(res,info);
  });
  app.get('/api/v1/phones/update/:build',auth,(req,res)=>{
    const info=offered();
    if(!info.build||req.params.build!==String(info.build))return res.sendStatus(404);
    return send(res,info);
  });
  return offered;
}
