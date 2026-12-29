%title Robot voices
%about phone calls that break up every day at the same time
%group network
%let t = 14
%let pbx = @{net}.25
%let s40 = @{net}.40
%log since two weeks people sound like robots, around @{t}:00
%cd ~/cases/voip
$ mkdir -p cases/voip && cd $_ && ssh pbx.@{dom} "asterisk -rx 'cdr show stats' >/dev/null; sqlite3 /var/log/asterisk/quality.db \"select strftime('%H',start) h, count(*), round(avg(mos),2), round(avg(jitter)), round(avg(loss),1) from calls where start>date('now','-7 day') group by h having h between '08' and '17'\"" | column -t -s'|'
%wait 1 3
08  @{int 40 90}   4.3@{int 1 9}  @{int 2 5}.0   0.0
09  @{int 100 190}  4.3@{int 1 9}  @{int 2 5}.0   0.0
10  @{int 100 190}  4.29  4.0   0.0
11  @{int 100 190}  4.2@{int 1 9}  @{int 2 5}.0   0.1
13  @{int 60 90}   4.3@{int 1 9}  @{int 2 5}.0   0.0
14  @{int 100 190}  @{red 2.48}  @{red 44.0}  @{red 5.1}
15  @{int 100 190}  4.3@{int 1 9}  @{int 2 5}.0   0.0
%thought mos is a grade: 4.3 is good, 2.5 is a robot under water. a bad hour in the day. something else happens then
%thought capture a call and see on which side it goes wrong
$ ssh pbx.@{dom} 'sudo timeout 40 tcpdump -i any -w - -s 200 "udp portrange 10000-20000"' > rtp.pcap 2>/dev/null; tshark -r rtp.pcap -q -z rtp,streams 2>/dev/null | awk 'NR>2 && NF>10 {print $3, $5, $9, $11, $(NF-2), $(NF-1)}' | head -5
%wait 42 47
@{ip} @{pbx} PCMA @{int 1700 1990} 0.@{int 2 9} 1.@{int 1 9}
@{pbx} @{ip} PCMA @{int 1700 1990} 0.@{int 2 9} 1.@{int 1 9}
198.51.100.@{int 4 90} @{pbx} PCMA @{int 1700 1990} @{red 3@{int 1 9}.@{int 1 9}} @{red 6@{int 1 9}.@{int 1 9}}
@{pbx} 198.51.100.@{int 4 90} PCMA @{int 1700 1990} 0.@{int 2 9} 1.@{int 1 9}
%thought inside is fine. what comes from the internet stumbles. so our line, downstream
$ ssh fw01.@{dom} 'show interface wan graph --field in --last 24h --step 1h'
%wait .8 1.8
%pace .06
08  @{green ████}                      @{int 90 120} Mbit
09  @{green ██████}                    @{int 140 170} Mbit
10  @{green ███████}                   @{int 170 200} Mbit
11  @{green ██████}                    @{int 140 170} Mbit
12  @{green ████}                      @{int 80 110} Mbit
13  @{green ██████}                    @{int 140 170} Mbit
@{t}  @{red █████████████████████████}  @{red 498 Mbit}   (line: 500)
15  @{green ███████}                   @{int 170 200} Mbit
%thought full, right up to the edge. who takes it all at @{t}:00
$ ssh fw01.@{dom} 'top-talkers --dir in --from yesterday/@{t}:00 --to yesterday/@{t}:30 --limit 4'
%wait 1 3
@{s40|<15} @{int 60 88} GB   https   storage.backup-cloud.example
@{ip|<15}  @{int 1 3} GB   https   video.example
@{ip|<15}  1 GB   https   updates.example
%thought .40 is the database server. downloading from the backup cloud? during the day?
$ ssh db01.@{dom} 'systemctl list-timers --all --no-pager | grep -iE "restore|backup|verify"; systemctl cat verify-backup.timer | grep OnCal'
%wait .7 1.6
@{at @{epoch 0s} 86400 %a %Y-%m-%d} @{t}:00:00 verify-backup.timer verify-backup.service
OnCalendar=*-*-* @{t}:00:00
%thought the test of the backup, that i asked for myself. downloads everything, every day, in the middle of the day. sorry everybody
$ ssh db01.@{dom} "sudo git -C /etc log --format='%as %an %s' -1 -- systemd/system/verify-backup.timer"
%wait .7 1.5
@{ago 15d %Y-%m-%d} @{me} verify backup daily
%thought yes. that was me. move it to the night
$ ssh db01.@{dom} "sudo sed -i 's/^OnCalendar=.*/OnCalendar=*-*-* 03:40:00/; /^OnCalendar/a RandomizedDelaySec=20min' /etc/systemd/system/verify-backup.timer && sudo systemctl daemon-reload && systemctl list-timers verify-backup --no-pager | sed -n 2p | cut -c1-40"
%wait .8 1.8
@{at @{epoch 0s} 86400 %a %Y-%m-%d} 03:51:@{int 10 59} @{now %Z}
%thought but a full line should never be able to spoil a phone call. voice has to go first
$ ssh fw01.@{dom}
%wait .7 1.6
%prompt fw01>
$ show qos wan
%wait .3 .8
no policy, queue: @{yellow fifo}, 1000 packets
%thought one long queue for everybody, a phone call behind eighty gigabytes
$ configure
%prompt fw01#
$ set qos wan in shaper cake bandwidth 480mbit diffserv4 nat
%wait .3 .8
$ set qos wan out shaper cake bandwidth 480mbit diffserv4 nat
%wait .3 .8
$ set qos class voice match udp src-or-dst @{pbx} dscp ef priority strict limit 20mbit
%wait .3 .8
$ commit confirmed 5
%wait 2 4
commit complete, rolls back in 5 minutes unless confirmed
%thought four percent less than the line can do. then the queue is here with me and not at the provider, and i decide who goes first
$ exit
%prompt fw01>
%wait .1 .3
$ exit
%prompt
%wait .1 .3
$ ssh db01.@{dom} 'sudo timeout 60 systemctl start verify-backup' & sleep 15; ssh pbx.@{dom} "asterisk -rx 'pjsip show channelstats'" | awk 'NR>5{print $2, $4, $6, $8}' | head -3
%wait 17 20
@{int 100 200} 0.000 0.00@{int 1 4} 0.0@{int 11 30}
@{int 100 200} 0.000 0.00@{int 1 4} 0.0@{int 11 30}
trunk 0.000 @{green 0.00@{int 2 5}} 0.0@{int 11 30}
%thought line is full on purpose, and not one packet of voice lost. confirm
$ ssh fw01.@{dom} 'commit; show qos wan stats' | tail -4
%wait 1 2
commit complete
class    packets      drops   delay avg
voice    @{int 9000 20000}        0       0.@{int 1 4} ms
bulk     @{int 900000 2000000}   @{int 2000 9000}      @{int 8 19}.@{int 1 9} ms
%notes
the daily test of the backup filled the whole line at @{t}:00. my own timer, moved to 03:40
voice goes first from now on, tested with a full line: no loss
tell the others it was me. bring cake
%end
%shownotes
