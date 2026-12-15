set -eu
umask 077
cfg=/opt/amnezia/awg/awg0.conf
test -s "$cfg"
params() {
  awk '
    /^[[:space:]]*\[Peer\]/ {exit}
    {sub(/^[ \t]*#[ \t]*I/, "I")}
    /^[ \t]*(Jc|Jmin|Jmax|S[1-4]|H[1-4]|I[1-5]|HeaderProtectionKey|ContentPaddingAddition|RekeyAfterTime|RekeyTimeout|RejectAfterTime|KeepaliveTimeout|MaxHandshakeAttempts|RandomTrailers|DisableCookies)[ \t]*=/ {
      sub(/^[ \t]+/,""); sub(/[ \t]*=[ \t]*/,"="); sub(/[ \t\r]+$/,"")
      if(index($0,"=")<length($0))print
    }' "$cfg"
}
used() {
  wg show awg0 allowed-ips || return 1
  awk '/^[ \t]*AllowedIPs[ \t]*=/{print}' "$cfg"
}
case "$op" in
  info)
    echo SERVER
    wg show awg0 public-key
    wg show awg0 listen-port
    ip -4 addr show dev awg0 | grep -q 'inet 10\.8\.1\.0/24\|inet 10\.8\.1\.1/24' || exit 48
    params
    echo USED
    used
    exit 0;;
  status)
    echo NEOS_HANDSHAKES
    wg show awg0 latest-handshakes
    echo NEOS_TRANSFERS
    wg show awg0 transfer
    exit 0;;
esac
marker="# NEOS-AWG $pub"
tmp=$(mktemp "$cfg.neos.XXXXXX")
trap 'rm -f "$tmp"' EXIT
before=$(cksum < "$cfg")
case "$op" in
  add)
    test "$(wg show awg0 public-key)" = "$expected"
    test "$(wg show awg0 listen-port)" = "$port"
    taken=$(used)
    if printf '%s\n' "$taken" | grep -Fq "$addr/32"; then exit 49; fi
    if grep -Fq "$pub" "$cfg"; then exit 50; fi
    cat "$cfg" > "$tmp"
    printf '\n%s\n[Peer]\nPublicKey = %s\nPresharedKey = %s\nAllowedIPs = %s/32\n' "$marker" "$pub" "$psk" "$addr" >> "$tmp"
    printf '%s\n' "$psk" | wg set awg0 peer "$pub" preshared-key /dev/stdin allowed-ips "$addr/32"
    if [ "$before" != "$(cksum < "$cfg")" ] || ! mv "$tmp" "$cfg"; then
      wg set awg0 peer "$pub" remove
      exit 51
    fi;;
  remove)
    if grep -Fqx "$marker" "$cfg"; then
      awk -v mark="$marker" -v key="$pub" '
        $0==mark {
          if(++found>1 || getline<=0 || $0!="[Peer]" || getline<=0 || $0!="PublicKey = "key || getline<=0 || $0!~/^PresharedKey = / || getline<=0 || $0!~/^AllowedIPs = /)exit 52
          next
        } {print}
        END {if(!found)exit 53}' "$cfg" > "$tmp"
      test "$before" = "$(cksum < "$cfg")"
      mv "$tmp" "$cfg"
    elif grep -Fq "$pub" "$cfg"; then exit 54; fi
    wg set awg0 peer "$pub" remove;;
  *) exit 55;;
esac
echo NEOS_OK
