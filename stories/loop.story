%title Network loop
%about an office where nothing works any more
%group network
%let sw = int 2 7
%let p1x = int 3 20
%let p2x = int 25 46
%let pps = int 390000 900000
%log network of @{Org} is down, or almost
$ ping -c 6 sw1.@{dom}
%wait 1 2
PING sw1.@{dom} (@{net}.2) 56(84) bytes of data.
%pace 1
64 bytes from sw1.@{dom} (@{net}.2): icmp_seq=1 ttl=254 time=@{int 800 1900} ms
64 bytes from sw1.@{dom} (@{net}.2): icmp_seq=4 ttl=254 time=@{int 1900 2900} ms (DUP!)
64 bytes from sw1.@{dom} (@{net}.2): icmp_seq=4 ttl=254 time=@{int 1900 2900} ms (DUP!)

--- sw1.@{dom} ping statistics ---
6 packets transmitted, 2 received, +1 duplicates, 66.6667% packet loss, time 5071ms

%thought duplicates. a packet that comes back twice walked in a circle
$ sudo timeout 3 tcpdump -nni any -c 200000 broadcast 2>&1 | tail -3
%secret [sudo] password for @{me}:
%wait 3 3.3
@{int 160000 199000} packets captured
@{int 400000 900000} packets received by filter
@{int 200000 600000} packets dropped by kernel
$ sudo tcpdump -nni any -c 2000 broadcast -w s.pcap 2>/dev/null; tshark -r s.pcap -T fields -e eth.src -e _ws.col.Info | sort | uniq -c | sort -rn | head -4 | cut -c1-90
%wait 1.5 3
    @{int 900 1100} @{mac}	Who has @{ip}? Tell @{ip}
    @{int 500 800} @{mac}	Who has @{net}.1? Tell @{ip}
     @{int 60 200} @{mac}	DHCP Discover - Transaction ID 0x@{hex 8}
      @{int 9 40} @{mac}	Who has @{ip}? Tell @{ip}
%thought a thousand times the same question. so a storm. not an attack, a cable
%thought ssh to the switches is hopeless. there is a serial line from the management box
$ ssh oob.@{dom}
%wait .6 1.4
%prompt oob:~$
$ picocom -b 9600 /dev/ttyUSB0
picocom v3.1
Type [C-a] [C-h] to see available commands
Terminal ready
%wait .5 1
%prompt sw1#
$ show processes cpu | include CPU
%wait 2 5
CPU utilization for five seconds: @{red 99%/61%}; one minute: 99%; five minutes: 97%
$ show interfaces | include line protocol is up|input rate|output rate
%wait 3 6
%pace .1
Port-channel1 is up, line protocol is up (connected)
  30 second input rate @{int 800 990}000000 bits/sec, @{pps} packets/sec
  30 second output rate @{int 1000 9000}000 bits/sec, @{int 1000 4000} packets/sec
Port-channel@{sw} is up, line protocol is up (connected)
  30 second input rate @{red @{int 900 999}000000 bits/sec, @{pps} packets/sec}
  30 second output rate @{int 900 999}000000 bits/sec, @{pps} packets/sec
Port-channel9 is up, line protocol is up (connected)
  30 second input rate @{int 100 900}000 bits/sec, @{int 100 900} packets/sec
  30 second output rate @{int 900 999}000000 bits/sec, @{pps} packets/sec
%thought comes in from switch @{sw}. cut that one off, then the rest can breathe
$ configure terminal
%prompt sw1(config)#
$ interface port-channel @{sw}
%prompt sw1(config-if)#
$ shutdown
%wait 2 4
@{now %b %e %H:%M:%S}: %LINK-5-CHANGED: Interface Port-channel@{sw}, changed state to administratively down
$ end
%prompt sw1#
$ show processes cpu | include CPU
%wait .5 1
CPU utilization for five seconds: @{green 7%/1%}; one minute: 81%; five minutes: 92%
%thought there. everybody works again, except floor @{sw}
$ exit
%prompt oob:~$
%wait .5 1
Thanks for using picocom
$ picocom -b 9600 /dev/ttyUSB@{sw}
picocom v3.1
Terminal ready
%wait .5 1
%prompt sw@{sw}#
$ show logging | include MACFLAP|SPANTREE|BPDU
%wait 1 2
%pace .1
@{ago 14m %b %e %H:%M:%S}: %SW_MATM-4-MACFLAP_NOTIF: Host @{hex 4}.@{hex 4}.@{hex 4} in vlan 10 is flapping between port Gi1/0/@{p1x} and port Gi1/0/@{p2x}
@{ago 13m %b %e %H:%M:%S}: %SW_MATM-4-MACFLAP_NOTIF: Host @{hex 4}.@{hex 4}.@{hex 4} in vlan 10 is flapping between port Gi1/0/@{p1x} and port Gi1/0/@{p2x}
@{ago 12m %b %e %H:%M:%S}: %SW_MATM-4-MACFLAP_NOTIF: Host @{hex 4}.@{hex 4}.@{hex 4} in vlan 10 is flapping between port Gi1/0/@{p1x} and port Po1
%thought @{p1x} and @{p2x} see each other. but spanning tree should have stopped this. why not
$ show running-config interface Gi1/0/@{p1x}
%wait .6 1.4
interface GigabitEthernet1/0/@{p1x}
 description @{sw}.@{int 10 30} desk
 switchport access vlan 10
 switchport mode access
 spanning-tree portfast
 @{yellow spanning-tree bpdufilter enable}
end

%thought bpdufilter. that says: do not listen to spanning tree on this port. so nobody guards the door
$ show running-config | count bpdufilter
%wait .6 1.4
Number of lines which match regexp = 44
%thought on 44 ports. somebody wanted to get rid of a message in the log
$ show cdp neighbors Gi1/0/@{p1x}
%wait .5 1

Total cdp entries displayed : 0
$ show mac address-table interface Gi1/0/@{p1x} | include DYNAMIC
%wait .5 1
  10    @{hex 4}.@{hex 4}.@{hex 4}    DYNAMIC     Gi1/0/@{p1x}
  10    @{hex 4}.@{hex 4}.@{hex 4}    DYNAMIC     Gi1/0/@{p1x}
  10    @{hex 4}.@{hex 4}.@{hex 4}    DYNAMIC     Gi1/0/@{p1x}
%thought three machines behind one desk: a little switch under a table, with both ends of one cable in the wall
$ configure terminal
%prompt sw@{sw}(config)#
$ interface range Gi1/0/1 - 48
%prompt sw@{sw}(config-if-range)#
$ no spanning-tree bpdufilter enable
%wait .4 1
$ spanning-tree bpduguard enable
%wait 1 2
@{now %b %e %H:%M:%S}: %SPANTREE-2-BLOCK_BPDUGUARD: Received BPDU on port Gi1/0/@{p1x} with BPDU Guard enabled. Disabling port.
@{now %b %e %H:%M:%S}: %PM-4-ERR_DISABLE: bpduguard error detected on Gi1/0/@{p1x}, putting Gi1/0/@{p1x} in err-disable state
%thought and there it catches the culprit within a second
$ storm-control broadcast level 1.00
%wait .4 1
$ storm-control action trap
%wait .4 1
$ end
%prompt sw@{sw}#
$ write memory
%wait 2 4
Building configuration...
[OK]
$ show interfaces status err-disabled
%wait .5 1
Port      Name               Status       Reason               Err-disabled Vlans
Gi1/0/@{p1x|<4} @{sw}.@{int 10 30} desk          err-disabled bpduguard
$ exit
%prompt oob:~$
$ exit
logout
Connection to oob.@{dom} closed.
%prompt
%thought now floor @{sw} back on
$ ssh sw1.@{dom} 'configure terminal ; interface port-channel @{sw} ; no shutdown'
%wait .8 1.8
$ for s in 1 2 3 4 5 6 7; do printf 'sw%s ' $s; ssh sw$s.@{dom} 'show running-config | count bpdufilter' | grep -oE '[0-9]+$'; done
%pace .9
sw1 0
sw2 @{int 0 1}
sw3 44
sw4 0
sw5 44
sw6 0
sw7 0
%thought two more floors with the same idea. fix those now, before somebody else tidies up a cable
$ ansible-playbook -i ~/ansible/inventory/switches ~/ansible/access-ports.yml --diff | grep -E '^[+-] |changed=' | sort | uniq -c
%wait 18 32
     88 @{red - spanning-tree bpdufilter enable}
    336 @{green + spanning-tree bpduguard enable}
      7 sw : ok=4 changed=1 unreachable=0 failed=0
$ ping -c 3 -q @{net}.1 | tail -2
%wait 2 2.3
3 packets transmitted, 3 received, 0% packet loss, time 2003ms
rtt min/avg/max/mdev = 0.3@{int 10 99}/0.4@{int 10 99}/0.5@{int 10 99}/0.0@{int 10 99} ms
%notes
loop on floor @{sw}, port @{p1x} and @{p2x}: small switch under a desk with both cables in the wall
storm took everything down for about 15 minutes
the guard was off on three floors (bpdufilter). now on everywhere, plus storm control
port @{p1x} stays off until somebody has been under that desk
%end
%shownotes
