%title Plant network
%about listening in on a factory network, hands off
%group network
%let plc = @{net}.21
%let plc2 = @{net}.22
%let hmi = @{net}.50
%let eng = @{net}.61
%let odd = @{net}.@{int 120 240}
%let fr = int 210000 480000
%let t0 = epoch 30h
%log plant network @{org}, passive only. do not send anything
%cd ~/work/@{org}-plant
$ cd work/@{org}-plant && cat RULES
span port only. no scans, no pings, no logins.
if a pump stops tonight it is your fault, even if it is not.
call @{first3} before you plug in anything.
$ capinfos -Tmu plant-24h.pcapng | tr ',' '\n' | head -3; tshark -r plant-24h.pcapng -q -z io,phs | grep -vE '^=' | head -26
%wait 9 16
Filter: 

eth                                      frames:@{fr} bytes:@{calc fr * 91}
  ip                                     frames:@{calc fr - 4120} bytes:@{calc fr * 90}
    tcp                                  frames:@{calc fr - 31800} bytes:@{calc fr * 82}
      mbtcp                              frames:@{calc fr // 2} bytes:@{calc fr * 38}
        modbus                           frames:@{calc fr // 2} bytes:@{calc fr * 38}
      s7comm                             frames:@{int 8000 19000} bytes:@{int 900000 1900000}
      http                               frames:@{int 200 800} bytes:@{int 90000 400000}
      telnet                             frames:@{int 60 190} bytes:@{int 5000 19000}
    udp                                  frames:27680 bytes:@{int 2000000 4000000}
      ntp                                frames:@{int 900 1900} bytes:@{int 80000 160000}
      nbns                               frames:@{int 3000 9000} bytes:@{int 300000 900000}
  arp                                    frames:4120 bytes:247200
%thought telnet. in @{now %Y}
$ tshark -r plant-24h.pcapng -Y 'mbtcp && tcp.dstport==502' -T fields -e ip.src -e ip.dst | sort | uniq -c | sort -rn
%wait 9 16
@{calc fr // 6|>7} @{hmi}	@{plc}
@{calc fr // 9|>7} @{hmi}	@{plc2}
     @{int 310 480} @{eng}	@{plc}
      @{red 14} @{odd}	@{plc}
%thought the panel and the engineering laptop belong there. who is the last one
$ tshark -r plant-24h.pcapng -Y 'ip.src==@{odd} && modbus' -T fields -e frame.time -e modbus.func_code -e modbus.reference_num -e modbus.word_cnt
%wait 9 16
%rep 12 0 @{at t0 @{calc i * 3} %b %e, %Y %H:%M:%S}.@{int 100000000 999999999} @{now %Z}	3	@{calc i * 100 - 100}	100
@{at t0 41 %b %e, %Y %H:%M:%S}.@{int 100000000 999999999} @{now %Z}	43	0	
@{at t0 44 %b %e, %Y %H:%M:%S}.@{int 100000000 999999999} @{now %Z}	3	40001	10
%thought function 3 is read. 43 is "who are you". someone took inventory, no writes
$ tshark -r plant-24h.pcapng -Y 'modbus.func_code in {5,6,15,16}' -T fields -e ip.src -e modbus.func_code -e modbus.reference_num -e modbus.regval_uint16 | sort | uniq -c | sort -rn | head
%wait 9 16
    @{int 400 900} @{hmi}	6	211	1
    @{int 400 900} @{hmi}	6	211	0
     @{int 20 60} @{hmi}	16	300	@{int 40 60},@{int 70 90}
      3 @{eng}	16	100	@{int 1000 1900}
%thought writes only from the panel and from engineering. good
$ tshark -r plant-24h.pcapng -Y 'eth.src && ip.src==@{odd}' -T fields -e eth.src -c 1; tshark -r plant-24h.pcapng -Y 'ip.src==@{odd} && nbns' -T fields -e nbns.name | sort -u | head -3
%wait 9 16
@{mac}
%let nb = @{pick VENDOR-LT;SERVICE;MAINT}-@{int 2 19}
@{nb}<00>
@{nb}<20>
WORKGROUP<00>
%thought a service laptop from a supplier, sounds like it
$ tshark -r plant-24h.pcapng -q -z follow,tcp,ascii,$(tshark -r plant-24h.pcapng -Y telnet -T fields -e tcp.stream | head -1) | head -24
%wait 9 16
===================================================================
Follow: tcp,ascii
Filter: tcp.stream eq @{int 90 900}
Node 0: @{eng}:@{int 49000 60000}
Node 1: @{net}.2:23
	24
User Access Verification

	12
Username: 
5
plant
	12
Password: 
6
plant1
	19
SW-HALL-1>show clock
	34
*@{at t0 -4000 %H:%M:%S}.112 @{now %Z} @{at t0 -4000 %a %b %e %Y}
%thought switch password over telnet, readable for everyone on the span port
$ tshark -r plant-24h.pcapng -Y 'ip.dst != @{net}.0/24 && ip.dst != 224.0.0.0/4 && !(ip.dst==255.255.255.255)' -T fields -e ip.src -e ip.dst -e tcp.dstport | sort | uniq -c | sort -rn | head
%wait 9 16
     96 @{net}.51	@{ext}	443
     24 @{net}.51	@{ext}	123
%thought this network should have no way out
$ grep -A3 '@{net}.51' inventory.csv || echo 'not in inventory'
not in inventory
$ tshark -r plant-24h.pcapng -Y 'ip.src==@{net}.51 && tls.handshake.type==1' -T fields -e tls.handshake.extensions_server_name | sort | uniq -c
%wait 9 16
     96 gateway.remote-assist.example
%thought a remote support box. every 15 minutes. somebody has a door here and nobody knows
%vim map.txt
                   office network
                         |
                    [firewall]            <- no rule for .51, so how?
                         |
   SW-HALL-1  @{net}.2   (telnet, plant/plant1)
     |          |          |           |
   [PLC]      [PLC]      [HMI]     [engineering]
   .21 pumps  .22 oven   .50       .61
     |
     +---- .51  remote support box, 4G modem?  not in inventory
     +---- .@{pick 131;177;204}? service laptop, @{at t0 0 %a %H:%M}, read only
%end
%notes
1 unknown box @{net}.51 calls gateway.remote-assist.example 96x a day. own 4G line?
2 @{nb} read all registers of the pump plc, @{at t0 0 %a %H:%M}. no writes. ask who was there
3 telnet on the switch, password visible
4 plc accepts writes from any address. only good manners protect it
nothing sent, nothing touched
%end
%vim mail-@{first3}.txt
Hi @{first3},

Three questions before I write the report:

1. There is a small box at @{net}.51 that contacts a remote support
   company four times an hour. Whose is it? Please do not unplug it before
   we know what it does.
2. A laptop called @{nb} was connected on @{at t0 0 %A} at @{at t0 0 %H:%M}. Was that
   planned maintenance?
3. Who knows the password of the switch in hall 1? The honest answer is
   fine. It is easy to read on the network.

Nothing is broken, and I did not touch anything.
%end
%shownotes
