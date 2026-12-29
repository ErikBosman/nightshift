%title Bait
%about a fake password that somebody tried to use
%group defense
%let f = passwords-old.xlsx
%let ws = ws-@{int 100 480}
%log alarm of the bait file on the file server, @{now %H:%M}
$ curl -s https://canary.@{dom}/api/alerts?last=1 | jq
%wait .4 1
{
  "token": "files:/finance/archive/@{f}",
  "note": "nobody has any reason to open this",
  "time": "@{ago 0h %Y-%m-%dT%H:%M:%S}",
  "source": "@{net}.@{int 60 190}",
  "user": "@{org}\\@{u7}"
}
%thought we put that file there two years ago. it never rang, except when the backup opened it on day one
$ ssh files.@{dom} "sudo ausearch -k finance -ts today -i | grep -oE 'name=[^ ]+' | sort | uniq -c | sort -rn | head -8"
%wait 1 3
    @{int 900 3000} name=/srv/finance/archive
    @{int 200 800} name=/srv/finance/archive/@{ago 800d %Y}
      1 name=/srv/finance/archive/@{red @{f}}
      1 name=/srv/finance/archive/bank/access.txt
      1 name=/srv/finance/archive/scans/passport.zip
%thought thousands of directory reads, and then exactly the three files with an interesting name. a person does not read that fast
$ grep -h "@{u7}" ~/inventory/people.csv; ssh dc01-log.@{dom} "logons --user @{u7} --since 12h"
%wait 1 3
@{u7},@{p7},finance,@{ws}
@{now %H:%M}:12  @{ws|<11}interactive  ok
@{now %H:%M}:40  @{red print01}    network      ok
%thought from the workstation, and at the same time from the print server? @{first7} does not print by logging in to the printer
%think 40 80
%thought called. @{first7} is home, eating pancakes. the laptop is at the office, switched on
%thought there was a second bait: the file holds an account that does not exist
$ ssh dc01-log.@{dom} "failed --user svc_sap_admin --since 2h"
%wait 1 3
@{now %H:%M}:58  svc_sap_admin  from @{red print01}  unknown user
@{now %H:%M}:59  svc_sap_admin  from print01  unknown user
%thought there it is. somebody opened the file, copied the bait password and tried it, from the print server. now i know where they are, and they do not know that
$ ssh edr.@{dom} 'edrctl ps print01 --tree --since 6h --suspicious'
%wait 2 5
w3wp.exe (PrintPortal)
 └─ cmd.exe /c whoami                              @{ago 5h %H:%M}
 └─ powershell.exe -enc (hidden)                 @{ago 5h %H:%M}
     └─ @{red rundll32.exe (memory only)}  -> @{c2}:443   every 60s
%thought in through the web page of the print portal. five hours ago
%thought who else did they reach. first look, then close all doors at once
$ ssh edr.@{dom} 'edrctl hunt --remote-ip @{c2} --since 7d; edrctl logons --from print01 --since 6h --distinct'
%wait 3 7
print01    @{int 200 330} connections
@{ws}     network  @{u7}
files      network  @{u7}
dc01       @{yellow failed}   svc_sap_admin
%thought one computer, one stolen account, no administrator yet. in time. go
$ ssh edr.@{dom} 'edrctl isolate print01 @{ws}' & ssh dc01-log.@{dom} 'disable-user @{u7}; kill-sessions @{u7}' & ssh fw01.@{dom} 'block @{c2}; commit' & wait
%wait 3 6
print01: isolated
@{ws}: isolated
@{u7}: disabled, 3 sessions closed
@{c2}: blocked
$ ssh edr.@{dom} 'edrctl memdump print01 --pid rundll32 --to evidence; edrctl files print01 --created-since 6h'
%wait 9 18
evidence/print01-@{hex 6}.dmp  @{int 60 190} MB
C:\inetpub\PrintPortal\temp\@{hex 8}.aspx   @{int 1 9}.@{int 1 9} kB
C:\Windows\Temp\t.txt                       @{int 100 400} B
$ ssh edr.@{dom} 'edrctl cat print01 "C:\Windows\Temp\t.txt"'
%wait .8 1.8
@{org}\@{u7}  (cached, logged on to print01 @{ago 1d %d-%m %H:%M} for scan-to-mail)
files      share finance
@{ws}
%thought their to-do list. thank you
$ curl -s https://print-vendor.example/advisories.txt | grep -A2 -i portal | head -3
%wait .5 1.4
PrintPortal before 7.1.4: file upload without login
Fixed in 7.1.4 (@{ago 34d %Y-%m-%d})
$ ssh files.@{dom} "sudo ausearch -k finance -ts today -i | grep -B2 'scans/passport.zip' | grep -oE 'syscall=[a-z]+ .*exit=[0-9]+'"; ssh fw01.@{dom} 'show bytes --src print01 --dst @{c2} --today'
%wait 2 4
syscall=openat success=yes exit=9
sent @{int 200 700} kB   received @{int 1 4} MB
$ ssh files.@{dom} 'ls -l /srv/finance/archive/scans/passport.zip /srv/finance/archive/bank/access.txt'
%wait .7 1.5
-rw-r-----. 1 root finance  @{int 30 60}210311 @{ago 700d %b %e %Y} /srv/finance/archive/scans/passport.zip
-rw-r-----. 1 root finance       @{int 200 800} @{ago 700d %b %e %Y} /srv/finance/archive/bank/access.txt
%thought zip is 40 MB and only half a megabyte went out. so the passports are still ours. the text file is not
%notes
bait file rang at @{now %H:%M}. intruder on print01 since five hours, through the print portal
account of @{p7} was used. blocked, both machines isolated, address blocked
taken: bank/access.txt, so those logins change tonight. passport scans did not leave the building
print portal: update was a month old. rebuild print01
and put new bait everywhere, best two euros we ever spent
%end
%shownotes
