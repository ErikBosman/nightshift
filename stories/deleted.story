%title Who deleted it
%about a folder that disappeared, and the question who did it
%group forensics
%let dir = @{pick Planning;Contracts;Projects} @{now %Y}
%let t = epoch 1d6h
%let n = int 1200 6000
%log folder "@{dir}" is gone from the file server. five people say it was not them
$ ssh files.@{dom}
%wait .5 1.3
Last login: @{ago 4d %a %b %e %H:%M:%S %Y} from @{vpnip}
%prompt [@{me}@files ~]$
$ sudo ls -la /srv/share/team | head -8
%secret [sudo] password for @{me}:
total 28
drwxrws---. 7 root team  4096 @{at t 0 %b %e %H:%M} .
drwxr-xr-x. 9 root root  4096 @{ago 300d %b %e %Y} ..
drwxrws---. 4 root team  4096 @{ago 20d %b %e %H:%M} Archive
drwxrws---. 3 root team  4096 @{ago 3d %b %e %H:%M} Meetings
drwxrws---. 9 root team  4096 @{ago 1d %b %e %H:%M} Templates
%thought first get it back, then ask questions. there are snapshots
$ sudo lvs --noheadings -o lv_name,lv_time,data_percent vg0 | grep snap; ls /srv/.snapshots | tail -3
%wait .4 1
hourly-@{at t -9000 %Y%m%d-%H}00
hourly-@{at t -5400 %Y%m%d-%H}00
hourly-@{at t 1800 %Y%m%d-%H}00
$ for s in $(ls /srv/.snapshots | tail -3); do printf '%s ' $s; sudo find "/srv/.snapshots/$s/team/@{dir}" -type f 2>/dev/null | wc -l; done
%wait 2 5
hourly-@{at t -9000 %Y%m%d-%H}00 @{n}
hourly-@{at t -5400 %Y%m%d-%H}00 @{n}
hourly-@{at t 1800 %Y%m%d-%H}00 @{red 0}
%thought it is in the second one and not in the third. so i lose at most an hour of work
$ sudo cp -a --reflink=auto "/srv/.snapshots/hourly-@{at t -5400 %Y%m%d-%H}00/team/@{dir}" /srv/share/team/ && sudo find "/srv/share/team/@{dir}" -type f | wc -l
%wait 9 18
@{n}
%thought people can work again. now, what happened between those two
$ sudo journalctl -t smbd_audit --since '@{at t -5400 %Y-%m-%d %H:%M}' --until '@{at t 1800 %Y-%m-%d %H:%M}' -o cat | grep -F '@{dir}' | grep -E 'unlink|rename|rmdir' | awk -F'|' '{print $1, $2, $3}' | sort | uniq -c | sort -rn
%wait 2 5
      1 @{u4}|@{net}.@{int 60 190}|@{yellow renameat}
%thought not deleted at all! one rename. nobody lied. where to
$ sudo journalctl -t smbd_audit --since '@{at t -5400 %Y-%m-%d %H:%M}' -o short-iso | grep renameat | grep -F '@{dir}'
%wait 2 4
@{at t 0 %Y-%m-%dT%H:%M:%S%z} files smbd_audit[@{int 2000 60000}]: @{u4}|renameat|ok|team/@{dir}|team/@{green Templates/Letters/@{dir}}
$ sudo find /srv/share/team -maxdepth 4 -type d -name '@{dir}'
%wait .4 1
/srv/share/team/@{dir}
/srv/share/team/Templates/Letters/@{dir}
%thought dragged into the folder next to it, with a mouse that let go a bit too early. in one second, without a question
%thought now i have two of them. did somebody already work in the moved one? compare before removing anything
$ sudo diff -rq "/srv/share/team/@{dir}" "/srv/share/team/Templates/Letters/@{dir}"
%wait 6 12
Files /srv/share/team/@{dir}/week.xlsx and /srv/share/team/Templates/Letters/@{dir}/week.xlsx differ
Only in /srv/share/team/Templates/Letters/@{dir}: notes @{first8}.docx
$ sudo stat -c '%y %U %n' "/srv/share/team/Templates/Letters/@{dir}/week.xlsx" "/srv/share/team/@{dir}/week.xlsx" | cut -c1-16,36-
@{at t 900 %Y-%m-%d %H:%M} @{u8} /srv/share/team/Templates/Letters/@{dir}/week.xlsx
@{at t -7000 %Y-%m-%d %H:%M} @{u8} /srv/share/team/@{dir}/week.xlsx
%thought @{first8} still had it open and just went on. so the moved one is the newest. take that one, throw mine away
$ sudo rm -r "/srv/share/team/@{dir}" && sudo mv "/srv/share/team/Templates/Letters/@{dir}" /srv/share/team/ && sudo find "/srv/share/team/@{dir}" -type f | wc -l
%wait 2 5
@{calc n + 1}
%thought and make sure the top folders cannot be dragged away again
$ sudo chmod g-w /srv/share/team && sudo setfacl -m g:team-leads:rwx /srv/share/team && getfacl -p /srv/share/team | grep -E 'group'
# group: team
group::r-x
group:team-leads:rwx
$ sudo -u @{u4} mv "/srv/share/team/@{dir}" /srv/share/team/Templates/ 2>&1 | cut -c1-110; sudo -u @{u4} touch "/srv/share/team/@{dir}/.t" && echo 'still works inside' && sudo rm "/srv/share/team/@{dir}/.t"
%wait .3 .8
mv: cannot move '/srv/share/team/@{dir}' to '/srv/share/team/Templates/@{dir}': Permission denied
still works inside
$ exit
%prompt
%wait .1 .3
logout
Connection to files.@{dom} closed.
%notes
"@{dir}" was not deleted but dragged into Templates/Letters, @{at t 0 %A} at @{at t 0 %H:%M}
back in place, with the newest version of everything
top level can only be changed by the team leads now, inside nothing changes
i will tell @{first4} in private. the others only need to know that it was a mouse
%end
%shownotes
