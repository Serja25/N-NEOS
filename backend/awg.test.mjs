import {test} from 'node:test';
import assert from 'node:assert/strict';
import {randomBytes} from 'node:crypto';
import {inflateSync} from 'node:zlib';
import {spawnSync} from 'node:child_process';
import fs from 'node:fs';
import {awgProfile, awgScript, parseAwg} from './provision/awg.mjs';

const key=()=>randomBytes(32).toString('base64');
const server=key(), pub=key(), psk=key(), priv=key(), header=key();
const params={Jc:4,Jmin:10,Jmax:50,S1:12,S2:12,S3:12,S4:12,H1:1,H2:2,H3:3,H4:4,I1:'<r 10>',HeaderProtectionKey:header,
  RekeyAfterTime:'100-120',RekeyTimeout:'3-7',RejectAfterTime:'150-180',KeepaliveTimeout:'5-15',MaxHandshakeAttempts:'15-20',RandomTrailers:'on',DisableCookies:'on'};
const lines=Object.entries(params).map(([k,v])=>k+'='+v).join('\n');
const response=['SERVER',server,'5858',lines,'USED',key()+' 10.8.1.254/32','AllowedIPs = 10.8.1.2/32'].join('\n');
const info=parseAwg(response,['10.8.1.253']);
test('exclude existing and pending addresses, reject conflicting networks',()=>{
  assert.equal(info.address,'10.8.1.252');
  assert.throws(()=>parseAwg(response.replace('/32','/24'),[]));
  assert.throws(()=>parseAwg(response.replace(header,'x'),[]));
  assert.throws(()=>awgScript('add',{addr:"10.8.1.3'"}));
});
test('router .conf and AmneziaVPN mobile QR match',()=>{
  const args=[info,'192.0.2.1',priv,pub,psk];
  const router=awgProfile(...args,false);
  assert.equal(router.qr,undefined);
  assert.ok(router.config.includes('Endpoint = 192.0.2.1:5858'));
  assert.ok(router.config.includes('HeaderProtectionKey = '+header));
  assert.ok(router.config.includes('I1 = <r 10>'));
  const location={country:'Netherlands',code:'NL'};
  const buf=Buffer.from(awgProfile(...args,true,location).qr,'base64url');
  assert.equal(buf.readUInt16BE(),1984);
  const data=JSON.parse(inflateSync(buf.subarray(12)));
  const client=JSON.parse(data.containers[0].awg.last_config);
  assert.equal(client.config,router.config);
  assert.deepEqual(client.neosServerLocation,location);
});
test('shell with mock interface, add, duplicate, revoke and preserve external peer',()=>{
 const script=fs.readFileSync(new URL('./provision/awg.sh', import.meta.url),'utf8').replace(/\r/g,'').replace('/opt/amnezia/awg/awg0.conf','"$dir/awg.conf"');
 const harness= `set -eu
dir=$(mktemp -d)
trap 'rm -f "$dir/awg.conf" "$dir/start"; rmdir "$dir"' EXIT
cat > "$dir/awg.conf" <<'END'
[Interface]
${lines}
[Peer]
PublicKey = ${key()}
AllowedIPs = 10.8.1.2/32
END
cp "$dir/awg.conf" "$dir/start"
wg(){
 case "$3" in
 public-key) echo '${server}';;
 listen-port) echo 5858;;
 allowed-ips) echo 'old 10.8.1.2/32';;
 peer) if [ "$5" = preshared-key ]; then read -r p; test "$p" = '${psk}'; fi;;
 *) exit 99;; esac
}
ip(){ echo 'inet 10.8.1.0/24'; }
pub='${pub}'; expected='${server}'; addr=10.8.1.252; psk='${psk}'; port=5858
run(){ (
op=$1
${script}
); }
run info
run add
grep -Fq "$pub" "$dir/awg.conf"
if run add; then exit 90; fi
run remove
diff -B "$dir/start" "$dir/awg.conf"
run remove
`;
 const run=spawnSync(process.platform==='win32'?'C:/Program Files/Git/bin/bash.exe':'bash',['-s'],{input:harness,encoding:'utf8'});
 assert.equal(run.status,0,run.stderr);
});
