import fs from 'node:fs';
import {deflateSync} from 'node:zlib';
import {isIPv4} from 'node:net';

const shell = fs.readFileSync(new URL('./awg.sh', import.meta.url),'utf8').replace(/\r/g,'');
const key = /^[A-Za-z0-9+/]{43}=$/;
export function awgScript(op, args = {}) {
  if (!['info','add','remove','status'].includes(op)) throw Error('AWG operation');
  const assignments = ['op='+op];
  for (const [k,v] of Object.entries(args)) {
    const ok = k==='addr' ? isIPv4(v) && v.startsWith('10.8.1.') :
      k==='port' ? /^\d{1,5}$/.test(v) : ['pub','psk','expected'].includes(k) && key.test(v);
    if (!ok) throw Error('AWG parameters');
    assignments.push(k+"='"+v+"'");
  }
  return "set -eu\nexec 9>/run/neos-awg.lock\nflock -w 6 9\ndocker exec -i amnezia-awg2 sh -s <<'NEOSEND'\n"+
    assignments.join('\n')+'\n'+shell+'\nNEOSEND\n';
}

export function parseAwg(text, reserved) {
  const fail=()=>{throw Error('Не удалось проверить AmneziaWG 3.1 и адреса сети 10.8.1.0/24.');};
  const [head,taken]=text.trimStart().split('\nUSED\n');
  const [marker,server,rawPort,...params]=head.split('\n');
  const port=Number(rawPort);
  if(marker!=='SERVER'|| !key.test(server)||!Number.isInteger(port)||port<1||port>65535||taken===undefined)fail();
  const fields={};
  for(const entry of params){
    const m=/^(Jc|Jmin|Jmax|S[1-4]|H[1-4]|I[1-5]|HeaderProtectionKey|ContentPaddingAddition|RekeyAfterTime|RekeyTimeout|RejectAfterTime|KeepaliveTimeout|MaxHandshakeAttempts|RandomTrailers|DisableCookies)=([ -~]{1,2048})$/.exec(entry);
    if(!m||fields[m[1]])fail();
    fields[m[1]]=m[2];
  }
  for(const k of 'Jc Jmin Jmax S1 S2 S3 S4 RekeyAfterTime RekeyTimeout RejectAfterTime KeepaliveTimeout MaxHandshakeAttempts'.split(' ')){
    if(!/^\d+(-\d+)?$/.test(fields[k]))fail();
  }
  if(!key.test(fields.HeaderProtectionKey)||!['on','off'].includes(fields.DisableCookies)||!['on','off'].includes(fields.RandomTrailers))fail();
  for(let n=1;n<=4;n++)fields['H'+n]??=String(n);
  const used=new Set(reserved);
  for(const [,addr,bits] of taken.matchAll(/(\d+\.\d+\.\d+\.\d+)\/(\d+)/g)){
    if(bits!=='32') fail();
    used.add(addr);
  }
  for(let i=254;i>=3;i--){
    const address='10.8.1.'+i;
    if(!used.has(address))return {server,port,fields,address};
  }
  throw Error('Свободные адреса AmneziaWG закончились.');
}

export function awgProfile(info,host,privateKey,publicKey,psk,mobile,location){
  const {server,port,fields,address}=info;
  if(!isIPv4(host)||![server,privateKey,publicKey,psk].every(k=>key.test(k)))throw Error('Проверьте IPv4 и ключи AWG.');
  const config=['[Interface]','Address = '+address+'/32','DNS = 1.1.1.1, 1.0.0.1','PrivateKey = '+privateKey,
    ...Object.entries(fields).map(([k,v])=>k+' = '+v),'','[Peer]','PublicKey = '+server,'PresharedKey = '+psk,
    'AllowedIPs = 0.0.0.0/0, ::/0','Endpoint = '+host+':'+port,'PersistentKeepalive = 25-35',''].join('\n');
  if(!mobile)return {config};
  const client={hostName:host,port,client_priv_key:privateKey,client_pub_key:publicKey,client_ip:address,clientId:publicKey,
    server_pub_key:server,psk_key:psk,dns1:'1.1.1.1',dns2:'1.0.0.1',splitTunnelType:0,splitTunnelSites:[],
    allowed_ips:['0.0.0.0/0','::/0'],persistent_keep_alive:'25-35',isObfuscationEnabled:true,...fields,config,
    ...(location ? {neosServerLocation:location} : {})};
  const awg={...fields,port:String(port),transport_proto:'udp',isThirdPartyConfig:true,protocol_version:'3.1',last_config:JSON.stringify(client)};
  const json=Buffer.from(JSON.stringify({containers:[{container:'amnezia-awg2',awg}],defaultContainer:'amnezia-awg2',
    hostName:host,description:'НЕОСЬ AWG / '+address,dns1:client.dns1,dns2:client.dns2}));
  const compressed=deflateSync(json,{level:8});
  const header=Buffer.alloc(12);
  header.writeUInt16BE(1984);header[2]=1;
  header.writeUInt32BE(compressed.length+4,4);header.writeUInt32BE(json.length,8);
  return {config,qr:Buffer.concat([header,compressed]).toString('base64url')};
}
