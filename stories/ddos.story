%title Traffic flood
%about keeping a website up during a traffic flood
%group defense
%let vip = @{ext}
%let asn = int 64496 64511
%let ua = Mozilla/5.0 (compatible; pinger/@{int 1 4}.@{int 0 9})
%let t0 = epoch 6m
%log shop is slow, started @{at t0 0 %H:%M}
$ curl -so /dev/null -w 'dns %{time_namelookup}  tcp %{time_connect}  tls %{time_appconnect}  first byte %{time_starttransfer}  total %{time_total}\n' https://shop.@{dom}/
%wait 9 13
dns 0.00@{int 1 9}112  tcp 1.0@{int 10 40}118  tls 3.@{int 100 400}402  first byte 9.@{int 100 700}311  total 9.@{int 701 900}871
%thought normally that is 0.2
$ ssh lb01.@{dom}
%wait 1.5 4
Last login: @{ago 4d %a %b %e %H:%M:%S %Y} from @{vpnip}
%prompt @{me}@lb01:~$
$ uptime; ss -s | head -3
 @{now %H:%M:%S} up @{int 90 300} days,  4:@{int 10 59},  2 users,  load average: @{int 31 48}.@{int 10 99}, @{int 20 30}.@{int 10 99}, 9.@{int 10 99}
Total: @{int 48000 64000}
TCP:   @{int 52000 63900} (estab @{int 21000 29000}, closed @{int 2000 6000}, orphaned @{int 900 1900}, timewait @{int 1000 1900})

$ sar -n DEV 1 3 | grep -E 'IFACE|Average.*eth0'
%wait 3 3.2
@{now %H:%M:%S}        IFACE   rxpck/s   txpck/s    rxkB/s    txkB/s   rxcmp/s   txcmp/s  rxmcst/s   %ifutil
Average:         eth0 @{int 180000 260000}.@{int 10 99}  @{int 41000 80000}.@{int 10 99}  @{int 21000 39000}.@{int 10 99} @{int 90000 110000}.@{int 10 99}      0.00      0.00      0.00     @{int 70 91}.@{int 10 99}
$ ss -Htn state syn-recv | awk '{split($4,a,":"); print a[1]}' | sort | uniq -c | sort -rn | head -4
     @{int 40 90} @{ext}
     @{int 20 39} @{ext}
     @{int 10 19} @{ext}
      3 @{ext}
%thought syn backlog is fine. so full connections, real requests
$ sudo tail -n 200000 /var/log/haproxy.log | awk '{print $6}' | cut -d: -f1 | cut -d. -f1-3 | sort | uniq -c | sort -rn | head -8
%wait 3 6
   @{int 9000 9900} 203.0.113
   @{int 8000 8900} 198.51.100
   @{int 7000 7900} 192.0.2
     @{int 200 700} @{int 20 90}.@{int 10 250}.@{int 10 250}
     @{int 100 199} @{int 100 190}.@{int 10 250}.@{int 10 250}
     @{int 50 99} @{int 20 90}.@{int 10 250}.@{int 10 250}
     @{int 30 49} @{int 100 190}.@{int 10 250}.@{int 10 250}
     @{int 10 29} @{int 20 90}.@{int 10 250}.@{int 10 250}
$ sudo tail -n 200000 /var/log/haproxy.log | grep -oE '"(GET|POST) [^ ?"]+' | sort | uniq -c | sort -rn | head -5
%wait 3 6
 @{int 140000 170000} "GET /search
   @{int 4000 9000} "GET /
   @{int 2000 3900} "GET /static/site.css
   @{int 900 1900} "GET /product
    @{int 200 890} "POST /cart
%thought search. the most expensive page there is, straight to the database. they did their homework
$ sudo tail -n 40 /var/log/haproxy.log | grep -oE '/search[^ ]+' | head -6
/search?q=@{hex 9}
/search?q=@{hex 9}
/search?q=@{hex 9}
/search?q=@{hex 9}
/search?q=@{hex 9}
/search?q=@{hex 9}
%thought random words, so no cache helps. same agent string?
$ sudo tail -n 200000 /var/log/haproxy.log | grep '/search' | grep -oE '\{[^}]*\}' | sort | uniq -c | sort -rn | head -4
%wait 3 6
 @{int 90000 139000} {@{ua}}
   @{int 9000 19000} {Mozilla/5.0 (X11; Linux x86_64; rv:102.0) Gecko/20100101 Firefox/102.0}
   @{int 2000 4900} {Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/143.0.0.0}
    @{int 300 900} {-}
%thought sloppy. block that one now, then limit search per address
%think 4 8
$ sudoedit /etc/haproxy/haproxy.cfg
$ sudo git -C /etc/haproxy diff
@{bold diff --git a/haproxy.cfg b/haproxy.cfg}
@{bold --- a/haproxy.cfg}
@{bold +++ b/haproxy.cfg}
@{cyan @@ -41,6 +41,15 @@} frontend https
     bind :443 ssl crt /etc/haproxy/certs/ alpn h2,http/1.1
     http-request set-header X-Forwarded-Proto https
@{green +    stick-table type ipv6 size 1m expire 60s store http_req_rate(10s)}
@{green +    acl is_search  path_beg /search}
@{green +    acl too_fast   sc0_http_req_rate gt 15}
@{green +    acl bad_agent  hdr_sub(user-agent) -i pinger/}
@{green +    http-request deny deny_status 403 if bad_agent}
@{green +    http-request track-sc0 src if is_search}
@{green +    http-request deny deny_status 429 if is_search too_fast}
     default_backend shop

$ sudo haproxy -c -f /etc/haproxy/haproxy.cfg && sudo systemctl reload haproxy
%wait 1 2
Configuration file is valid
$ watch -n2 "echo 'show stat' | sudo socat stdio /run/haproxy/admin.sock | cut -d, -f1,2,5,34,40,44 | grep -E 'https|shop'"
%rep 7 2 https,FRONTEND,@{int 14000 24000},@{int 3000 5200},,@{int 40000 220000}
%wait 1 2
^C
%thought 403s go up, and the backend?
$ ssh db01.@{dom} "psql -XAtc \"select state, count(*) from pg_stat_activity group by 1 order by 2 desc\""
%wait 1 2
active|@{int 88 97}
idle|3
%thought database is still busy with old searches. clear those
$ ssh db01.@{dom} "psql -XAtc \"select count(pg_cancel_backend(pid)) from pg_stat_activity where state='active' and query ilike '%from products where%' and now()-query_start > interval '5 s'\""
%wait 1 2
@{int 70 86}
$ for i in 1 2 3 4 5; do curl -so /dev/null -w '%{http_code} %{time_total}\n' https://shop.@{dom}/; sleep 3; done
%pace 3.2
200 2.@{int 100 900}114
200 1.@{int 100 900}807
200 0.@{int 400 900}220
200 0.@{int 210 390}518
200 0.@{int 180 260}091
%thought there we go. now the ones with the neat browser string
$ echo 'show table https' | sudo socat stdio /run/haproxy/admin.sock | awk -F'[ =]' '$NF>15{n++} END{print n" addresses over the limit"}'
@{int 1200 4900} addresses over the limit
$ sudo tail -f /var/log/haproxy.log | grep --line-buffered '/search' | awk '{print $6, $10, $11}'
%rep 24 .5 @{ext}:@{int 1024 65000} @{pick 403;403;403;429;429;200} @{int 90 210}
%wait 1 2
^C
%maybe 0.6
%thought they notice. new agent string
$ sudo tail -n 20000 /var/log/haproxy.log | grep '/search' | grep -oE '\{[^}]*\}' | sort | uniq -c | sort -rn | head -2
%wait 1 2
  @{int 9000 14000} {Mozilla/5.0 (X11; Linux x86_64; rv:102.0) Gecko/20100101 Firefox/102.0}
    @{int 300 900} {@{ua}}
$ echo 'show table https' | sudo socat stdio /run/haproxy/admin.sock | awk -F'[ =]' '$NF>15{n++} END{print n" addresses over the limit"}'
@{int 5000 7900} addresses over the limit
%thought the rate limit catches those as well. good that it does not look at the name
%end
$ nstat -az | grep -E 'SyncookiesSent|ListenOverflows'
TcpExtSyncookiesSent            0                  0.0
TcpExtListenOverflows           @{int 1000 9000}               0.0
$ uptime
 @{now %H:%M:%S} up @{int 90 300} days,  4:@{int 10 59},  2 users,  load average: 3.@{int 10 99}, @{int 14 19}.@{int 10 99}, 13.@{int 10 99}
$ sudo git -C /etc/haproxy commit -qam 'rate limit search, block pinger agent' && exit
logout
Connection to lb01.@{dom} closed.
%prompt
%notes
flood on /search with random words, about 4000 requests a second, from @{at t0 0 %H:%M}
rate limit 15 per 10 s per address on search, plus one agent string blocked
site normal since @{now %H:%M}. attack still runs, does not hurt any more
tomorrow: search needs a cache or a queue. one page should not take down the shop
%end
%vim status.txt
@{now %H:%M}  The shop was slow or unreachable from @{at t0 0 %H:%M} until @{now %H:%M}. This was
       caused by a large amount of automated traffic. We block that traffic
       now and the shop works normally again. No customer data was involved.
       We keep an eye on it tonight. Next update at 08:00.
%end
%shownotes
