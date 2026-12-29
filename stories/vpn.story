%title Slow VPN
%about a VPN that works, except for everything that is big
%group network
%let mtu = 1420
%let r = int 28 44
%log working from home at @{Org}: "teams works, files do not open, website of the intranet stays white"
$ sudo wg-quick up work && ping -c 2 -q files.@{dom} | tail -2
%secret [sudo] password for @{me}:
%wait 2 4
[#] ip link add work type wireguard
[#] wg setconf work /dev/fd/63
[#] ip -4 address add 10.99.0.@{int 5 200}/24 dev work
[#] ip link set mtu @{mtu} up dev work
2 packets transmitted, 2 received, 0% packet loss, time 1001ms
rtt min/avg/max/mdev = 1@{int 1 9}.1/1@{int 1 9}.9/2@{int 0 3}.4/1.2 ms
$ curl -sm 8 -o /dev/null -w 'code %{http_code}  got %{size_download} bytes in %{time_total}s\n' https://intranet.@{dom}/; curl -sm 8 -o /dev/null -w 'code %{http_code}  got %{size_download} bytes in %{time_total}s\n' https://intranet.@{dom}/robots.txt
%wait 8 8.4
code @{red 000}  got 0 bytes in 8.00@{int 1 9}s
code 200  got 26 bytes in 0.0@{int 61 90}s
%thought small works, big does not. nearly always the same story: a packet that does not fit, and nobody says so
$ for s in 1200 1300 1352 1372 1392; do ping -M do -c 1 -W 1 -s $s files.@{dom} >/dev/null && echo "$s ok" || echo "$s @{red lost}"; done
%wait 3 4
1200 ok
1300 ok
1352 @{red lost}
1372 @{red lost}
1392 @{red lost}
%thought lost, not "message too long". so somewhere the packet dies in silence. find the exact edge
%vim mtu.sh
#!/bin/bash
# binary search for the largest packet that comes back
host=$1 low=1000 high=1500
while [ $((high - low)) -gt 1 ]; do
    mid=$(((low + high) / 2))
    if ping -M do -c 2 -i .2 -W 1 -s $((mid - 28)) "$host" >/dev/null 2>&1; then
        low=$mid
    else
        high=$mid
    fi
done
echo "$host $low"
%end
$ bash mtu.sh files.@{dom}; bash mtu.sh vpn.@{dom}
%wait 14 20
files.@{dom} 1332
vpn.@{dom} 1412
%thought outside the tunnel 1412 fits, wireguard takes 80 off that: 1332. but the tunnel thinks it is @{mtu}. where do those 88 bytes go
$ tracepath -n vpn.@{dom} | head -6
%wait 2 5
 1?: [LOCALHOST]                      pmtu 1500
 1:  192.168.1.1                                           0.@{int 300 900}ms
 2:  100.64.@{int 1 60}.1                                          @{int 5 9}.1@{int 10 90}ms @{yellow pmtu 1412}
 3:  198.51.100.@{int 1 20}                                         @{int 9 12}.4@{int 10 90}ms
 4:  no reply
%thought second hop: the provider puts everything in a tunnel of its own. new fibre in this street, ds-lite. so it depends on where people live
$ grep -hE 'slow|white|vpn' ~/mail/tickets/*.txt | awk -F: '{print $1}' | sort | uniq -c | sort -rn | head -4; grep -hE 'provider' ~/mail/tickets/vpn*.txt | sort | uniq -c
      @{int 9 20} @{ago 3d %d %b}
      @{int 4 8} @{ago 2d %d %b}
     @{int 11 18} provider: @{yellow FibreNow}
      1 provider: other
%thought all with the same provider. that also fits
%thought two repairs. on my side a smaller size, and on the server make tcp ask for smaller pieces by itself. the second one helps everybody at once
$ ssh vpn.@{dom} 'ip -br link show wg0; ip link show wg0 | grep -o "mtu [0-9]*"; sudo nft list ruleset | grep -c maxseg'
%wait .8 1.8
wg0              UNKNOWN        <POINTOPOINT,NOARP,UP,LOWER_UP>
mtu 1420
0
$ ssh vpn.@{dom}
%wait .6 1.4
Last login: @{ago 11d %a %b %e %H:%M:%S %Y} from @{vpnip}
%prompt [@{me}@vpn ~]$
%vim /etc/nftables/clamp.nft
# tell both sides of every connection through the vpn to send smaller pieces,
# because some providers have a tunnel of their own
table inet clamp {
    chain forward {
        type filter hook forward priority mangle; policy accept;
        iifname "wg0" tcp flags syn tcp option maxseg size set rt mtu
        oifname "wg0" tcp flags syn tcp option maxseg size set 1240
    }
}
%end
$ sudo nft -c -f /etc/nftables/clamp.nft && sudo nft -f /etc/nftables/clamp.nft && echo 'include "/etc/nftables/clamp.nft"' | sudo tee -a /etc/sysconfig/nftables.conf
%secret [sudo] password for @{me}:
include "/etc/nftables/clamp.nft"
$ exit
%prompt
%wait .1 .3
logout
Connection to vpn.@{dom} closed.
$ curl -sm 8 -o /dev/null -w 'code %{http_code}  got %{size_download} bytes in %{time_total}s\n' https://intranet.@{dom}/
%wait .1 .3
code 200  got @{int 100000 300000} bytes in 0.1@{int 10 90}s
%thought there it is, without changing anything on the laptops. udp does not listen to this, so also lower the size in the settings we hand out
$ ssh vpn.@{dom} "sudo sed -i 's/^MTU = 1420/MTU = 1280/' /etc/wireguard/client.template && grep MTU /etc/wireguard/client.template"
%wait .7 1.5
MTU = 1280
$ sudo ip link set mtu 1280 dev work && iperf3 -c files.@{dom} -t 5 | tail -4 | head -2
%wait 5.5 6
[ ID] Interval           Transfer     Bitrate         Retr
[  5]   0.00-5.00   sec   @{int 90 130} MBytes   @{int 160 220} Mbits/sec    @{int 0 4}             sender
%thought 1280 always works, everywhere, also in hotels. half a percent slower, nobody will notice
%notes
FibreNow has 1412 instead of 1500, the vpn did not know and big packets disappeared
server now asks for smaller pieces (mss), new settings use mtu 1280
people do not have to do anything. provider drops the "too big" message, sent them a mail
%end
$ sudo wg-quick down work
%wait .5 1
[#] ip link delete dev work
%shownotes
