import sys,json,re
names=sorted({s.split('#')[0].strip().lower() for s in open(sys.argv[1])}-{''})
if not names or any(not re.fullmatch(r'(?:[a-z0-9-]+\.)+[a-z]{2,}',n) for n in names): sys.exit("Invalid domain list")
config={
"log":{"level":"warn"},
"experimental":{"cache_file":{"enabled":True,"path":"/var/lib/fi-direct/cache.db","store_fakeip":True}},
"dns":{"servers":[
{"type":"udp","tag":"real","server":"1.1.1.1","bind_interface":"warp"},
{"type":"udp","tag":"fi-dns","server":"1.1.1.1","bind_interface":sys.argv[2]},{"type":"fakeip","tag":"fake","inet4_range":"198.18.0.0/15"}],
"rules":[{"inbound":["clients"],"domain_suffix":names,"query_type":["A"],"action":"route","server":"fake","rewrite_ttl":30},
{"inbound":["clients"],"domain_suffix":names,"query_type":["AAAA","HTTPS","SVCB"],"action":"predefined","rcode":"NOERROR"}],
"final":"real"},
"inbounds":[{"type":"tproxy","tag":"clients","listen":"127.0.0.1","listen_port":15667}],
"outbounds":[{"type":"direct","tag":"fi","bind_interface":sys.argv[2]}],
"route":{"default_domain_resolver":"real","rules":[
{"port":53,"action":"hijack-dns"},
{"domain_suffix":names,"action":"resolve","server":"fi-dns","strategy":"ipv4_only"},
{"ip_is_private":True,"action":"reject"},
{"ip_cidr":["0.0.0.0/8","100.64.0.0/10","169.254.0.0/16","198.18.0.0/15","224.0.0.0/3",sys.argv[3]+"/32"],"action":"reject"},
{"domain_suffix":names,"port":443,"action":"route","outbound":"fi"},
{"action":"reject"}]}}
json.dump(config,sys.stdout,indent=2)

