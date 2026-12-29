%title Wrong address
%about computers that get an address from a stranger
%group network
%let rm = @{mac}
%let port = int 3 44
%let sw = int 2 6
%log floor 3: half of the computers have no internet after the weekend
$ ssh ws-@{int 100 480}.@{dom} ipconfig /all 2>/dev/null | grep -E 'IPv4|Gateway|DHCP Server|DNS Servers'
%wait .8 2
   IPv4 Address. . . . . . . . . . . : @{red 192.168.0.@{int 100 199}}(Preferred)
   Default Gateway . . . . . . . . . : 192.168.0.1
   DHCP Server . . . . . . . . . . . : @{red 192.168.0.1}
   DNS Servers . . . . . . . . . . . : 192.168.0.1
%thought 192.168.0 is not ours, we use @{net}. somebody else hands out addresses. who answers when i ask
$ sudo nmap --script broadcast-dhcp-discover -e @{nic} 2>/dev/null | grep -E 'Response|Server Id|IP Offered|Router'
%secret [sudo] password for @{me}:
%wait 6 12
|   Response 1 of 2: 
|     IP Offered: @{net}.@{int 60 200}
|     Server Identifier: @{dc}
|     Router: @{net}.1
|   Response 2 of 2: 
|     IP Offered: 192.168.0.@{int 100 199}
|     Server Identifier: @{red 192.168.0.1}
|     Router: 192.168.0.1
%thought two answers. the fastest one wins, so it is a lottery for every computer that starts. on monday they all start
$ sudo tcpdump -nei @{nic} -c 4 'udp port 67 and src host 192.168.0.1' 2>/dev/null | awk '{print $2, $11, $12}'
%wait 9 20
@{rm} 192.168.0.1.67 >
@{rm} 192.168.0.1.67 >
@{rm} 192.168.0.1.67 >
@{rm} 192.168.0.1.67 >
$ curl -s https://standards-oui.example/oui.txt | grep -i "$(echo @{rm} | cut -c1-8 | tr : -)" | cut -c1-70
%wait .8 2
@{up @{rm|.2}}-@{int 10 90}-@{int 10 90}   (hex)		Home Networks Consumer Division
%thought a home router. with a lan port in the wall instead of the wan port. follow the address through the switches
$ for s in 1 2 3 4 5 6; do printf 'sw%s ' $s; ssh sw$s.@{dom} "show mac address-table address @{rm}" | grep -oE '(Gi|Po)[0-9/]+$'; done
%wait 5 9
%pace .5
sw1 Po@{sw}
sw2 Po1
sw3 Po1
sw4 Po1
sw5 Po1
sw6 Po1
$ ssh sw@{sw}.@{dom} 'show mac address-table address @{rm}; show interfaces status | include Gi1/0/@{port} '
%wait 1 2
  10    @{hex 4}.@{hex 4}.@{hex 4}    DYNAMIC     @{yellow Gi1/0/@{port}}
Gi1/0/@{port}  3.@{int 10 30} meeting room   connected    10         a-full a-1000 10/100/1000BaseTX
%thought off with it. a meeting room, so nobody loses work
$ ssh sw@{sw}.@{dom} 'configure terminal ; interface Gi1/0/@{port} ; shutdown ; description ROGUE DHCP @{now %d-%m}, call network'
%wait 1 2
$ sudo nmap --script broadcast-dhcp-discover -e @{nic} 2>/dev/null | grep -c 'Response'
%wait 6 11
1
%thought one answer again. the computers keep their wrong address for the time of the lease though. how long was that
$ ssh ws-@{int 100 480}.@{dom} ipconfig /all 2>/dev/null | grep 'Lease Expires'
%wait .8 2
   Lease Expires . . . . . . . . . . : @{at @{epoch 0s} 82000 %A, %B %e, %Y %I:%M:%S %p}
%thought a day. too long. push a renew to everybody who has the wrong one
$ ssh edr.@{dom} "edrctl run --where 'ip ~ 192.168.0.' --cmd 'ipconfig /release & ipconfig /renew'" | tail -3
%wait 12 25
targets   @{int 21 48}
ok        @{int 20 21}
offline   @{int 0 3}
$ ssh edr.@{dom} "edrctl count --where 'ip ~ 192.168.0.'"
%wait 1 3
0
%thought now the switch. it can do this by itself: only accept dhcp answers from the port where our server is
$ ssh sw@{sw}.@{dom}
%wait .8 1.6
%prompt sw@{sw}#
$ show ip dhcp snooping | include enabled|disabled
%wait .4 .9
Switch DHCP snooping is @{red disabled}
$ configure terminal
%prompt sw@{sw}(config)#
$ interface port-channel 1
%prompt sw@{sw}(config-if)#
$ ip dhcp snooping trust
%wait .3 .7
$ interface range Gi1/0/1 - 48
%prompt sw@{sw}(config-if-range)#
$ ip dhcp snooping limit rate 15
%wait .3 .7
$ exit
%prompt sw@{sw}(config)#
$ ip dhcp snooping vlan 10,20
%wait .3 .7
$ ip dhcp snooping
%wait .3 .7
$ no ip dhcp snooping information option
%wait .3 .7
$ end
%prompt sw@{sw}#
$ write memory
%wait 2 4
Building configuration...
[OK]
%thought first trust, then switch it on. the other way around and nobody gets an address, i did that once
$ show ip dhcp snooping binding | count DYNAMIC|dhcp-snooping
%wait 8 15
Number of lines which match regexp = @{int 2 9}
$ exit
%prompt
%wait .1 .3
Connection to sw@{sw}.@{dom} closed.
$ ansible-playbook -i ~/ansible/inventory/switches ~/ansible/access-ports.yml --tags snooping | tail -7 | awk '{print $1, $3, $4}'
%wait 20 35
%rep 6 .3 sw@{i} ok=@{int 5 7} changed=@{int 3 5}
%thought and test it: my own little server, on a test port
$ sudo timeout 20 dnsmasq -d -i @{nic} --port=0 --dhcp-range=192.168.0.10,192.168.0.20 2>&1 | grep -c DHCPOFFER; ssh sw1.@{dom} 'show logging | include DHCP_SNOOPING' | tail -1 | cut -c1-120
%wait 20 24
@{int 1 4}
@{now %b %e %H:%M:%S}: %DHCP_SNOOPING-5-DHCP_SNOOPING_UNTRUSTED_PORT: drop message on untrusted port, DHCPOFFER
%thought i make offers and nobody hears them. perfect
%notes
a home router in the meeting room on 3 gave out addresses. port off, @{int 20 48} computers fixed
somebody brought it for "better wifi" i think. note on the table: come by, we have real access points
switches now only accept addresses from our own server. tested with a fake one
%end
%shownotes
