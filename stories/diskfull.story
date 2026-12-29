%title Full, but empty
%about a full disk on which no large file can be found
%group systems
%let pid = int 1200 40000
%let wal = int 20 99
%let sz = int 61 88
%log alarm: /var on @{server} is 100% full
$ ssh @{server}
%wait .6 1.4
Last login: @{ago 5d %a %b %e %H:%M:%S %Y} from @{vpnip}
-bash: cannot create temp file for here-document: @{red No space left on device}
%prompt [root@@{server} ~]#
$ df -h /var; df -i /var | tail -1
Filesystem           Size  Used Avail Use% Mounted on
/dev/mapper/vg0-var  120G  120G   20K @{red 100%} /var
/dev/mapper/vg0-var 7864320 @{int 90000 400000} @{int 7400000 7700000}    @{int 2 6}% /var
$ du -xsh /var 2>/dev/null; du -xh --max-depth=2 /var 2>/dev/null | sort -rh | head -6
%wait 6 14
@{calc 120 - sz}G	/var
@{calc 120 - sz}G	/var
@{int 14 18}G	/var/lib
@{int 9 12}G	/var/log
@{int 3 8}G	/var/lib/pgsql
@{int 1 3}G	/var/cache
%thought du counts @{calc 120 - sz} GB, df says 120. @{sz} GB that no file has. then it is a file without a name: deleted, but still open
$ lsof -nP +L1 2>/dev/null | awk 'NR==1 || $7>1e8 {print $1, $2, $7, $NF, $(NF-1)}'
%wait 1 3
COMMAND PID SIZE/OFF (deleted) NAME
java @{pid} @{red @{calc sz * 1073741824}} (deleted) /var/log/app/debug.log
%thought there it is. somebody saw a big log and typed rm. the name went away, the program goes on writing into it
$ ls -l /proc/@{pid}/fd | grep deleted; ps -o pid,user,lstart,args -p @{pid} | cut -c1-90
l-wx------. 1 app app 64 @{now %b %e %H:%M} 7 -> '/var/log/app/debug.log (deleted)'
    PID USER                      STARTED COMMAND
@{pid|>7} app      @{ago 48d %a %b %e %H:%M:%S %Y} java -Xmx4g -jar /srv/app/app.jar
%thought restart would free it. but that is the ordering system, in the middle of the night batch. there is another way: empty the file through /proc
%thought first save the last part, maybe somebody needs it
$ tail -c 50M /proc/@{pid}/fd/7 | gzip | ssh files.@{dom} 'cat > /srv/keep/debug-tail.gz; ls -lh /srv/keep/debug-tail.gz' | awk '{print $5, $9}'
%wait 4 8
@{int 3 7}.1M /srv/keep/debug-tail.gz
$ : > /proc/@{pid}/fd/7 && df -h /var | tail -1
%wait .3 .9
/dev/mapper/vg0-var  120G   @{calc 120 - sz}G   @{sz}G  @{green @{calc (120 - sz) * 100 // 120}%} /var
%thought and the program did not notice a thing. now, does everything that wrote to /var still live
$ systemctl --failed --no-legend; journalctl -p err --since -2h -o cat | sort | uniq -c | sort -rn | head -5
%wait 1 3
@{red ●} postgresql.service loaded failed failed PostgreSQL database server
    @{int 200 900} could not write to file "pg_wal/xlogtemp.@{int 1000 9000}": No space left on device
     @{int 20 90} Failed to write entry: No space left on device
%thought postgres went down. it stops by itself before it makes a mess, bless it
$ systemctl start postgresql && journalctl -u postgresql -n 6 -o cat --no-pager
%wait 3 7
LOG:  database system was not properly shut down; automatic recovery in progress
LOG:  redo starts at @{wal}/3@{HEX 7}
LOG:  redo done at @{wal}/7@{HEX 7}
LOG:  checkpoint complete: wrote @{int 200 4000} buffers
LOG:  database system is ready to accept connections
$ sudo -u postgres psql -Atc "select count(*), max(created) from orders" shop; curl -s localhost:8080/health
%wait .5 1.4
@{int 100000 900000}|@{ago 0h %Y-%m-%d %H:%M:%S}
{"status":"@{green UP}","db":"UP"}
%thought works. why did debug.log grow like that, and who removed it
$ grep -n 'rm .*debug.log' /home/*/.bash_history /root/.bash_history; grep -rn -i 'debug' /srv/app/config/log*.xml
%wait .2 .5
/home/@{u4}/.bash_history:@{int 200 900}:sudo rm /var/log/app/debug.log
/srv/app/config/logback.xml:12:  <root level="@{red DEBUG}">
/srv/app/config/logback.xml:4:  <!-- @{first4}: temporary, for the payment problem -->
%thought meant well, twice. debug "temporary" on, then the log too big, then rm. not a bad person, just an unlucky sequence
$ sed -i 's/level="DEBUG"/level="INFO"/' /srv/app/config/logback.xml && curl -s -X POST localhost:8080/actuator/loggers/ROOT -H 'content-type: application/json' -d '{"configuredLevel":"INFO"}' -w '%{http_code}\n'
%wait .3 .8
204
%vim /etc/logrotate.d/app
/var/log/app/*.log {
    daily
    maxsize 500M
    rotate 7
    compress
    missingok
    notifempty
    # empty the file instead of moving it: the program keeps it open
    copytruncate
}
%end
$ logrotate -f /etc/logrotate.d/app && ls -lh /var/log/app | awk 'NR>1{print $5, $9}'
%wait .5 1.5
0 debug.log
%thought and why did i only hear it at 100 percent
$ grep -n -A3 'disk' /etc/zabbix/zabbix_agent2.d/*.conf /etc/nagios/nrpe.cfg 2>/dev/null | grep check_disk
/etc/nagios/nrpe.cfg-31-command[check_disk]=/usr/lib64/nagios/plugins/check_disk -w 10% -c @{red 1%} -p @{red /}
%thought it watches / and not /var. fix that on all servers
$ exit
%prompt
%wait .1 .3
logout
Connection to @{server} closed.
$ ansible all -i ~/ansible/inventory/production -b -m lineinfile -a "path=/etc/nagios/nrpe.cfg regexp='check_disk\]' line='command[check_disk]=/usr/lib64/nagios/plugins/check_disk -w 15% -c 7% -A -X tmpfs -X overlay'" | grep -c CHANGED
%wait 9 18
@{int 14 40}
$ ansible all -i ~/ansible/inventory/production -b -m shell -a "lsof -nP +L1 2>/dev/null | awk '\$7>1e9' | wc -l" -o | awk '$NF>0{print $1, $NF}'
%wait 9 18
mail01.@{dom} 1
%thought another one on mail01, but small. that can wait until tomorrow
%notes
/var was full of a log that was already deleted: @{sz} GB, held open by the java program
emptied through /proc, no restart needed. postgres stopped itself and recovered, no data lost
debug is off, log is limited to 500 MB, monitoring now looks at every disk
note for the team: do not rm a log of a running program, use truncate -s 0
%end
%shownotes
