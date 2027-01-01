import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {createHash} from 'node:crypto';
import express from 'express';
import {installUpdates} from './provision/android-updates.mjs';

for (const platform of ['android','ios','windows']) test('Private distribution and QR access: '+platform,async t=>{
  const ios=platform==='ios';
  const pc=platform==='windows';
  const base=pc?'windows-update':ios?'ios-update':'update';
  const dir=fs.mkdtempSync(join(tmpdir(), 'neos-updates-'));
  const app=express();app.use(express.json());
  const guard=token=>(req,res,next)=>req.get('authorization')===token?(req.admin={id:1},next()):res.sendStatus(401);
  const offered=installUpdates(app,dir,guard('admin'),guard('phone'),()=>true,platform);
  const server=app.listen(0,'127.0.0.1');
  t.after(()=>server.close());
  await new Promise(resolve=>server.once('listening',resolve));
  const url='http://127.0.0.1:'+server.address().port+'/api/';
  const sha256=createHash('sha256').update('test').digest('hex');
  fs.writeFileSync(dir+'/'+platform+'-22'+(pc?'.msi':ios?'.ipa':'.apk'),'test');
  fs.writeFileSync(dir+'/'+platform+'-release.json',JSON.stringify({signature:Buffer.alloc(64).toString('base64'),ru:'Тест',en:'Test',sha256,size:4,version:'1.0.6',build:22}));
  const change=async action=>(await fetch(url+'admin/'+platform,{method:'POST',headers:{authorization:'admin','content-type':'application/json'},body:JSON.stringify({action,sha256})})).json();
  const download=()=>fetch(url+'v1/phones/'+base+'/22',{headers:{authorization:'phone'}});
  assert.equal((await fetch(url+'admin/'+platform)).status,401);
  const meta=async()=> (await (await fetch(url+'v1/phones/windows-update',{headers:{authorization:'phone'}})).json()).data;
  if(pc){
    assert.equal((await fetch(url+'v1/phones/windows-update')).status,401);
    assert.deepEqual(await meta(),{});
  }
  assert.equal((await download()).status,404);
  assert.equal((await change('enable')).data.enabled,true);
  assert.equal(offered().build,22);
  if(pc)assert.deepEqual(await meta(),offered());
  assert.equal((await fetch(url+'v1/phones/'+base+'/22')).status,401);
  assert.equal(await (await download()).text(),'test');
  const qr=(await change('qr')).data;
  assert.ok(qr.qr.startsWith('data:image/png'));
  const temp=url+qr.url.split('/api/')[1];
  assert.equal(await (await fetch(temp)).text(),'test');
  await change('disable');
  if(pc)assert.deepEqual(await meta(),{});
  assert.equal((await fetch(temp)).status,404);
  assert.equal((await download()).status,404);
});
