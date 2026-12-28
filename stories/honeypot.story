%title Honeypot
%about reading what visitors typed on a fake server
%group defense
%let a1 = @{ext}
%let a2 = @{ext}
%let n = int 4100 9800
%let s1 = hex 12
%let s2 = hex 12
%let t0 = epoch 14h
%log honeypot, last 24 hours
$ ssh pot01.@{dom}
%wait .6 1.4
Last login: @{ago 1d %a %b %e %H:%M:%S %Y} from @{vpnip}
%prompt pot@pot01:~$
$ cd cowrie/var/log/cowrie && ls -lh cowrie.json*
%prompt pot@pot01:~/cowrie/var/log/cowrie$
-rw-r--r-- 1 pot pot  11M @{now %b %e %H:%M} cowrie.json
-rw-r--r-- 1 pot pot  19M @{ago 1d %b %e} 23:59 cowrie.json.@{ago 1d %Y-%m-%d}
$ jq -r .eventid cowrie.json* | sort | uniq -c | sort -rn
%wait 2 4
  @{n} cowrie.session.connect
  @{calc n - 14} cowrie.session.closed
  @{calc n - 201} cowrie.login.failed
   @{int 310 690} cowrie.login.success
   @{int 700 990} cowrie.command.input
     @{int 21 70} cowrie.session.file_download
$ jq -r 'select(.eventid=="cowrie.login.failed") | .username + " / " + .password' cowrie.json* | sort | uniq -c | sort -rn | head -14
%wait 2 4
    @{int 410 480} root / 123456
    @{int 330 409} root / admin
    @{int 290 329} admin / admin
    @{int 240 289} root / password
    @{int 200 239} ubuntu / ubuntu
    @{int 170 199} root / root
    @{int 140 169} pi / raspberry
    @{int 120 139} test / test
    @{int 100 119} postgres / postgres
     @{int 80 99} git / git
     @{int 60 79} oracle / oracle
     @{int 50 59} root / P@ssw0rd
     @{int 30 49} minecraft / minecraft
     @{int 10 29} root / @{Org}@{now %Y}
%thought the last one. that is our name and this year. not a random list
$ jq -r 'select(.password=="@{Org}@{now %Y}") | .src_ip' cowrie.json* | sort | uniq -c
%wait 2 3
     @{int 10 29} @{a1}
$ jq -r 'select(.src_ip=="@{a1}" and .eventid=="cowrie.login.success") | .session' cowrie.json* | head -1
%wait 2 3
@{s1}
$ jq -r 'select(.session=="@{s1}" and .eventid=="cowrie.command.input") | .timestamp[11:19] + "  " + .input' cowrie.json*
%wait 2 3
%pace .15
@{at t0 0 %H:%M:%S}  hostname
@{at t0 3 %H:%M:%S}  w
@{at t0 9 %H:%M:%S}  cat /etc/hosts
@{at t0 21 %H:%M:%S}  ls -la /home
@{at t0 34 %H:%M:%S}  ls -la /home/deploy
@{at t0 40 %H:%M:%S}  cat /home/deploy/.bash_history
@{at t0 71 %H:%M:%S}  mount | grep nfs
@{at t0 90 %H:%M:%S}  cat /etc/resolv.conf
@{at t0 131 %H:%M:%S}  ip neigh
@{at t0 166 %H:%M:%S}  dmidecode | head
@{at t0 170 %H:%M:%S}  exit
%thought a person. reads, thinks, and then dmidecode: they smelled it
$ jq -r 'select(.eventid=="cowrie.command.input") | .session' cowrie.json* | uniq -c | sort -rn | head -4
%wait 2 3
     38 @{s2}
     22 @{hex 12}
     22 @{hex 12}
     11 @{s1}
$ jq -r 'select(.session=="@{s2}" and .eventid=="cowrie.command.input") | .timestamp[11:23] + "  " + .input' cowrie.json* | head -16 | cut -c1-130
%wait 2 3
%pace .1
@{at t0 9000 %H:%M:%S}.102  uname -a
@{at t0 9000 %H:%M:%S}.340  nproc
@{at t0 9000 %H:%M:%S}.561  cat /proc/cpuinfo | grep name | wc -l
@{at t0 9000 %H:%M:%S}.790  free -m | grep Mem
@{at t0 9001 %H:%M:%S}.011  ls -lh $(which ls)
@{at t0 9001 %H:%M:%S}.244  crontab -l
@{at t0 9001 %H:%M:%S}.470  w
@{at t0 9001 %H:%M:%S}.688  top -bn1 | head -5
@{at t0 9001 %H:%M:%S}.921  uname -m
@{at t0 9002 %H:%M:%S}.140  lscpu | grep Model
@{at t0 9002 %H:%M:%S}.377  df -h | head -n 2 | awk 'FNR == 2 {print $2;}'
%thought that is a script. every 0.2 seconds, looks for cpu power. miners, not interesting
$ jq -r 'select(.eventid=="cowrie.session.file_download") | .shasum' cowrie.json* | sort | uniq -c | sort -rn | head -4 | cut -c1-40
%wait 2 3
     @{int 14 30} @{hex 32}
      4 @{hex 32}
      2 @{hex 32}
      1 @{hex 32}
$ exit
logout
Connection to pot01.@{dom} closed.
%prompt
%thought back to the human. is @{a1} anywhere else in our logs
$ ssh log.@{dom} "zgrep -hF '@{a1}' /var/log/remote/*/*.gz /var/log/remote/*/*.log | awk '{print \$4, \$5}' | sort | uniq -c | sort -rn | head"
%wait 8 16
     @{int 40 90} vpn01 openvpn[812]:
     @{int 10 39} mail01 dovecot:
      6 portal01 nginx:
$ ssh log.@{dom} "zgrep -hF '@{a1}' /var/log/remote/{vpn01,mail01}/*.{gz,log} | grep -oE '(user=<[^>]+>|AUTH_FAILED|Auth fail[a-z]*|Login: )' | sort | uniq -c"
%wait 6 12
     @{int 40 90} AUTH_FAILED
      @{int 4 9} user=<@{u2}@@{dom}>
      @{int 4 9} user=<@{u5}@@{dom}>
      @{int 2 3} user=<@{u8}@@{dom}>
%thought knows three real addresses. all failed. those are on the website, team page
$ curl -s https://www.@{dom}/team | grep -oE '[a-z]\.[a-z]+@[a-z.-]+' | sort -u
%wait .3 .9
@{u2}@@{dom}
@{u5}@@{dom}
@{u8}@@{dom}
$ echo '@{a1}' | ssh fw01.@{dom} 'blocklist add --ttl 30d --comment "honeypot, targeted" -'
%wait .6 1.2
added 1 entry
%notes
mostly scripts, as always. one real person from @{a1}, @{at t0 0 %H:%M}
tried @{Org}@{now %Y} and three names from our team page, on honeypot, vpn and mail
all failed. blocked for 30 days, but they will come back from another address
check: does anyone really use a password like that? run the password audit
%end
%shownotes
