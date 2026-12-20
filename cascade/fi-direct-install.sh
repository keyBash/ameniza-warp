#!/bin/bash
# Add-on for the existing FI cascade, Ubuntu amd64
set -euo pipefail
cd "$(dirname "$0")"
[[ $EUID == 0 && $(uname -m) == x86_64 ]]
[[ ! -e /etc/fi-direct && ! -e /usr/local/lib/fi-direct ]] || { echo 'Already installed'; exit 1; }
iptables -C FIEXITKS -j DROP
ip link show warp >/dev/null
if ip rule | grep -Eq '^(88|89):|lookup 167|fwmark 0x67'; then echo 'Policy conflict'; exit 1; fi
if ip route show table 167 2>/dev/null | grep -q .; then exit 1; fi
if iptables -t mangle -S FIDIRECT 2>/dev/null; then exit 1; fi
for tool in docker dig curl python3 nsenter; do command -v "$tool"; done
c=$(docker ps --format '{{.Names}}' | grep '^amnezia-awg')
client=$(docker exec "$c" ip route get 1.1.1.1 | awk '{for(i=1;i<=NF;i++)if($i=="src") print $(i+1)}')
bridge=$(ip route get "$client" | awk 'NR==1{print $3}')
port=$(docker port "$c" | head -1 | cut -d/ -f1)
wan=$(ip route get 1.1.1.1 | awk 'NR==1{for(i=1;i<=NF;i++)if($i=="dev") print $(i+1)}')
addr=$(ip route get 1.1.1.1 | awk 'NR==1{for(i=1;i<=NF;i++)if($i=="src") print $(i+1)}')
[[ "$bridge" =~ ^(amn[0-9]+|docker0|br-[a-f0-9]+)$ && "$wan" != warp && -n "$wan" && -n "$addr" && "$port" =~ ^[0-9]+$ ]]
tmp=$(mktemp -d)
trap 'rm -f "$tmp/sb.tgz" "$tmp/sing-box" "$tmp/config.json"; rmdir "$tmp"' EXIT
curl -fLsS https://github.com/SagerNet/sing-box/releases/download/v1.14.10/sing-box-1.14.10-linux-amd64.tar.gz -o "$tmp/sb.tgz"
echo "735c69efe07748af75f29ab5cb6c75b233980cc8591cb8439b037e2d1d1d00ef  $tmp/sb.tgz" | sha256sum -c -
tar -C "$tmp" -xzf "$tmp/sb.tgz" --strip-components=1 sing-box-1.14.10-linux-amd64/sing-box
python3 fi-config.py fi-direct-domains.txt "$wan" "$addr" > "$tmp/config.json"
"$tmp/sing-box" check -c "$tmp/config.json"
install -d /etc/fi-direct /usr/local/lib/fi-direct
install -m755 "$tmp/sing-box" fi-config.py fi-probe.sh fi-rules.sh /usr/local/lib/fi-direct/
install -m755 fi-direct /usr/local/sbin/
install -m644 "$tmp/config.json" fi-direct-domains.txt /etc/fi-direct/
printf 'BRIDGE=%s\nCLIENT=%s\nAWG_PORT=%s\nWAN=%s\nWAN_IP=%s\n' "$bridge" "$client" "$port" "$wan" "$addr" >/etc/fi-direct/network
install -m644 fi-direct*.service fi-direct*.timer /etc/systemd/system/
systemctl daemon-reload
trap 'fi-direct rollback' ERR
fi-direct enable
sleep 2
fi-direct status
fi-direct test
trap - ERR
