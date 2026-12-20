#!/bin/bash
set -eu
source /etc/fi-direct/network
ipt(){ iptables -w 5 -t mangle "$@"; }
hook=(-i "$BRIDGE" -s "$CLIENT/32" -j FIDIRECT)
case "${1:-apply}" in
remove)
 while ipt -C PREROUTING "${hook[@]}" 2>/dev/null; do ipt -D PREROUTING "${hook[@]}"; done
 ipt -F FIDIRECT || true
 ipt -X FIDIRECT || true
 ip rule del priority 88 to "$CLIENT/32" fwmark 0x67 lookup main || true
 ip rule del priority 89 fwmark 0x67 table 167 || true
 ip route del local default dev lo table 167 || true
 exit;;
check)
 ip rule show | grep -F "to $CLIENT " | grep -q "fwmark 0x67 lookup main"
 ipt -C PREROUTING "${hook[@]}"
 ipt -C FIDIRECT -d 198.18.0.0/15 -j DROP
 ip rule show | grep -q 'fwmark 0x67 lookup 167'
 ip route show table 167 | grep -q 'local default dev lo'
 exit;;
esac
ip rule show | grep -F "to $CLIENT " | grep -q "fwmark 0x67 lookup main" || ip rule add priority 88 to "$CLIENT/32" fwmark 0x67 lookup main
ip route replace local default dev lo table 167
ip rule show | grep -q 'fwmark 0x67 lookup 167' || ip rule add priority 89 fwmark 0x67 table 167
ipt -N FIDIRECT 2>/dev/null || true
iptables-restore -w 5 --noflush <<END
*mangle
-F FIDIRECT
-A FIDIRECT -p udp --sport $AWG_PORT -j RETURN
-A FIDIRECT -p udp --dport 53 -j TPROXY --on-ip 127.0.0.1 --on-port 15667 --tproxy-mark 0x67
-A FIDIRECT -p tcp --dport 53 -j TPROXY --on-ip 127.0.0.1 --on-port 15667 --tproxy-mark 0x67
-A FIDIRECT -d 198.18.0.0/15 -p tcp --dport 443 -j TPROXY --on-ip 127.0.0.1 --on-port 15667 --tproxy-mark 0x67
-A FIDIRECT -d 198.18.0.0/15 -p udp --dport 443 -j TPROXY --on-ip 127.0.0.1 --on-port 15667 --tproxy-mark 0x67
-A FIDIRECT -d 198.18.0.0/15 -j DROP
COMMIT
END
ipt -C PREROUTING "${hook[@]}" 2>/dev/null || ipt -I PREROUTING 1 "${hook[@]}"


