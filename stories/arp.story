%title Two of the same
%about a printer and a server that share one address
%group network
%let ip = @{net}.@{int 60 89}
%let m1 = 00:1b:21:@{hex 2}:@{hex 2}:@{hex 2}
%let m2 = 3c:97:0e:@{hex 2}:@{hex 2}:@{hex 2}
%log scan server disappears a few times an hour, and is back before i can look
$ ping -i .5 -c 60 @{ip} | grep -vE 'time=[0-3]\.' | head -8
%wait 30 31
PING @{ip} (@{ip}) 56(84) bytes of data.
64 bytes from @{ip}: icmp_seq=@{int 9 14} ttl=@{yellow 255} time=4.@{int 10 90} ms
64 bytes from @{ip}: icmp_seq=@{int 15 19} ttl=@{yellow 255} time=4.@{int 10 90} ms
64 bytes from @{ip}: icmp_seq=@{int 40 44} ttl=@{yellow 255} time=5.@{int 10 90} ms

60 packets transmitted, 60 received, 0% packet loss, time @{int 29500 29900}ms
%thought no loss, but sometimes ttl 255 instead of 64, and slower. that is not the same machine answering
$ sudo arping -I @{nic} -c 6 @{ip}
%secret [sudo] password for @{me}:
%wait 5 6
ARPING @{ip} from @{lanip} @{nic}
Unicast reply from @{ip} [@{up @{m1}}]  0.8@{int 10 90}ms
Unicast reply from @{ip} [@{red @{up @{m2}}}]  2.1@{int 10 90}ms
Unicast reply from @{ip} [@{up @{m1}}]  0.7@{int 10 90}ms
Unicast reply from @{ip} [@{red @{up @{m2}}}]  2.4@{int 10 90}ms
Sent 6 probes (1 broadcast(s))
Received 7 response(s)
%thought two machines both say "that is me". whoever answers last, gets the packets
$ grep -iE '@{m1}|@{m2}' ~/inventory/*.csv; curl -s https://standards-oui.example/oui.txt | grep -iE "$(echo @{m1} | cut -c1-8 | tr : -)|$(echo @{m2} | cut -c1-8 | tr : -)" | cut -c1-60
%wait .8 2
/home/@{me}/inventory/hosts.csv:scan01,@{ip},@{m1},@{ago 800d %Y-%m-%d}
00-1B-21   (hex)		Server Boards Inc
3C-97-0E   (hex)		Office Printing Solutions
%thought the first is our scan server. the second is a printer. somebody typed an address into a printer
$ sudo ip neigh replace @{ip} lladdr @{m2} dev @{nic} nud permanent && curl -sm 4 http://@{ip}/ | grep -ioE '<title>[^<]+|Location: [^<]+|Serial[^<]+'
%wait .8 2
<title>OfficeJet Colour 4500
Location: not set
Serial number: @{HEX 10}
%thought nice trick: tell my own computer that the address belongs to the printer, and then i can visit it
$ curl -s http://@{ip}/network.html | sed 's/<[^>]*>/ /g' | grep -E 'IP|DHCP|Method|Uptime'
%wait .4 1
  Method            @{red Manual}
  IP address        @{ip}
  DHCP              off
  Uptime            @{int 3 8} days
$ curl -s http://@{ip}/jobs.html | sed 's/<[^>]*>/ /g' | grep -E '[0-9]{2}:[0-9]{2}' | head -4
%wait .4 1
  @{ago 1d %d-%m %H:%M}   @{u9|<13} @{int 1 9} pages
  @{ago 1d %d-%m %H:%M}   @{u5|<13} @{int 1 9} pages
  @{ago 2d %d-%m %H:%M}   @{u9|<12} @{int 10 40} pages
%thought used by @{u9} and @{u5}. those are both at sales, second floor. ask before i change it
%think 40 90
%thought @{first9}: "the old one was broken so we put in a new one, the man in the shop said just pick a free number"
$ curl -s -X POST http://@{ip}/network.html -d 'method=dhcp&hostname=print-sales' | grep -ioE 'saved|restart[^<]*'
%wait 1 3
Saved
restart in 5 seconds
$ sudo ip neigh del @{ip} dev @{nic}; sleep 30; sudo arping -I @{nic} -c 4 @{ip} | awk '/reply/{print $5}' | sort | uniq -c
%wait 34 37
      4 [@{up @{m1}}]
%thought only the scan server left. where is the printer now
$ ssh dc01-log.@{dom} "dhcp leases | grep -i '@{m2}'"
%wait .7 1.6
@{net}.@{int 120 200}   @{m2}   print-sales   new
$ ssh dc01-log.@{dom} "dhcp reserve @{m2} --name print-sales --ip @{net}.95 --note 'sales, 2nd floor' && dns add print-sales @{net}.95"
%wait .8 1.8
reserved
added
$ ssh print01.@{dom} "sudo lpadmin -p sales -v ipp://print-sales.@{dom}/ipp/print -E && lpstat -p sales"
%wait 1 3
printer sales is idle.  enabled since @{now %a %d %b %Y %I:%M:%S %p %Z}
%thought are there more of those out there
%vim dup.py
"""Listen to who claims which address. Two owners for one address = trouble."""
import collections
import sys

from scapy.all import ARP, Ether, srp

nic, net = sys.argv[1:]
owners = collections.defaultdict(set)
for _ in range(4):                      # the slow ones do not answer each time
    got, _ = srp(Ether(dst="ff:ff:ff:ff:ff:ff") / ARP(pdst=net), iface=nic, timeout=3, verbose=0)
    for _, r in got:
        owners[r.psrc].add(r.hwsrc)
for ip, macs in sorted(owners.items()):
    if len(macs) > 1:
        print(ip, *sorted(macs))
print(len(owners), "addresses seen")
%end
$ sudo python3 dup.py @{nic} @{net}.0/24
%wait 13 16
@{int 110 210} addresses seen
%thought no others. and next time the switch may shout by itself
$ sudo cp dup.py /usr/local/lib/ && echo '17 7 * * 1-5 root python3 /usr/local/lib/dup.py @{nic} @{net}.0/24 | grep -v seen' | sudo tee /etc/cron.d/dup
17 7 * * 1-5 root python3 /usr/local/lib/dup.py @{nic} @{net}.0/24 | grep -v seen
%notes
new printer of sales had the address of the scan server, chosen by hand
printer now gets its address from us (.95), name print-sales. scan01 is stable again
daily check for double addresses. and: the shop should not pick our numbers
%end
%shownotes
