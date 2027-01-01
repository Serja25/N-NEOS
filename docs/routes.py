"""Build or verify the local routing snapshot.
Source: https://stat.ripe.net/data/country-resource-list/data.json?resource=ru&v4_format=prefix
Run from the root of the Android + Windows checkout. Copy assets/routing to the iOS checkout on release.
"""
import argparse
import ipaddress as ip
import json
from pathlib import Path
p=argparse.ArgumentParser()
p.add_argument("input",type=Path)
p.add_argument("--write",action="store_true")
args=p.parse_args()
data=json.loads(args.input.read_text())["data"]
direct=[]
tunnel=[]
for version,cls in [(4,ip.IPv4Address),(6,ip.IPv6Address)]:
    network=list(ip.collapse_addresses(map(ip.ip_network,data["resources"]["ipv"+str(version)])))
    pos=0
    for n in network:
        if n.version!=version or not n.is_global or n.is_multicast or n.prefixlen<=7:
            raise ValueError(n)
        if int(n.network_address)>pos:
            tunnel.extend(ip.summarize_address_range(cls(pos),cls(int(n.network_address)-1)))
        pos=int(n.broadcast_address)+1
    tunnel.extend(ip.summarize_address_range(cls(pos),cls(2**n.max_prefixlen-1)))
    direct+=network
    all_ranges=[n for n in direct+tunnel if n.version==version]
    if sum(n.num_addresses for n in all_ranges)!=1<<n.max_prefixlen or len(list(ip.collapse_addresses(all_ranges)))!=1:
        raise ValueError("Invalid partition")
if not 8500<len(direct)<16000:
    raise ValueError("Unexpected number of prefixes")
routes=("\n".join(map(str,direct))+"\n").encode()
for dest,content in [("assets/routing/ru-routes.txt",routes),("android/app/src/main/assets/ru-routes.txt",routes),("desktop/tunnel-routes.txt",", ".join(map(str,tunnel)).encode())]:
    if args.write:
        Path(dest).write_bytes(content)
    elif Path(dest).read_bytes()!=content:
        raise ValueError(dest)
print(data["query_time"],len(direct),len(tunnel))
