#!/usr/bin/env bash
set -Eeuo pipefail
(
umask 077
WG_PORT=__WG_PORT__
AWG_PORT=__AWG_PORT__
AUTO=__AUTO__
WG_CONFIG=/etc/wireguard/neos0.conf
sysfile=/etc/sysctl.d/90-neos-wireguard.conf
awgdir=/etc/neos/awg
image=amneziavpn/amneziawg-go:3.1.20261116@sha256:e6ac67745f024e3e41a4897b8e72f090cd15c375e42c7e3e6f9c981e057edafd
fail(){ echo "NEOS_ERROR:$1" >&2; exit 1; }
[[ $(id -u) == 0 ]] || fail 'Требуются права root или sudo.'
source /etc/os-release
case "$ID:$VERSION_ID" in
 ubuntu:22.04|ubuntu:24.04|debian:12|debian:13) ;;
 *) fail 'Поддерживаются Ubuntu 22.04/24.04 и Debian 12/13.';;
esac
[[ $(cat /proc/1/comm) == systemd ]] || fail 'Нужен VPS с systemd.'
exec 9>/run/neos-install.lock
flock -n 9 || fail 'На VPS уже идёт установка.'
[[ "$WG_PORT" =~ ^[0-9]+$ && "$AWG_PORT" =~ ^[0-9]+$ ]] || fail 'Некорректный порт.'
(( WG_PORT>0 && WG_PORT<=65535 && AWG_PORT<=65535 && AWG_PORT!=WG_PORT )) || fail 'Выберите разные порты.'
if compgen -G '/etc/wireguard/*.conf' >/dev/null || compgen -G '/etc/wireguard/neos0.*' >/dev/null || [[ -e "$sysfile" ]] ||
   { command -v wg >/dev/null && [[ -n $(wg show interfaces) ]]; }; then
 fail 'Обнаружен WireGuard. Для автоустановки нужен чистый VPS.'
fi
if (( AWG_PORT )); then
 [[ -c /dev/net/tun ]] || fail 'Включите TUN у провайдера VPS.'
 [[ ! -e "$awgdir" ]] || fail 'На сервере уже есть файлы AmneziaWG.'
 if command -v docker >/dev/null; then
   docker info >/dev/null || fail 'Docker недоступен.'
   [[ -z $(docker ps -aq) ]] || fail 'На VPS уже есть контейнеры. Выберите чистый VPS.'
 fi
fi
wan=$(ip -4 route show default | awk 'NR==1 {for(i=1;i<NF;i++) if($i=="dev")print $(i+1)}')
[[ "$wan" =~ ^[A-Za-z0-9_.:-]{1,15}$ ]] || fail 'Не найден внешний интерфейс.'
for subnet in 10.77.0.0/24 $(if (( AWG_PORT )); then echo 10.8.1.0/24; fi); do
 [[ -z $(ip -4 route show root "$subnet") ]] || fail "Подсеть $subnet занята."
done
command -v ss >/dev/null || fail 'На VPS требуется iproute2.'
busy(){ ss -H -lun "sport = :$1" | grep . >/dev/null && return 0
  if command -v iptables >/dev/null; then
    iptables -t nat -S 2>/dev/null | grep -E -- "-p udp .*--dport $1( |$)" >/dev/null && return 0
  fi
  return 1
}
choose(){
 local p=$1 other=$2
 if ! busy "$p"; then echo "$p"; return 0; fi
 (( AUTO )) || fail "UDP-порт $p занят."
 for p in $(seq 5859 5959); do
   if (( p != other )) && ! busy "$p"; then echo "$p"; return 0; fi
 done
 fail 'Нет свободных UDP-портов в запасном диапазоне.'
}
WG_PORT=$(choose "$WG_PORT" "$AWG_PORT")
if (( AWG_PORT )); then AWG_PORT=$(choose "$AWG_PORT" "$WG_PORT"); fi

export DEBIAN_FRONTEND=noninteractive
packages=(wireguard-tools iptables)
if (( AWG_PORT )) && ! command -v docker >/dev/null; then packages+=(docker.io); fi
umask 022
apt-get -o DPkg::Lock::Timeout=90 update -qq >/dev/null
apt-get -o DPkg::Lock::Timeout=90 install -y --no-install-recommends "${packages[@]}" >/dev/null
if (( AWG_PORT )); then
 systemctl enable --now docker
 docker pull "$image" >/dev/null || fail 'Не удалось получить образ AmneziaWG 3.1.'
fi
umask 077
install -d -m 0700 /etc/wireguard
created_wg=0
created_awg=0
cid=''
forward=$(cat /proc/sys/net/ipv4/ip_forward)
rollback(){
 set +e
 if [[ -n "$cid" ]]; then docker rm -f "$cid" >/dev/null; fi
 if (( created_awg )); then rm -f "$awgdir/awg0.conf" "$awgdir/start.sh"; rmdir "$awgdir"; fi
 if (( created_wg )); then
   systemctl disable --now wg-quick@neos0
   rm -f "$WG_CONFIG" "$sysfile"
   sysctl -w "net.ipv4.ip_forward=$forward" >/dev/null
 fi
}
trap 'rc=$?; trap - EXIT; if (( rc )); then rollback; fi; exit "$rc"' EXIT
if (( AWG_PORT )); then
 mkdir -p /etc/neos
 mkdir "$awgdir"
 created_awg=1
 awgPrivate=$(wg genkey)
 headerKey=$(wg genkey)
 cat > "$awgdir/awg0.conf" <<EOF
[Interface]
Address = 10.8.1.1/24
ListenPort = $AWG_PORT
PrivateKey = $awgPrivate
Jc = 4
Jmin = 10
Jmax = 50
S1 = 12
S2 = 12
S3 = 12
S4 = 12
H1 = 1
H2 = 2
H3 = 3
H4 = 4
HeaderProtectionKey = $headerKey
RekeyAfterTime = 100-120
RekeyTimeout = 3-7
RejectAfterTime = 150-180
KeepaliveTimeout = 5-15
MaxHandshakeAttempts = 15-20
RandomTrailers = on
DisableCookies = off
EOF
 cat > "$awgdir/start.sh" <<'BOOT'
set -eu
rm -f /run/neos-ready
awg-quick up /opt/amnezia/awg/awg0.conf
iptables -A FORWARD -i awg0 -o eth0 -s 10.8.1.0/24 -j ACCEPT
iptables -A FORWARD -i eth0 -o awg0 -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
iptables -t nat -A POSTROUTING -s 10.8.1.0/24 -o eth0 -j MASQUERADE
touch /run/neos-ready
exec tail -f /dev/null
BOOT
 cid=$(docker create --name amnezia-awg2 --restart unless-stopped --cap-add NET_ADMIN --device /dev/net/tun \
   --sysctl net.ipv4.ip_forward=1 -p "$AWG_PORT:$AWG_PORT/udp" \
   -v "$awgdir:/opt/amnezia/awg" --entrypoint /bin/bash "$image" /opt/amnezia/awg/start.sh)
 docker start "$cid" >/dev/null
 for i in {1..20}; do
   if docker exec "$cid" test -f /run/neos-ready 2>/dev/null; then break; fi
   sleep 1
 done
 docker exec "$cid" test -f /run/neos-ready && [[ $(docker exec "$cid" wg show awg0 listen-port) == "$AWG_PORT" ]] || fail 'Запуск AmneziaWG не подтверждён.'
fi
created_wg=1
private=$(wg genkey)
pub=$(wg pubkey <<< "$private")
cat > "$WG_CONFIG" <<EOF
[Interface]
Address = 10.77.0.1/24
ListenPort = $WG_PORT
PrivateKey = $private
PostUp = iptables -A FORWARD -i %i -o $wan -j ACCEPT; iptables -A FORWARD -i $wan -o %i -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT; iptables -t nat -A POSTROUTING -o $wan -j MASQUERADE
PostDown = iptables -D FORWARD -i %i -o $wan -j ACCEPT; iptables -D FORWARD -i $wan -o %i -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT; iptables -t nat -D POSTROUTING -o $wan -j MASQUERADE
EOF
echo net.ipv4.ip_forward=1 > "$sysfile"
sysctl -w net.ipv4.ip_forward=1 >/dev/null
systemctl enable --now wg-quick@neos0
[[ $(wg show neos0 listen-port) == "$WG_PORT" && $(wg show neos0 public-key) == "$pub" ]] || fail 'Запуск WireGuard не подтверждён.'
result=$(printf '{"interface":"neos0","publicKey":"%s","port":%s,"awgPort":%s,"address":"10.77.0.1/24"}' "$pub" "$WG_PORT" "$AWG_PORT" | base64 -w0)
printf 'NEOS_RESULT:%s\n' "$result"
) </dev/null
