%title Clock
%about nobody can log in, because of seven minutes
%group systems
%let off = 4@{int 12 58}
%let ip = @{net}.10
%log nobody can log in on @{server}, passwords are right
$ ssh @{server}
%wait .8 1.8
@{me}@@{server}: Permission denied (gssapi-with-mic,password).
$ kinit && ssh -v @{server} 2>&1 | grep -iE 'gss|clock|denied'
%secret Password for @{me}@@{up @{dom}}:
%wait .8 1.8
debug1: Next authentication method: gssapi-with-mic
debug1: Unspecified GSS failure.  Minor code may provide more information
@{red Clock skew too great}
@{me}@@{server}: Permission denied (gssapi-with-mic,password).
%thought clock skew. kerberos accepts five minutes of difference, no more. who is wrong, that server or the rest of us
$ curl -sI http://@{server}/ | grep -i ^date; date -u '+date: %a, %d %b %Y %T GMT'
%wait .1 .3
Date: @{at @{epoch 0s} -@{off} %a, %d %b %Y %H:%M:%S} GMT
date: @{now %a, %d %b %Y %H:%M:%S} GMT
%thought seven minutes behind. or are we ahead
$ chronyc -h pool.ntp.org tracking 2>&1 | head -1; for h in time.cloudflare.com ptbtime1.ptb.de dc01.@{dom} dc02.@{dom}; do printf '%-24s' $h; sudo sntp $h 2>/dev/null | tail -1 | awk '{print $4}'; done
506 Cannot talk to daemon
%secret [sudo] password for @{me}:
%pace .6
time.cloudflare.com     +0.00@{int 1000 4000}
ptbtime1.ptb.de         +0.00@{int 1000 4000}
dc01.@{dom|<20}@{red -@{off}.@{int 100000 900000}}
dc02.@{dom|<20}+0.00@{int 1000 9000}
%thought dc01 is the one that is behind. and everybody who follows dc01, goes along
$ ansible all -i ~/ansible/inventory/production -m shell -a 'chronyc -n tracking | grep -E "^(Reference|System)"' -o | sed 's/| CHANGED.*(stdout)//' | awk '{print $1, $5, $11}' | head -9
%wait 5 9
%pace .05
web01.@{dom|<22} (@{ip}) 0.0000@{int 10 90}
web02.@{dom|<22} (@{net}.11) 0.0000@{int 10 90}
web03.@{dom|<22} (@{ip}) 0.0000@{int 10 90}
db01.@{dom|<23} (@{net}.11) 0.0000@{int 10 90}
db02.@{dom|<23} (@{net}.11) 0.0000@{int 10 90}
cache01.@{dom|<20} (@{ip}) 0.0000@{int 10 90}
queue01.@{dom|<20} (@{net}.11) 0.0000@{int 10 90}
mail01.@{dom|<21} (@{net}.11) 0.0000@{int 10 90}
%thought they all say "perfectly in sync". with the wrong clock. half with dc01, half with dc02
$ grep -v '^#' ~/ansible/roles/chrony/templates/chrony.conf.j2
server dc01.@{dom} iburst
server dc02.@{dom} iburst
driftfile /var/lib/chrony/drift
makestep 1.0 3
rtcsync
%thought two sources. with one clock you know the time, with two you never do. three is the minimum
$ ssh dc01.@{dom}
%wait .8 1.8
%prompt PS C:\Users\@{da}>
$ w32tm /query /source
%wait .4 1
VM IC Time Synchronization Provider
%thought it takes its time from the virtual machine host. and that one?
$ w32tm /query /configuration | Select-String 'NtpServer|Type'
%wait .4 1

NtpServer: ptbtime1.ptb.de,0x8 (Local)
Type: NTP (Local)

$ exit
%prompt
$ ssh kvm02.@{dom} 'date; timedatectl | grep -E "synchronized|NTP"; systemctl is-active chronyd; journalctl -u chronyd -n 3 --no-pager -o cat'
%wait .8 1.8
@{at @{epoch 0s} -@{off} %a %b %e %H:%M:%S %Z %Y}
System clock synchronized: @{red no}
              NTP service: active
@{red active}
Can't synchronise: no selectable sources
Source 203.0.113.@{int 10 200} offline
Source 198.51.100.@{int 10 200} offline
%thought chronyd runs, but has no one to ask. since when
$ ssh kvm02.@{dom} 'journalctl -u chronyd --no-pager | grep -m1 -i "no selectable"; ip route | grep default; sudo nft list ruleset | grep -c 123'
%wait .8 1.8
@{ago 31d %b %d %H:%M:%S} kvm02 chronyd[@{int 700 2000}]: Can't synchronise: no selectable sources
default via @{net}.1 dev br0 proto static metric 425
0
$ ssh fw01.@{dom} 'show log --dst-port 123 --action drop --since 1h | tail -2; show rule --name ntp-out'
%wait .8 1.8
@{now %H:%M}:0@{int 1 9} drop udp @{net}.7:123 > 203.0.113.@{int 10 200}:123 rule default
@{now %H:%M}:1@{int 1 9} drop udp @{net}.7:123 > 198.51.100.@{int 10 200}:123 rule default
ntp-out: allow udp @{net}.6, @{net}.10, @{net}.11 -> any port 123
%thought kvm02 is not in the list. replaced a month ago, new address, rule forgotten. 14 seconds a day times 31 is... yes
$ echo $(( @{off} / 31 ))
@{calc off // 31}
$ ssh fw01.@{dom} 'edit rule ntp-out --add-source @{net}.7 && commit' && ssh kvm02.@{dom} 'sudo chronyc -a online; sleep 8; chronyc -n sources | tail -3'
%wait 10 14
commit complete
200 OK
MS Name/IP address         Stratum Poll Reach LastRx Last sample
===============================================================================
^* 203.0.113.@{int 10 200}               2   6    17     3    +@{off}s[+@{off}s] +/-   14ms
%thought now careful. seven minutes forward in one jump on a machine with databases is not nice. but forward is better than back
$ ssh kvm02.@{dom} 'virsh list --name | grep .'
%wait .8 1.6
dc01
web01
web03
cache01
%thought no database there. jump
$ ssh kvm02.@{dom} 'sudo chronyc makestep && date'
%wait 1 2
200 OK
@{now %a %b %e %H:%M:%S %Z %Y}
$ ssh dc01.@{dom} 'reg add HKLM\SYSTEM\CurrentControlSet\Services\W32Time\TimeProviders\VMICTimeProvider /v Enabled /t REG_DWORD /d 0 /f; net stop w32time; net start w32time; w32tm /resync /rediscover; w32tm /query /source'
%wait 5 9
The operation completed successfully.
The Windows Time service was stopped successfully.
The Windows Time service was started successfully.
Sending resync command to local computer
The command completed successfully.
ptbtime1.ptb.de,0x8
%cd ~/ansible
$ cd ansible
%vim roles/chrony/templates/chrony.conf.j2
# four sources: one can be wrong and the other three outvote it
server dc01.@{dom} iburst
server dc02.@{dom} iburst
server ptbtime1.ptb.de iburst
server time.cloudflare.com iburst nts
minsources 2

driftfile /var/lib/chrony/drift
makestep 1.0 3
rtcsync

# says so in the log when a clock is off by more than half a second
logchange 0.5
%end
$ ansible-playbook -i inventory/production site.yml --tags chrony | tail -4
%wait 16 28
cache01.@{dom|<24} : ok=4    @{yellow changed=2}    unreachable=0    failed=0
db01.@{dom|<27} : ok=4    @{yellow changed=2}    unreachable=0    failed=0
web01.@{dom|<26} : ok=4    @{yellow changed=2}    unreachable=0    failed=0
web03.@{dom|<26} : ok=4    @{yellow changed=2}    unreachable=0    failed=0
$ ansible all -i inventory/production -m shell -a 'date +%s' -o | awk '{print $NF - systime()}' | sort -n | uniq -c
%wait 4 8
     @{int 30 60} 0
      @{int 1 3} 1
$ ssh @{server} 'echo in'
%wait .6 1.4
in
%notes
logins failed because half of the servers were @{off} seconds behind (limit is 300)
kvm02 got a new address a month ago and could not reach a time server. dc01 believed kvm02, the rest believed dc01
fixed: firewall, dc01 no longer listens to its host, four sources everywhere
log times of web01, web03 and cache01 of the last month are wrong! remember that when you compare logs
%end
%shownotes
