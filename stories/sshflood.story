%title Knocking on SSH
%about thousands of guesses a day, and one that was right
%group defense
%let u = @{pick test;backup;print}
%let ip = 203.0.113.@{int 10 240}
%let t = epoch 1d3h
%log ssh on @{server}, the login log is 2 GB
$ ssh @{server}
%wait .5 1.3
Last failed login: @{now %a %b %e %H:%M:%S %Z %Y} from @{ext} on ssh:notty
There were @{red @{int 21000 88000}} failed login attempts since the last successful login.
%prompt [root@@{server} ~]#
$ lastb | awk '{print $3}' | sort | uniq -c | sort -rn | head -6
%wait 2 5
  @{int 9000 19000} @{ip}
   @{int 4000 8900} @{ext}
   @{int 2000 3900} @{ext}
   @{int 1000 1900} @{ext}
    @{int 500 990} @{ext}
    @{int 100 490} @{ext}
$ lastb | awk '{print $1}' | sort | uniq -c | sort -rn | head -12 | paste - - - -
%wait 2 5
  @{int 9000 14000} root	   @{int 4000 6000} admin	   @{int 2000 3900} ubuntu	   @{int 1000 1900} user
    @{int 800 990} oracle	    @{int 600 790} postgres	    @{int 500 590} test	    @{int 400 490} pi
    @{int 300 390} git	    @{int 200 290} deploy	    @{int 150 190} minecraft	    @{int 100 140} backup
%thought the usual noise. the question is never how many failed, it is whether one succeeded
$ journalctl -u sshd --since -14d -o cat | grep 'Accepted' | awk '{print $2, $4, $6}' | sort | uniq -c | sort -rn
%wait 3 7
    @{int 90 300} publickey @{me} @{vpnip}
     @{int 40 80} publickey @{u2} @{ip|.0}@{net}.@{int 20 90}
      @{int 4 9} publickey deploy @{net}.@{int 20 90}
      1 @{red password @{u} @{ip}}
%thought there. account @{u}, with a password, from the address that knocked the most
$ journalctl -u sshd -o short-iso | grep -A3 'Accepted password for @{u}'; last @{u} | head -2
%wait 2 4
@{at t 0 %Y-%m-%dT%H:%M:%S%z} sshd-session[@{int 10000 90000}]: Accepted password for @{u} from @{ip} port @{int 30000 60000} ssh2
@{at t 0 %Y-%m-%dT%H:%M:%S%z} sshd-session[@{int 10000 90000}]: pam_unix(sshd:session): session opened for user @{u}(uid=1007)
@{at t 41 %Y-%m-%dT%H:%M:%S%z} sshd-session[@{int 10000 90000}]: pam_unix(sshd:session): session closed for user @{u}
@{u}     pts/2        @{ip}    @{at t 0 %a %b %e %H:%M} - @{at t 41 %H:%M}  (00:00)
%thought in for forty-one seconds. a robot. what did it do in that time
$ ausearch -ua 1007 -ts @{at t 0 %m/%d/%Y} -i 2>/dev/null | grep -oE 'proctitle=.*' | uniq
%wait 1 3
proctitle=-bash
proctitle=uname -a
proctitle=nproc
proctitle=cat /proc/cpuinfo
proctitle=ls -la /home/@{u}
proctitle=crontab -l
%thought looking at how many processors we have, and gone. it writes that on a list and somebody comes back later to mine coins
$ find / -xdev -user @{u} -newermt '@{at t 0 %Y-%m-%d %H:%M}' 2>/dev/null; cat /home/@{u}/.ssh/authorized_keys 2>&1; crontab -u @{u} -l; grep @{u} /etc/passwd
%wait 4 9
cat: /home/@{u}/.ssh/authorized_keys: No such file or directory
no crontab for @{u}
@{u}:x:1007:1007:temporary account for @{first6}:/home/@{u}:/bin/bash
%thought nothing left behind. "temporary account". with the name as password, i bet
$ usermod -L -s /sbin/nologin -e 1 @{u} && pkill -u @{u}; passwd -S @{u} | cut -c1-20
@{u} L @{ago 300d %Y-%m-%d}
$ sshd -T | grep -E '^(passwordauthentication|permitrootlogin|maxauthtries|allowgroups)'
passwordauthentication @{red yes}
permitrootlogin @{red yes}
maxauthtries 6
%thought still the settings of the first day. who really needs a password here
$ journalctl -u sshd --since -90d -o cat | grep -c 'Accepted password'
%wait 5 9
1
%thought only the robot. nobody will miss it
%vim /etc/ssh/sshd_config.d/10-keys-only.conf
# keys only. passwords were used once in ninety days, by an attacker
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitRootLogin prohibit-password
AllowGroups ssh-users wheel
MaxAuthTries 3
LoginGraceTime 20
PerSourcePenalties yes
%end
$ groupadd -f ssh-users && gpasswd -M @{me},@{u2},deploy ssh-users && sshd -t && systemctl reload sshd && echo ok
ok
%thought do not close this window before a second one works
$ ssh -o ControlPath=none @{server} true && echo 'still welcome'; ssh -o ControlPath=none -o PubkeyAuthentication=no @{u}@@{server} true
%wait 1 2.4
still welcome
@{u}@@{server}: Permission denied (publickey).
$ exit
%prompt
%wait .1 .3
logout
Connection to @{server} closed.
$ ansible all -i ~/ansible/inventory/production -m shell -a 'sshd -T | grep ^passwordauth; journalctl -u sshd --since -90d -o cat | grep -c "Accepted password"' -o 2>/dev/null | awk '{print $1, $(NF-1), $NF}' | sort -k2 | head -8
%wait 12 22
db01.@{dom|<20} no 0
db02.@{dom|<20} no 0
mail01.@{dom|<18} no 0
web01.@{dom|<19} no 0
web02.@{dom|<19} no 0
queue01.@{dom|<17} @{yellow yes} 0
%notes
account @{u} on @{server} was guessed on @{at t 0 %A}, in for 41 seconds, only looked around
account locked, passwords off, only two groups may log in
other servers: no such login. queue01 also still allows passwords, same setting tomorrow
old temporary accounts: find them all, @{first6} thinks there were "a few"
%end
%shownotes
