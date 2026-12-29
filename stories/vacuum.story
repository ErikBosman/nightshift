%title Unknown device on the move
%about a device that walks through the building at night
%group funny
%let m = @{mac}
%let n = @{pick Dusty;Sir Sucks-a-Lot;Doris}
%log wifi alarm: unknown device, and it MOVES. it is alone in the building with me
$ wifictl clients --unknown
%wait .5 1.3
MAC                  AP        SIGNAL   NAME          FIRST SEEN
@{m}    ap-2-07   -61 dBm  (none)        @{ago 1h %H:%M}
$ wifictl track @{m} --interval 5 --count 6
%wait 5 5.2
%pace 5
@{now %H:%M}  ap-2-07  -61   corridor floor 2
@{now %H:%M}  ap-2-06  -55   corridor floor 2
@{now %H:%M}  ap-2-05  -58   @{yellow meeting room 2.05}
@{now %H:%M}  ap-2-05  -58   meeting room 2.05
@{now %H:%M}  ap-2-05  -57   meeting room 2.05
@{now %H:%M}  ap-2-04  -52   @{yellow finance}
%thought it goes from room to room. slowly. it stays in the meeting room for a while. it is searching for something
$ wifictl track @{m} --since 1h --path | python3 ~/tools/map.py --floor 2
%wait 1 3
%pace .3
+--------+--------+--------+--------+
| 2.07   | 2.06   | 2.05   | 2.04   |
| ~~~~~~ | ~~~~~~ | ~~~~~~ | ~~~    |
| ~~~~~~ | ~~~~~~ | ~~~~~~ | ~~~ @{red X}  |
| ~~~~~~ | ~~~~~~ | ~~~~~~ |        |
+---  ---+---  ---+---  ---+---  ---+
| ~~~~~~~~~~~~~~~~~~~~~~~~~         |
+-----------------------------------+
%thought neat straight lines. up, down, up, down. professionals. they are scanning the whole floor, room by room
$ ssh fw01.@{dom} 'show sessions --mac @{m}'
%wait .7 1.6
@{net}.@{int 60 190}  ->  203.0.113.@{int 10 200}:8883  mqtt/tls   sent @{int 2 9}.@{int 1 9} MB
%thought it is sending something out. megabytes. our floor plan?!
$ sudo tcpdump -ni @{nic} -A 'ether host @{m} and udp' -c 3 2>/dev/null | grep -oE '\{.*\}'
%secret [sudo] password for @{me}:
%wait 6 12
{"state":"busy","area_m2":@{int 90 180},"battery":61}
{"state":"busy","area_m2":@{int 181 190},"battery":60,"bag":"@{yellow 80%}"}
{"state":"@{red STUCK}","reason":"cable","battery":60,"say":"Please help me"}
%thought bag 80 percent. please help me
%thought it is a vacuum cleaner
$ grep -rih 'vacuum\|robot' ~/mail/all-staff/*.txt | tail -2
%wait .3 .7
@{ago 6d %d %b}, from @{first5}: "say hello to our new colleague @{n}! starts on monday!"
@{ago 5d %d %b}, from @{first2}: "@{first5}, which department? HR has no contract."
%thought i thought that was a trainee. i wrote "welcome @{n}!" under it. i offered to show them around
$ curl -s http://$(wifictl clients --unknown --ip-only)/api/status | jq -c '[.name, .state, .mood, .languages]'
%wait .4 1
["@{n}","stuck","sad",["en","beep"]]
%thought stuck in finance on the cable of... let me guess
$ ping -c 2 -W 1 finance-nas.@{dom} | tail -2 | head -1
%wait 2 3
2 packets transmitted, 0 received, @{red 100% packet loss}, time 1010ms
%thought it ate the storage of finance. the first employee ever to do real damage in the first week without a computer
$ curl -s -X POST http://$(wifictl clients --unknown --ip-only)/api/say -d 'text=Do not move. Help is on the way.'
%wait .3 .8
{"ok":true,"reply":"@{cyan beep}"}
%think 60 100
%thought freed. cable is back in. there were four paperclips, one earplug and a usb stick in the bag
$ ping -c 1 -W 1 finance-nas.@{dom} | grep -c ttl; lsblk -o NAME,SIZE,LABEL | grep sd
%wait 2 4
1
sda      16G @{yellow PASSWORDS_BACKUP}
%thought oh great. it found a security incident on its own. in one night. better than our audit of last year
$ sudo mount -o ro /dev/sda /mnt && ls /mnt && head -3 /mnt/*.txt; sudo umount /mnt
%wait .5 1.2
passwords.txt
backup of my passwords @{first5}
1. welcome01
2. see 1
%thought @{first5} again. so @{n} has now found more leaks than i did this month
%vim onboarding.md
# New colleague: @{n}

| | |
| --- | --- |
| Function | junior security auditor (physical) |
| Hours | 03:00 - 05:00 |
| Network | own vlan, no route to anything |
| Access | all rooms without a doorstep |
| Do not | cables of finance |
| Strong points | thorough, does not complain, finds everything |
| Weak points | stairs |
%end
$ wifictl vlan @{m} robots && wifictl name @{m} '@{n}' && ssh fw01.@{dom} 'set policy robots to vendor allow tcp/8883; set policy robots to any deny; commit'
%wait 2 4
vlan robots
ok
commit complete
$ curl -s -X POST http://robot-1.@{dom}/api/say -d 'text=Welcome to the team.' | jq -r .reply
%wait .5 1
@{cyan beep beep}
%notes
unknown device was @{n}, the new vacuum cleaner. own network now, cable of finance is taped down
found: one usb stick with all passwords of @{first5}. changed
proposal to @{first1}: give it a permanent contract
i did show it around in the end
%end
%shownotes
