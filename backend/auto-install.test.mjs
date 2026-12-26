import test from 'node:test';
import assert from 'node:assert/strict';
import {spawnSync} from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {parseAwg} from './provision/awg.mjs';
import {DatabaseSync} from 'node:sqlite';

const source=fs.readFileSync(new URL('./provision/wireguard-install.sh',import.meta.url),'utf8').replace(/\r/g,'');
const bash=process.platform==='win32'?'C:/Program Files/Git/bin/bash.exe':'bash';
function mock({awg=5858,auto=1,used='',existing='',fail=false}={}){
 const script=source.replace('__WG_PORT__','28761').replace('__AWG_PORT__',String(awg)).replace('__AUTO__',String(auto))
  .replace('source /etc/os-release','ID=ubuntu; VERSION_ID=24.04')
  .replace('$(cat /proc/1/comm)','systemd').replace('$(cat /proc/sys/net/ipv4/ip_forward)','0')
  .replaceAll('/root/', './root/').replaceAll('/usr/local/', './usr/local/')
  .replaceAll('/usr/bin/python3', 'mock_python').replace('__CONTROL_ID__','test')
  .replace('-c /dev/net/tun','-e fake-tun').replaceAll('/etc/','./etc/').replaceAll('/run/','./run/');
 const harness=`set -eu
d=$(mktemp -d)
cd "$d"
trap 'rm -f root/.ssh/authorized_keys usr/local/lib/neos-control/issue.py usr/local/lib/neos-control/awg.sh; rmdir usr/local/lib/neos-control usr/local/lib usr/local usr root/.ssh root 2>/dev/null || true; rm -f run/neos-test.ready fake-tun run/neos-install.lock etc/wireguard/neos0.conf etc/sysctl.d/90-neos-wireguard.conf etc/neos/awg/awg0.conf etc/neos/awg/start.sh; rmdir etc/neos/awg etc/neos etc/sysctl.d etc/wireguard etc run 2>/dev/null || true; cd ..; rmdir "$d" || true' EXIT
mkdir -p etc/wireguard etc/sysctl.d run root/.ssh
mock_python(){ if [[ "$2" != "-c" ]]; then cat >/dev/null; echo '{"result": "SERVER"}'; fi; }
touch run/neos-test.ready
touch fake-tun
${existing?'touch etc/wireguard/neos0.conf':''}
id(){ echo 0; }
flock(){ :; }
install(){ test -d "$4"; }
ip(){ if [[ "$*" == *default* ]];then echo "default dev eth0";fi; }
apt-get(){ echo PACKAGES >&3; }
sysctl(){ :; }
systemctl(){ if [[ "${fail}" == true && "$*" == *'--now wg-quick@neos0'* && "$1" == enable ]];then echo FAILED_START >&3; return 1;fi; }
wg(){ case "$*" in 'show interfaces') :;; *listen-port) echo "$WG_PORT";; *) echo 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=';; esac; }
iptables(){ :; }
ss(){ if [[ " ${used} " == *" \${3#*:} "* ]];then echo taken;fi; }
docker(){ case "$1" in create) echo mock;; exec) if [[ "$*" == *listen-port* ]];then echo "$AWG_PORT";fi;; esac; }
exec 3>&1
set +e
(
${script}
)
rc=$?
if [[ -f etc/neos/awg/awg0.conf ]];then
 printf 'AWG_TEST\\nSERVER\\nAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=\\n'
 awk '/ListenPort/{print $3} /Jc = /{p=1}p{gsub(" = ","=");print}' etc/neos/awg/awg0.conf
 echo USED
elif [[ ! -f etc/wireguard/neos0.conf ]];then echo ROLLBACK_OK; fi
exit "$rc"
`;
 const result=spawnSync(bash,['-s'],{input:harness,encoding:'utf8',timeout:45000});
 assert.ifError(result.error);
 return result;
}
function outcome(result){
 assert.equal(result.status,0,result.stderr);
 return JSON.parse(Buffer.from(result.stdout.match(/NEOS_RESULT:(.+)/)[1],'base64'));
}
test('both protocols, automatic fallback, ready to create first AWG peer',()=>{
 const r=mock({used:'28761 5858'});
 const d=outcome(r);
 assert.equal(d.port,5859);assert.equal(d.awgPort,5860);
 assert.equal(parseAwg(r.stdout.split('AWG_TEST\n')[1],[]).port,5860);
});
test('WG only',()=>{
 const r=mock({awg:0});
 assert.equal(outcome(r).awgPort,0);
 assert.doesNotMatch(r.stdout,/AWG_TEST/);
});
test('manual conflict and existing config stop before package installation',()=>{
 for(const r of [mock({auto:0,used:'5858'}),mock({existing:'yes'})]){
  assert.equal(r.status,1,r.stderr);assert.match(r.stderr,/NEOS_ERROR/);assert.doesNotMatch(r.stdout,/PACKAGES/);
 }
});
test('failed service removes newly generated VPN configuration',()=>{
 const r=mock({fail:true});assert.equal(r.status,1,r.stderr);assert.match(r.stdout,/FAILED_START/);assert.match(r.stdout,/ROLLBACK_OK/);
});
test('both ports saved to sqlite on new and migrated servers',()=>{
 const db=new DatabaseSync(':memory:');
 const src=fs.readFileSync(new URL('./server.mjs',import.meta.url),'utf8');
 const schema=src.match(/CREATE TABLE IF NOT EXISTS servers \([\s\S]*?\n  \);/)[0];
 db.exec(schema);
 db.exec("ALTER TABLE servers ADD COLUMN awg_port INTEGER");
 const sql=src.slice(src.search(/result\s*=\s*await provisionVpn\(/)).match(/INSERT INTO servers\([\s\S]*?\)`/)[0].slice(0,-1);
 db.prepare(sql).run('id','name','country','DE','192.0.2.1:28761','192.0.2.1',22,'root','fingerprint','neos0','test',28761,5858,'now','now','now');
 assert.equal(db.prepare('SELECT awg_port FROM servers').get().awg_port,5858);
 db.close();
});

test('SSH provisioning renders selected ports, validates host and requires success',async()=>{
 const src=fs.readFileSync(new URL('./server.mjs',import.meta.url),'utf8');
 const fn=src.slice(src.indexOf('function provisionVpn('),src.indexOf('async function runAwg('));
 const {EventEmitter}=await import('node:events');
 let script;
 class Session extends EventEmitter{
   connect(options){assert.ok(!options.hostVerifier('other',(value)=>value));assert.ok(options.hostVerifier('known',value=>value));this.emit('ready');}
   end(){}
 }
 const remote=async (client,cmd,input,timeout,password,onOutput)=>{
   if(cmd==='id -u')return {code:0,stdout:'0'};
   assert.equal(cmd,'bash -s');
   script=input;
   const details={interface:'neos0',publicKey:Buffer.alloc(32,1).toString('base64'),port:28761,awgPort:5858};
   onOutput('NEOS_CONTROL:'+details.publicKey+'\n');
   return {code:0,stdout:'NEOS_RESULT:'+Buffer.from(JSON.stringify(details)).toString('base64')};
 };
 const provision=Function('Client','runRemoteCommand','sshFingerprint','fs','installerPath','path','here','controlRequest',fn+';return provisionVpn;')(Session,remote,x=>x,fs,new URL('./provision/wireguard-install.sh',import.meta.url),path,path.dirname(fileURLToPath(import.meta.url)),async (server,op)=>{
   assert.equal(server.id,'test');assert.equal(op,'check');return 'ready';
 });
 const args={serverId:'test',controlPublic:'mock-public',host:'192.0.2.1',sshPort:22,username:'root',password:'fake-password',fingerprint:'known',wgPort:28761,awgPort:5858,autoPorts:true};
 assert.equal((await provision(args)).awgPort,5858);
 assert.ok(script.includes('WG_PORT=28761')&&script.includes('AWG_PORT=5858')&&script.includes('AUTO=1'));
 assert.ok(!script.includes(args.password));
 await assert.rejects(provision({...args,autoPorts:false,awgPort:5859}),/порты/);
});
