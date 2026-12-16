"""One JSON request on a local systemd socket. Peer issuance, statistics and targeted revocation."""
import ipaddress
import base64, fcntl, json, os, re, subprocess, sys
from pathlib import Path

def check(ok):
    if not ok:
        raise ValueError()

def key(k):
    check(isinstance(k,str) and re.fullmatch(r'[A-Za-z0-9+/]{43}=',k))
    raw=base64.b64decode(k,validate=True)
    check(any(raw) and base64.b64encode(raw).decode()==k)
    return k

def run(*cmd,data=''):
    return subprocess.run(cmd,input=data,text=True,capture_output=True,check=True,timeout=12).stdout

def issue(req):
    op=req['op']
    check(op in ('check','wg','info','add','wg-status','awg-status','wg-remove','awg-remove'))
    server=run('/usr/bin/wg','show','neos0','public-key').strip()
    check(key(req['server'])==server)
    if op=='check':
        return 'ready'
    if op=='info':
        return awg('info',{})
    if op=='wg-status':
        return 'NEOS_HANDSHAKES\n'+run('/usr/bin/wg','show','neos0','latest-handshakes')+'\nNEOS_TRANSFERS\n'+run('/usr/bin/wg','show','neos0','transfer')
    if op=='awg-status':
        return awg('status',{})
    pub=key(req['pub'])
    addr=req['addr']
    check(isinstance(addr,str) and re.fullmatch(r'10\.(77\.0|8\.1)\.[1-9]\d{0,2}',addr))
    check(2<=int(addr.split('.')[-1])<=254)
    if op=='awg-remove':
        check(addr.startswith('10.8.1.'))
        return awg('remove',dict(pub=pub,addr=addr))
    if op=='wg-remove':
        check(addr.startswith('10.77.0.') and pub!=server)
        return revoke(pub,addr,req.get('lan'))
    if op=='add':
        check(addr.startswith('10.8.1.') and type(req['port'])==int and 0<req['port']<65536)
        return awg('add',dict(pub=pub,psk=key(req['psk']),addr=addr,expected=key(req['expected']),port=req['port']))
    check(addr.startswith('10.77.0.') and pub!=server)
    lan=req.get('lan')
    allowed=addr+'/32'
    if lan:
        net=ipaddress.IPv4Network(lan)
        check(str(net)==lan and 8<=net.prefixlen<=30 and any(net.subnet_of(ipaddress.IPv4Network(c)) for c in ('10.0.0.0/8','192.168.0.0/16','172.16.0.0/12')))
        for route in json.loads(run('/usr/sbin/ip','-j','-4','route','show','table','all')):
            dst=route.get('dst','default')
            if dst!='default':
                check(not net.overlaps(ipaddress.IPv4Network(dst,strict=False)))
        allowed+=','+lan
    cfg=Path('/etc/wireguard/neos0.conf')
    with cfg.open('r+b') as file:
        fcntl.flock(file,fcntl.LOCK_EX)
        text=file.read().decode()
        active=run('/usr/bin/wg','show','neos0','allowed-ips')
        check(pub not in text+active and addr+'/32' not in text+active)
        pos=file.tell()
        try:
            file.write(f'\n# NEOS-PEER {pub}\n[Peer]\nPublicKey = {pub}\nAllowedIPs = {allowed}\n'.encode())
            file.flush()
            os.fsync(file.fileno())
            run('/usr/bin/wg','set','neos0','peer',pub,'allowed-ips',allowed)
            if lan:
                try:
                    run('/usr/sbin/ip','route','add',lan,'dev','neos0')
                except Exception:
                    run('/usr/bin/wg','set','neos0','peer',pub,'remove')
                    raise
        except Exception:
            file.truncate(pos)
            raise
    return 'NEOS_OK'

def revoke(pub,addr,lan):
    allowed=addr+'/32'
    if lan:
        check(str(ipaddress.IPv4Network(lan))==lan)
        allowed+=','+lan
    marker='# NEOS-PEER '+pub
    block=f'{marker}\n[Peer]\nPublicKey = {pub}\nAllowedIPs = {allowed}\n'
    with Path('/etc/wireguard/neos0.conf').open('r+b') as file:
        fcntl.flock(file,fcntl.LOCK_EX)
        text=file.read().decode()
        check(text.count(marker)==1 and '\n'+block in '\n'+text)
        new=text.replace(block,'',1)
        check(pub not in new)
        def save(data):
            file.seek(0)
            file.write(data.encode())
            file.truncate()
            file.flush()
            os.fsync(file.fileno())
        try:
            save(new)
            run('/usr/bin/wg','set','neos0','peer',pub,'remove')
        except Exception:
            save(text)
            raise
        if lan and lan not in new:
            try:
                run('/usr/sbin/ip','route','del',lan,'dev','neos0')
            except subprocess.CalledProcessError:
                pass
    return 'NEOS_OK'

def awg(op,args):
    with open('/run/neos-awg.lock','a') as lock:
        fcntl.flock(lock,fcntl.LOCK_EX)
        src=Path(__file__).with_name('awg.sh').read_text()
        if op=='remove':
            src=src.replace('  remove)', '''  remove)
    grep -Fqx "$marker" "$cfg" || exit 54
    awk -v marker="$marker" -v ip="$addr/32" '$0==marker{getline;getline;getline;getline;if($0=="AllowedIPs = "ip)ok=1} END{exit !ok}' "$cfg" || exit 54''')
            check('exit !ok' in src)
        return run('/usr/bin/docker','exec','-i','amnezia-awg2','sh','-s',data='op='+op+'\n'+''.join(f"{k}='{v}'\n" for k,v in args.items())+src)

if __name__=='__main__':
    try:
        line=sys.stdin.buffer.readline(2049)
        check(line.endswith(b'\n') and len(line)<=2048)
        answer=issue(json.loads(line))
        print(json.dumps({'result':answer}))
    except Exception:
        print('{"error":true}')
