#!/bin/bash
set -eu
c=$(docker ps --format '{{.Names}}' | grep -m1 '^amnezia-awg')
pid=$(docker inspect -f '{{.State.Pid}}' "$c")
run(){ nsenter -t "$pid" -n "$@"; }
for site in openrouter.ai chatgpt.com www.cloudflare.com; do
 ip=$(run dig +short +time=4 +tries=1 @1.1.1.1 "$site" A | grep -E '^[0-9.]+$' | head -1)
 echo "$site $ip"
 case "$site" in
 openrouter.ai) path=/api/v1/models;;
 chatgpt.com) path=/;;
 *) path=/cdn-cgi/trace;;
 esac
 run curl -4 --resolve "$site:443:$ip" -sS --max-time 10 "https://$site$path" -o /dev/null -w '%{http_code}\n'
done
