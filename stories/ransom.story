%title Ransom note
%about stopping an encryption attack and getting the files back
%group defense
%let t0 = epoch 47m
%let ws = ws-@{int 100 499}
%let wip = ip
%let ext1 = .@{hex 5}
%let n = int 11000 29000
%let gd = int 21000 60000
%log @{at t0 1500 %H:%M} call from @{p4}: "all my files have a strange name"
$ ssh files01.@{dom}
%wait .5 1.3
Last login: @{ago 2d %a %b %e %H:%M:%S %Y} from @{vpnip}
%prompt [@{me}@files01 ~]$
$ sudo smbstatus -L | awk '{print $2, $NF}' | sort | uniq -c | sort -rn | head -5
%secret [sudo] password for @{me}:
%wait .4 1
    @{int 310 690} @{int 10000 19999} @{ext1}
      4 @{int 10000 19999} .xlsx
      2 @{int 10000 19999} .docx
%thought it is still going on. first stop it, then think
$ sudo smbstatus -b | grep -E "PID|$(sudo smbstatus -L | awk '{print $1}' | sort | uniq -c | sort -rn | awk 'NR==1{print $2}')"
PID     Username     Group        Machine                                   Protocol Version
@{int 10000 90000}   @{u4}     staff        @{wip} (ipv4:@{wip}:@{int 49000 60000})  SMB3_11
$ sudo smbcontrol smbd close-share finance && sudo firewall-cmd -q --add-rich-rule='rule family=ipv4 source address=@{wip} drop'
$ ssh sw2.@{dom} 'interface-of @{wip} shutdown'
%wait .8 2
Gi1/0/@{int 2 47}: shutdown (@{ws})
%thought @{now %H:%M}. share closed, machine off the network but still on. leave it on, the key may be in memory
$ sudo ausearch -k samba-rename -ts @{at t0 -600 %H:%M:%S} -i 2>/dev/null | grep -c 'name=.*@{ext1}'
%wait 1 3
@{n}
$ cd /srv/share/finance && ls | head -4
%prompt [@{me}@files01 finance]$
%wait .2 .6
budget-@{now %Y}.xlsx@{ext1}
contracts
invoices
README-RESTORE.txt
$ sudo head -9 README-RESTORE.txt
Your files are encrypted.

Do not rename them. Do not call the police. Do not use other tools.
Every one of these things makes your data lost forever.

We have also downloaded @{int 20 90} GB. In 72 hours we publish it.

To talk with us, use the address below and your ID.
ID: @{HEX 24}
%thought classic text. let me see if the download part is true
$ sudo find . -name '*@{ext1}' -printf '%T@ %h\n' | sort -n | awk 'NR==1{print "first", strftime("%H:%M:%S",$1)} END{print "last ", strftime("%H:%M:%S",$1)}'
%wait 1 3
first @{at t0 0 %H:%M:%S}
last  @{now %H:%M:%S}
$ for d in finance hr projects public; do printf '%-9s %s\n' $d $(sudo find /srv/share/$d -name '*@{ext1}' | wc -l); done
%pace 1
finance   @{calc n - 1204}
hr        0
projects  1204
public    0
%thought two shares, exactly what @{u4} may write. no admin rights in play. lucky
$ sudo btrfs subvolume list -s /srv/share | tail -4
ID @{int 4000 4100} gen @{calc gd - 90} cgen @{calc gd - 90} top level 5 otime @{ago 4h %Y-%m-%d %H}:00:01 path .snapshots/@{ago 4h %H}00
ID @{int 4101 4200} gen @{calc gd - 60} cgen @{calc gd - 60} top level 5 otime @{ago 3h %Y-%m-%d %H}:00:01 path .snapshots/@{ago 3h %H}00
ID @{int 4201 4300} gen @{calc gd - 30} cgen @{calc gd - 30} top level 5 otime @{ago 2h %Y-%m-%d %H}:00:01 path .snapshots/@{ago 2h %H}00
ID @{int 4301 4400} gen @{gd} cgen @{gd} top level 5 otime @{at t0 -900 %Y-%m-%d %H:%M}:01 path .snapshots/last-good
%thought snapshots every hour, and read-only. last one from a quarter before it began. good night after all
$ sudo ls /srv/share/.snapshots/last-good/finance | head -3; sudo find /srv/share/.snapshots/last-good -name '*@{ext1}' | wc -l
%wait 1 3
budget-@{now %Y}.xlsx
contracts
invoices
0
%thought now, before i put anything back: how did it get in, and is it only this one machine
$ exit
logout
Connection to files01.@{dom} closed.
%prompt
$ ssh edr.@{dom} "edrctl timeline --host @{ws} --since @{at t0 -7200 %H:%M} --severity medium"
%wait 2 5
@{at t0 -4100 %H:%M:%S}  outlook.exe      opened  invoice_@{int 1000 9000}.iso
@{at t0 -4062 %H:%M:%S}  explorer.exe     started D:\invoice.lnk
@{at t0 -4061 %H:%M:%S}  rundll32.exe     @{yellow unsigned library from a mounted image}
@{at t0 -3990 %H:%M:%S}  rundll32.exe     connects to @{c2}:443
@{at t0 -1200 %H:%M:%S}  rundll32.exe     drops C:\Users\Public\w.exe
@{at t0 0 %H:%M:%S}  w.exe            @{red writes many files with high entropy}
$ ssh edr.@{dom} "edrctl hunt --ip @{c2} --file w.exe --since 14d" | awk '{print $1}' | sort | uniq -c
%wait 4 8
     @{int 30 90} @{ws}
%thought only this one. and one hour between the click and the damage. nobody looked at the yellow line
$ ssh fw01.@{dom} "flows --src @{wip} --dst @{c2} --since 3h --sum"
%wait 1 3
flows @{int 60 190}   out 4.@{int 1 9} MB   in 11.@{int 1 9} MB
%thought 4 megabytes out, not @{int 20 90} gigabytes. the note is bluffing
$ ssh fw01.@{dom} "blocklist add --comment 'case ransom' @{c2}" && ssh dc-jump.@{dom} 'Disable-ADAccount @{u4}; Revoke-Sessions @{u4}'
%wait 2 4
added 1 entry
$ ssh files01.@{dom} "sudo rsync -a --delete --itemize-changes --exclude .snapshots /srv/share/.snapshots/last-good/{finance,projects} /srv/share/ | awk '{print substr(\$1,1,1)}' | sort | uniq -c"
%wait 45 80
  @{n} *
  @{n} >
%thought encrypted ones deleted, good ones back. everything typed between @{at t0 -900 %H:%M} and @{at t0 0 %H:%M} is gone, a quarter of an hour
$ ssh files01.@{dom} "sudo find /srv/share -name '*@{ext1}' -o -name README-RESTORE.txt | wc -l; sudo smbcontrol smbd reload-config; sudo systemctl restart smb"
%wait 3 6
0
$ ssh edr.@{dom} "edrctl memory --host @{ws} --out /cases/@{org}/@{ws}.mem && edrctl isolate --host @{ws} --keep"
%wait 25 45
saved /cases/@{org}/@{ws}.mem (16.0 GiB)
@{ws}: isolated
%vim update-@{now %H%M}.txt
@{now %H:%M}  Status for @{p1}

An attacker encrypted @{n} files on two shares from one computer. We
stopped it after about 45 minutes and restored everything from @{at t0 -900 %H:%M}.
Work between @{at t0 -900 %H:%M} and @{at t0 0 %H:%M} on those two shares is lost.

The note says that data was stolen. Our logs show 4 MB of traffic, so
that is very unlikely. We do not answer the note.

It started with an attachment in the mailbox of @{p4}, who
called us right away. Without that call it would have been much worse.

Tomorrow: report to the police, new laptop for @{first4}, block .iso
attachments, and an alarm that rings at the yellow line, not the red one.
%end
%notes
in: iso attachment, @{at t0 -4100 %H:%M}. encryption @{at t0 0 %H:%M}, stopped after 45 min
@{n} files on finance and projects, all back from the snapshot
one machine, no admin rights, 4 MB out. kept memory image of @{ws}
block disk images in mail. hourly snapshots just paid for themselves
%end
%shownotes
