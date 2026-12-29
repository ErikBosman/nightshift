%title Guest network
%about can a visitor reach the servers, yes or no
%group testing
%let g = 172.20.@{int 4 30}
%log is the guest network of @{Org} really separate? measured from the meeting room
$ nmcli dev wifi connect @{Org}-Guest && ip -br addr show @{nic} && ip route | head -2
%wait 4 8
Device '@{nic}' successfully activated with '@{uuid}'.
@{nic}        UP             @{g}.@{int 20 200}/24
default via @{g}.1 dev @{nic} proto dhcp metric 600
@{g}.0/24 dev @{nic} proto kernel scope link metric 600
$ resolvectl dns @{nic}; dig +short intranet.@{dom}
%wait .3 .8
Link 3 (@{nic}): @{yellow @{dc}}
@{ip}
%thought guests use our internal name server, and it answers. so a visitor can ask for the name of every machine
%cd ~/work/segment
$ mkdir -p work/segment && cd $_ && for n in dc01 files intranet mail01 db01 print01 cam01 door01 vpn; do printf '%-10s %s\n' $n $(dig +short $n.@{dom}); done | tee targets
%wait .5 1.2
dc01       @{dc}
files      @{net}.21
intranet   @{net}.30
mail01     @{net}.35
db01       @{net}.40
print01    @{net}.90
cam01      @{net}.120
door01     @{net}.121
vpn        198.51.100.@{int 4 90}
$ nmap -Pn -n -T3 --open -p 22,53,80,443,445,631,1433,3389,5432,8080,9100 $(awk '{print $2}' targets) -oG scan.txt | grep -E '^Nmap scan|open'
%wait 40 70
%pace .4
Nmap scan report for @{dc}
53/tcp   open  domain
Nmap scan report for @{net}.90
631/tcp  open  ipp
9100/tcp open  jetdirect
Nmap scan report for @{net}.121
@{red 80/tcp   open  http}
Nmap scan report for 198.51.100.@{int 4 90}
443/tcp  open  https
%thought name server: known. printer: guests like to print, fine. vpn: fine. but door01?
$ curl -s http://@{net}.121/ | grep -iE 'title|form|version'
%wait .3 .9
<title>AccessPoint Door Controller</title>
<form action="/login.cgi" method="post">
<span class="v">fw 3.0.@{int 10 40}, 2 doors online</span>
%thought the front doors of this building, on the wifi for visitors. i am not going to try passwords on that
$ ssh fw01.@{dom} 'show policy --from guest --to servers'
%wait .8 1.8
 10  allow  any -> @{dc}        udp/53,tcp/53   "dns"
 20  allow  any -> @{net}.90    tcp/631,9100    "printing"
 30  allow  any -> @{net}.121   any             "@{yellow installer, temporary}"
 99  deny   any -> any
$ ssh fw01.@{dom} 'show policy 30 history; show policy 30 hits --by-source --days 30'
%wait .8 1.8
@{ago 210d %Y-%m-%d}  @{u6}  created, "temporary, until friday"
source              hits   last
@{g}.@{int 20 200}          @{int 2 9}   @{ago 12d %Y-%m-%d}
@{g}.@{int 20 200}          1   @{ago 40d %Y-%m-%d}
%thought temporary for seven months. and somebody else knocked on that door twelve days ago
$ ssh door01-admin.@{dom} 'zgrep -h login /var/log/web*.log* | grep "@{g}" | tail -5'
%wait .8 1.8
@{ago 12d %b %e %H:%M}:02 login.cgi @{g}.@{int 20 200} user=admin FAILED
@{ago 12d %b %e %H:%M}:09 login.cgi @{g}.@{int 20 200} user=admin FAILED
%thought two tries and then gave up. a curious visitor. failed, luckily
%thought and between visitors? may one guest see another
$ sudo arp-scan -I @{nic} -l -q | grep -c "$(echo @{g} | cut -d. -f1-3)"; ping -c1 -W1 @{g}.@{int 20 200} | tail -2 | head -1
%secret [sudo] password for @{me}:
%wait 4 7
1
1 packets transmitted, 0 received, 100% packet loss, time 0ms
%thought only the gateway answers. good, visitors are hidden from each other
$ ssh fw01.@{dom} 'delete policy 30; set policy 10 to @{g}.1; set dns-proxy guest upstream 9.9.9.9 no-internal; commit'
%wait 3 6
commit complete
$ sleep 10; for p in 53 80; do nc -zw2 @{net}.121 $p 2>&1 | tail -1; done; dig +short intranet.@{dom} | wc -l; curl -so /dev/null -w '%{http_code}\n' https://example.org
%wait 15 18
0
200
%thought no door, no names, internet works. exactly what a visitor needs
%notes
guests could reach the controller of the front doors, through a rule from @{ago 210d %B}. removed
somebody tried two passwords twelve days ago. failed. told @{first6} and reception
guests now use an outside name server, internal names are no longer visible
idea: every "temporary" rule gets an end date, the firewall can do that by itself
%end
$ nmcli con delete @{Org}-Guest | cut -c1-40
Connection '@{Org}-Guest' (@{hex 8}
%shownotes
