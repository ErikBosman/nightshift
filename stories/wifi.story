%title Unknown access point
%about finding an access point that nobody put there
%group network
%let ss = @{Org}-Office
%let r1 = hex 2
%let r2 = hex 2
%let rog = a4:bb:6d:@{r1}:@{r2}:@{hex 2}
%let ok1 = 00:1b:21:@{hex 2}:@{hex 2}:@{hex 1}0
%let sw = int 3 9
%let port = int 11 46
%log unknown access point, listening only
%cd ~/work/@{org}-wifi
$ mkdir -p work/@{org}-wifi && cd $_
$ nmcli -f IN-USE,BSSID,SSID,CHAN,SIGNAL,SECURITY dev wifi list | head -12
%wait 2 4
IN-USE  BSSID              SSID              CHAN  SIGNAL  SECURITY
*       @{ok1}  @{ss|<16}  36    81      WPA3 802.1X
        00:1b:21:@{hex 2}:@{hex 2}:@{hex 1}0  @{ss|<16}  52    64      WPA3 802.1X
        @{rog}  @{ss|<16}  6     @{int 70 88}      @{yellow WPA2}
        00:1b:21:@{hex 2}:@{hex 2}:@{hex 1}1  @{Org}-Guest   36    80      WPA2
        @{mac}  coffee-corner     11    31      WPA2
        @{mac}  Printer-direct    1     28      WPA2
%thought third one has our name, but no 802.1x and another maker. not ours
$ grep -ic '@{rog}' ~/inventory/access-points.csv; grep -c '' ~/inventory/access-points.csv
0
@{int 18 44}
$ curl -s https://standards-oui.example/oui.txt | grep -i "$(echo @{rog} | cut -c1-8)"
%wait 1 3
@{up @{rog|.8}}   (hex)		Cheap Router Factory Co., Ltd.
%thought home router. evil twin, or a colleague with bad coverage. first listen
$ sudo iw dev wlan1 set monitor none && sudo ip link set wlan1 up && sudo iw dev wlan1 set channel 6
%secret [sudo] password for @{me}:
$ sudo timeout 120 tcpdump -i wlan1 -w rogue.pcap 'wlan addr3 @{rog}'
tcpdump: listening on wlan1, link-type IEEE802_11_RADIO (802.11 plus radiotap header), snapshot length 262144 bytes
%wait 119 122
@{int 2100 6900} packets captured
@{int 7000 9900} packets received by filter
0 packets dropped by kernel
$ tshark -r rogue.pcap -Y 'wlan.fc.type_subtype==8' -T fields -e wlan.ssid -e wlan.ds.current_channel -e wps.device_name -e wps.model_name | sort | uniq -c
%wait 1 3
   @{int 1100 1190} @{ss}	6	Wireless Router	WR-@{int 100 900}N
$ tshark -r rogue.pcap -Y 'wlan.fc.type==2 && wlan.fc.tods==1' -T fields -e wlan.sa | sort | uniq -c | sort -rn
%wait 1 3
%let cl = mac
    @{int 400 900} @{cl}
      @{int 12 60} @{mac}
%thought two devices use it. do we know them
$ grep -iE '@{cl}' ~/inventory/dhcp-leases.txt
@{ip}  @{cl}  tablet-meeting-@{int 1 6}  @{ago 8d %Y-%m-%d}
%thought our own tablet of the meeting room. so its password was typed in by hand. is the router on our network?
$ ssh sw@{sw}.@{dom} 'show mac address-table' | grep -i "$(echo @{rog} | cut -d: -f1-5 | tr -d : | sed 's/..../&./g')"
%wait .8 2
  10    a4bb.6d@{r1}.@{r2}@{hex 2}    DYNAMIC     Gi1/0/@{port}
%thought wired side is usually one number higher. switch @{sw}, port @{port}. it hangs on the office lan
$ ssh sw@{sw}.@{dom} 'show interface status' | grep 'Gi1/0/@{port} '
%wait .8 2
Gi1/0/@{port}  2.14 meeting room   connected    10         a-full a-1000 10/100/1000BaseTX
$ ssh sw@{sw}.@{dom} 'show logging' | grep 'Gi1/0/@{port},' | tail -3
%wait .8 2
@{ago 8d %b %e %H:%M:%S}: %LINK-3-UPDOWN: Interface GigabitEthernet1/0/@{port}, changed state to down
@{ago 8d %b %e %H:%M:%S}: %LINK-3-UPDOWN: Interface GigabitEthernet1/0/@{port}, changed state to up
@{ago 8d %b %e %H:%M:%S}: %LINEPROTO-5-UPDOWN: Line protocol on Interface GigabitEthernet1/0/@{port}, changed state to up
%thought eight days ago. what happened in 2.14 eight days ago
$ grep -h '2\.14' ~/mail/tickets/*.txt | tail -2
@{ago 9d %d %b}  @{p8}: wifi in 2.14 is bad again, presentation tomorrow, please help!!
@{ago 9d %d %b}  reply: noted, planned for next month
%thought well. there we have it. they helped themselves
%vim walk.py
"""Beep faster when the signal of one access point gets stronger."""
import re
import subprocess
import sys

cmd = ["tcpdump", "-l", "-e", "-i", "wlan1", f"wlan addr2 {sys.argv[1]}"]
with subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True) as p:
    level = -90.0
    for i, line in enumerate(p.stdout):
        m = re.search(r"(-\d+)dBm", line)
        if m:
            level += (int(m[1]) - level) * 0.2
        if i % 10 == 0:
            bar = "#" * int((level + 95) * 0.6)
            print(f"{level:6.1f} dBm  {bar}")
%end
$ sudo python3 walk.py @{rog}
%rep 6 3 -7@{int 0 6}.@{int 0 9} dBm  ############
%rep 6 3 -6@{int 0 8}.@{int 0 9} dBm  ##################
%rep 5 3 -4@{int 2 9}.@{int 0 9} dBm  #############################
@{green -31.@{int 0 9} dBm  #######################################}
^C
%thought behind the television in 2.14, with a power strip and a note: "do not unplug"
%think 40 70
$ ssh sw@{sw}.@{dom} 'configure terminal ; interface Gi1/0/@{port} ; description 2.14 meeting room, unknown router @{now %d %b} ; shutdown'
%wait 1 2
$ nmcli dev wifi rescan; sleep 5; nmcli -f BSSID,SSID,SIGNAL dev wifi list | grep '@{ss}'
%wait 5.5 7
@{ok1}  @{ss|<16}  81
00:1b:21:@{hex 2}:@{hex 2}:@{hex 1}0  @{ss|<16}  63
$ sudo iw dev wlan1 set type managed
%vim mail-@{first8}.txt
Hi @{first8},

I found the router behind the television in 2.14 and switched it off. You
asked for help and we said "next month", so I understand how it got there.

The problem: it had the same name as our own network, but with a simple
password. Any phone that remembers our network could connect to it, and
from there someone in the car park could reach the office network.

I moved an access point to 2.14 for tomorrow. Tell me if it is still slow,
then I will come and measure during your meeting.
%end
%notes
access point @{rog} in 2.14: home router of @{first8}, since eight days, on the office lan
no attack. port is off, tablet moved back to the real network
the office wifi in 2.14 is bad: only -7@{int 1 5} dBm. extra access point placed
turn on 802.1x on wall sockets, then this cannot happen again
%end
%shownotes
