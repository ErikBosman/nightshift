%title Home router
%about a home router that sends people to the wrong bank
%group forensics
%let evil = @{evil}
%let oa = 192.0.2.@{int 100 200}
%let ob = 192.0.2.@{int 201 250}
%log neighbours of @{p8}: "the website of the bank looks different at home, not at work"
%cd ~/cases/router
$ mkdir -p cases/router && cd $_ && nmcli -f IP4.DNS,IP4.GATEWAY dev show @{nic}
IP4.DNS[1]:                             @{red @{evil}}
IP4.DNS[2]:                             1.1.1.1
IP4.GATEWAY:                            192.168.1.1
%thought i sit at their kitchen table. the first name server is an address that i do not know
$ for n in mybank.example example.org wikipedia.example; do echo "$n  here: $(dig +short $n @@{evil} | head -1)  elsewhere: $(dig +short $n @1.1.1.1 | head -1)"; done
%wait .5 1.5
mybank.example  here: @{red @{c2}}  elsewhere: 192.0.2.@{int 10 90}
example.org  here: @{oa}  elsewhere: @{oa}
wikipedia.example  here: @{ob}  elsewhere: @{ob}
%thought everything right, except the bank. that is mean, and smart
$ curl -sv https://mybank.example/ --resolve mybank.example:443:@{c2} 2>&1 | grep -E 'subject|issuer|SSL cert|expire'; curl -sI http://@{c2}/ -H 'host: mybank.example' | head -3
%wait .8 2
* SSL certificate problem: @{red self-signed certificate}
HTTP/1.1 200 OK
Server: nginx
Content-Type: text/html
%thought no real certificate, so the browser did warn them. "yes, we clicked that away". of course they did
$ curl -s http://192.168.1.1/ | grep -iE 'title|firmware|model' | sed 's/<[^>]*>//g'
Wireless Router WR-882N
Firmware 1.0.@{int 2 9} Build @{ago 2100d %Y%m%d}
%thought firmware of almost six years ago. can the internet reach this page
$ curl -s ifconfig.example/ip | tee ip; ssh oob.@{dom} "nmap -Pn -p 80,443,8080,7547,23 $(cat ip)" | grep open
%wait 4 9
198.51.100.@{int 20 220}
8080/tcp open  http-proxy
%thought yes. "remote management", on port 8080. log in together with the owner, password is on the sticker
$ curl -s -u admin "http://192.168.1.1/userRpm/config.bin" -o config.bin && python3 ~/tools/wrconf.py config.bin | grep -iE 'dns|remote|admin|dmz|forward|upnp'
%secret Enter host password for user 'admin':
%wait 1 3
admin_user=admin
admin_pass=@{red admin}
lan_dns1=@{red @{evil}}
lan_dns2=1.1.1.1
remote_mgmt=@{red 1} port=8080
upnp=1
forward_1=tcp:@{int 20000 60000} -> 192.168.1.@{int 100 140}:8000  "@{yellow NVR}"
%thought password admin, page open to the world. they did not break in, they walked in
$ curl -s -u admin:admin http://192.168.1.1/userRpm/SystemLog.txt | tail -5
%wait .5 1.4
@{ago 38d %b %d %H:%M}:12 httpd: login admin from 203.0.113.@{int 10 200}
@{ago 38d %b %d %H:%M}:14 httpd: dhcp server settings changed by admin
@{ago 38d %b %d %H:%M}:15 httpd: logout
@{ago 1d %b %d} 00:00:01 ntp: time synchronized
@{ago 0d %b %d} 00:00:01 ntp: time synchronized
%thought three seconds, five weeks ago. a robot that visits a thousand routers an hour
%thought who in the house used it. phones, tv, everything asks that server
$ sudo timeout 60 tcpdump -ni @{nic} -c 400 'udp port 53 and dst host @{evil}' 2>/dev/null | awk '{print $3, $8}' | cut -d. -f1-4,6- | sort | uniq -c | sort -rn | head -5
%secret [sudo] password for @{me}:
%wait 50 60
     @{int 60 140} 192.168.1.@{int 100 109} tv-metrics.example.
     @{int 20 59} 192.168.1.@{int 110 119} push.phone.example.
      @{int 9 19} 192.168.1.@{int 120 129} weather.example.
%thought did they log in to the bank in those weeks? "yes, last tuesday". then call the bank first. i wait with the tea
%think 90 150
%thought bank blocked the account and sees nothing strange yet. good. now the router: can it be updated at all
$ curl -s https://router-vendor.example/wr-882n/ | grep -oiE 'end of (life|support)[^<]*|build [0-9]+' | head -3
%wait .5 1.5
End of support: @{ago 1200d %B %Y}
Build @{ago 1500d %Y%m%d}
%thought end of support, three years ago. no patching this one. old laptop hub in my bag: a small openwrt box, brought it along on a hunch
$ ssh root@192.168.8.1 'uci set wireless.@wifi-iface[0].ssid=Kitchen; uci set network.lan.dns="9.9.9.9 149.112.112.112"; uci commit; passwd >/dev/null; opkg list-upgradable | wc -l; fw4 print | grep -c "dport 80.*accept"'
%secret New password:
%wait 5 9
0
0
$ nmcli dev wifi connect Kitchen >/dev/null && dig +short mybank.example && ssh oob.@{dom} "nmap -Pn -p- --min-rate 2000 $(cat ip)" | grep -c open
%wait 60 90
192.0.2.@{int 10 90}
0
%notes
router had password admin and was open to the internet. @{ago 38d %e %B} somebody changed the dns, only the bank went elsewhere
bank account blocked and checked, passwords changed from my laptop
old router can not be updated any more, replaced. the tv does not notice anything
abuse mail sent about @{evil}. and next time the browser warns: stop and call me
%end
%shownotes
