%title Half a second
%about every website waits a moment, for no reason
%group network
%let p6 = 2001:db8:@{hex 4}
%let rt = fe80::@{hex 4}:@{hex 3}ff:fe@{hex 2}:@{hex 4}
%let w6 = 2001:db8:@{hex 4}::1
%log "the internet feels slow". bandwidth is fine. so what is feeling slow
$ for i in 1 2 3 4 5; do curl -so /dev/null -w 'dns %{time_namelookup}  connect %{time_connect}  total %{time_total}\n' https://www.wikipedia.example/; done
%wait 2 4
dns 0.00@{int 1 9}  connect @{red 0.2@{int 10 40}}  total 0.@{int 300 400}
dns 0.00@{int 1 9}  connect @{red 0.2@{int 10 40}}  total 0.@{int 300 400}
dns 0.00@{int 1 9}  connect @{red 0.2@{int 10 40}}  total 0.@{int 300 400}
dns 0.00@{int 1 9}  connect @{red 0.2@{int 10 40}}  total 0.@{int 300 400}
dns 0.00@{int 1 9}  connect @{red 0.2@{int 10 40}}  total 0.@{int 300 400}
%thought every time a little more than 200 ms to connect. that is not a slow line, that is a timer. 200 ms is how long curl waits for ipv6 before it tries ipv4
$ for v in 4 6; do curl -$v -sm 6 -o /dev/null -w "ipv$v  connect %{time_connect}  %{http_code}\n" https://www.wikipedia.example/; done
%wait 6 7
ipv4  connect 0.01@{int 1 9}  200
ipv6  connect @{red 0.000000}  000
%thought ipv6 is dead, but my computer thinks it has it
$ ip -6 addr show dev @{nic} scope global | grep inet6; ip -6 route show default
    inet6 @{p6}:10:@{hex 4}:@{hex 4}:@{hex 4}:@{hex 4}/64 scope global dynamic noprefixroute
default via @{rt} dev @{nic} proto ra metric 600 pref medium
$ ping -6 -c 2 -W 1 @{rt}%@{nic} | tail -2 | head -1; ping -6 -c 2 -W 1 2001:db8:ffff::1 | tail -2 | head -1; traceroute -6 -n -q 1 -w 1 www.wikipedia.example | head -4
%wait 5 8
2 packets transmitted, 2 received, 0% packet loss, time 1001ms
2 packets transmitted, 0 received, @{red 100% packet loss}, time 1034ms
 1  @{p6}:10::1  0.@{int 300 900} ms
 2  *
 3  *
%thought first hop answers, after that nothing. do we have ipv6 from the provider at all
$ ssh fw01.@{dom} 'show ipv6 interface wan brief; show ipv6 route ::/0; show ipv6 dhcp prefix'
%wait .8 1.8
wan    fe80::@{hex 4}   up
::/0   via fe80::1 wan
prefix @{green 2001:db8:@{hex 4}::/48}   valid 6d @{int 1 20}h     since @{ago 16d %Y-%m-%d}
%thought the prefix of the provider changed sixteen days ago. and inside we still hand out @{p6}
$ ssh fw01.@{dom} 'show config | include router-advert|prefix'
%wait .7 1.6
interface lan10 ipv6 address @{red @{p6}:10::1/64}
interface lan20 ipv6 address @{red @{p6}:20::1/64}
router-advert lan10 prefix @{p6}:10::/64
router-advert lan20 prefix @{p6}:20::/64
%thought typed in by hand. so all our packets leave with an address of which the answer goes to somebody else
$ grep -h ipv6 ~/mail/provider/*.txt | tail -2
%wait .2 .5
@{ago 45d %d %b}: ... your IPv6 prefix will change on @{ago 16d %e %B}. If you use DHCPv6-PD you do not have to do anything.
%thought they told us. in line forty of a mail about invoices
$ ssh fw01.@{dom}
%wait .7 1.6
%prompt fw01>
$ configure
%prompt fw01#
$ set interface wan dhcpv6-pd request 48 name provider
%wait .3 .8
$ set interface lan10 ipv6 address from provider subnet 0x10
%wait .3 .8
$ set interface lan20 ipv6 address from provider subnet 0x20
%wait .3 .8
$ set router-advert lan10 prefix auto deprecate-old
%wait .3 .8
$ set router-advert lan20 prefix auto deprecate-old
%wait .3 .8
$ commit confirmed 5
%wait 2 4
commit complete, rolls back in 5 minutes unless confirmed
$ exit
%prompt fw01>
%wait .1 .2
$ exit
%prompt
%wait .1 .2
$ sleep 20; ip -6 addr show dev @{nic} scope global | grep -oE 'inet6 [^ ]+|deprecated'; ping -6 -c 2 -q www.wikipedia.example | tail -2 | head -1
%wait 22 25
inet6 2001:db8:@{hex 4}:10:@{hex 4}:@{hex 4}:@{hex 4}:@{hex 4}/64
inet6 @{p6}:10:@{hex 4}:@{hex 4}:@{hex 4}:@{hex 4}/64
deprecated
2 packets transmitted, 2 received, @{green 0% packet loss}, time 1001ms
%thought new address, and the old one is marked as deprecated, so nothing new uses it. nobody has to restart
$ for i in 1 2 3; do curl -so /dev/null -w 'connect %{time_connect}  total %{time_total}  %{remote_ip}\n' https://www.wikipedia.example/; done; ssh fw01.@{dom} commit
%wait 1 2
connect @{green 0.01@{int 1 9}}  total 0.0@{int 60 99}  @{w6}
connect @{green 0.01@{int 1 9}}  total 0.0@{int 60 99}  @{w6}
connect @{green 0.01@{int 1 9}}  total 0.0@{int 60 99}  @{w6}
commit complete
%thought and is the firewall also there for ipv6? half of the world forgets that
$ ssh oob.@{dom} "nmap -6 -Pn -T4 --top-ports 200 $(ip -6 addr show dev @{nic} scope global | grep -oE '2001[^/]+' | head -1)" | tail -3
%wait 12 22
All 200 scanned ports are in ignored states.
Not shown: 200 filtered tcp ports (no-response)
Nmap done: 1 IP address (1 host up) scanned in @{int 11 20}.@{int 10 99} seconds
%vim ~/ansible/files/check_v6.sh
#!/bin/bash
# nobody notices when ipv6 is broken, because ipv4 takes over after a moment
t4=$(curl -4 -sm 5 -o /dev/null -w '%{time_connect}' https://www.wikipedia.example/)
t6=$(curl -6 -sm 5 -o /dev/null -w '%{time_connect}' https://www.wikipedia.example/) ||
    { echo "CRITICAL - ipv6 does not work, everybody waits 200 ms per site"; exit 2; }
echo "OK - v4 ${t4}s v6 ${t6}s"
%end
$ bash ~/ansible/files/check_v6.sh
%wait .2 .5
OK - v4 0.01@{int 1 9}s v6 0.01@{int 1 9}s
%notes
provider changed our ipv6 prefix on @{ago 16d %e %B}, ours was typed in by hand
everything waited 200 ms for ipv6 and then used ipv4. sixteen days, and nobody could say what was wrong
prefix now comes from the provider by itself. check added, because this fails in silence
%end
%shownotes
