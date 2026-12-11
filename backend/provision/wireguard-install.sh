#!/usr/bin/env bash
set -Eeuo pipefail

WG_PORT=__WG_PORT__
WG_INTERFACE=neos0
WG_DIRECTORY=/etc/wireguard
WG_CONFIG="$WG_DIRECTORY/$WG_INTERFACE.conf"

if [[ "$(id -u)" != "0" ]]; then
  echo "Установка требует root или sudo." >&2
  exit 20
fi

if [[ ! -r /etc/os-release ]]; then
  echo "Не удалось определить поддерживаемую ОС." >&2
  exit 21
fi
# shellcheck disable=SC1091
source /etc/os-release
case "${ID:-}:$(printf '%s' "${VERSION_ID:-}" | cut -d. -f1)" in
  ubuntu:22|ubuntu:24|debian:12|debian:13) ;;
  *) echo "Поддерживаются только Ubuntu 22.04/24.04 и Debian 12/13." >&2; exit 22 ;;
esac

if ! command -v systemctl >/dev/null 2>&1 || [[ "$(ps -p 1 -o comm= | tr -d ' ')" != "systemd" ]]; then
  echo "На сервере должен работать systemd." >&2
  exit 23
fi

if command -v wg >/dev/null 2>&1 && [[ -n "$(wg show interfaces 2>/dev/null || true)" ]]; then
  echo "Найден запущенный WireGuard. Установка остановлена без изменения существующей конфигурации." >&2
  exit 24
fi
if [[ -d "$WG_DIRECTORY" ]] && find "$WG_DIRECTORY" -maxdepth 1 -type f -name '*.conf' -print -quit | grep -q .; then
  echo "Найдена конфигурация WireGuard. Установка остановлена без её перезаписи." >&2
  exit 25
fi
if [[ -e "$WG_CONFIG" ]]; then
  echo "Файл $WG_CONFIG уже существует. Установка остановлена." >&2
  exit 26
fi
if [[ -e "$WG_DIRECTORY/$WG_INTERFACE.key" || -e "$WG_DIRECTORY/$WG_INTERFACE.pub" ]]; then
  echo "Найдены файлы ключей для $WG_INTERFACE. Установка остановлена." >&2
  exit 26
fi
if [[ -e /etc/sysctl.d/90-neos-wireguard.conf ]]; then
  echo "Файл /etc/sysctl.d/90-neos-wireguard.conf уже существует. Установка остановлена." >&2
  exit 26
fi

if ! [[ "$WG_PORT" =~ ^[0-9]{1,5}$ ]] || (( WG_PORT < 1 || WG_PORT > 65535 )); then
  echo "Неверно задан UDP-порт WireGuard." >&2
  exit 27
fi

PUBLIC_INTERFACE="$(ip -o -4 route show default | awk 'NR == 1 {print $5}')"
if ! [[ "$PUBLIC_INTERFACE" =~ ^[A-Za-z0-9_.:-]{1,15}$ ]]; then
  echo "Не удалось определить сетевой интерфейс с маршрутом в интернет." >&2
  exit 28
fi

export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y --no-install-recommends wireguard-tools iptables

install -d -m 0700 "$WG_DIRECTORY"
umask 077
wg genkey > "$WG_DIRECTORY/$WG_INTERFACE.key"
wg pubkey < "$WG_DIRECTORY/$WG_INTERFACE.key" > "$WG_DIRECTORY/$WG_INTERFACE.pub"
SERVER_PUBLIC_KEY="$(cat "$WG_DIRECTORY/$WG_INTERFACE.pub")"

cat > "$WG_CONFIG" <<EOF
[Interface]
Address = 10.77.0.1/24
ListenPort = $WG_PORT
PrivateKey = $(cat "$WG_DIRECTORY/$WG_INTERFACE.key")
PostUp = iptables -A FORWARD -i %i -j ACCEPT; iptables -A FORWARD -o %i -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT; iptables -t nat -A POSTROUTING -o $PUBLIC_INTERFACE -j MASQUERADE
PostDown = iptables -D FORWARD -i %i -j ACCEPT; iptables -D FORWARD -o %i -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT; iptables -t nat -D POSTROUTING -o $PUBLIC_INTERFACE -j MASQUERADE
EOF
chmod 0600 "$WG_CONFIG" "$WG_DIRECTORY/$WG_INTERFACE.key"
chmod 0644 "$WG_DIRECTORY/$WG_INTERFACE.pub"

cat > /etc/sysctl.d/90-neos-wireguard.conf <<'EOF'
net.ipv4.ip_forward=1
EOF
sysctl -w net.ipv4.ip_forward=1 >/dev/null
systemctl enable --now "wg-quick@$WG_INTERFACE"

RESULT="$(printf '{"interface":"%s","publicKey":"%s","port":%s,"address":"10.77.0.1/24"}' "$WG_INTERFACE" "$SERVER_PUBLIC_KEY" "$WG_PORT" | base64 -w0)"
printf 'NEOS_RESULT:%s\n' "$RESULT"
