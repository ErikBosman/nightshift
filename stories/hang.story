%title It just hangs
%about a program that does nothing, and says nothing
%group systems
%let pid = int 3000 90000
%let srv = @{net}.@{int 30 60}
%log nightly report hangs since yesterday, no errors
$ ssh rep01.@{dom}
%wait .5 1.3
Last login: @{ago 6d %a %b %e %H:%M:%S %Y} from @{vpnip}
%prompt [@{me}@rep01 ~]$
$ systemctl status report --no-pager | sed -n '3,9p'
     Active: @{bgreen activating (start)} since @{ago 5h %a %Y-%m-%d %H:%M:%S %Z}; 5h @{int 2 40}min ago
   Main PID: @{pid} (report)
      Tasks: 3 (limit: 9280)
     Memory: @{int 60 99}.4M (peak: @{int 100 130}.1M)
        CPU: 1.@{int 100 900}s
     CGroup: /system.slice/report.service
             └─@{pid} /usr/bin/python3 /opt/report/run.py --all
%thought five hours running, one second of cpu. it waits for something
$ sudo cat /proc/@{pid}/wchan; echo; sudo ls -l /proc/@{pid}/fd | awk '{print $9, $10, $11}' | tail -n +2
%secret [sudo] password for @{me}:
wait_woken
0 -> /dev/null
1 -> socket:[@{int 100000 900000}]
2 -> socket:[@{int 100000 900000}]
3 -> /var/lib/report/state.json
4 -> socket:[@{int 100000 900000}]
$ sudo strace -f -p @{pid}
strace: Process @{pid} attached with 3 threads
[pid @{calc pid + 2}] futex(0x7f@{hex 10}, FUTEX_WAIT_BITSET_PRIVATE|FUTEX_CLOCK_REALTIME, 0, NULL, FUTEX_BITSET_MATCH_ANY <unfinished ...>
[pid @{calc pid + 1}] futex(0x7f@{hex 10}, FUTEX_WAIT_BITSET_PRIVATE|FUTEX_CLOCK_REALTIME, 0, NULL, FUTEX_BITSET_MATCH_ANY <unfinished ...>
[pid @{pid}] recvfrom(4, 
%wait 14 24
^Cstrace: Process @{pid} detached
%thought recvfrom, and nobody answers. who is on the other side of 4
$ sudo ss -tnpo | grep 'pid=@{pid}'
ESTAB 0      0      @{net}.31:@{int 35000 60000}  @{srv}:8443  users:(("report",pid=@{pid},fd=4))
%thought no timer shown at the end. so no keepalive, it can wait until the end of time
$ curl -sm 5 -o /dev/null -w '%{http_code} %{time_total}\n' https://@{srv}:8443/health -k
%wait .1 .3
200 0.0@{int 11 80}
%thought the other side is alive. does it know about our connection
$ dig +short -x @{srv}; ssh $(dig +short -x @{srv}) 'sudo ss -tn state established "( sport = :8443 )" | grep -c @{net}.31'
%wait .7 1.7
api01.@{dom}.
0
%thought it does not. they hung up five hours ago, and the goodbye never arrived. who sits in between
$ tracepath -n @{srv} | head -4
%wait .3 .9
 1?: [LOCALHOST]                      pmtu 1500
 1:  @{net}.1                                            0.@{int 200 900}ms
 2:  @{srv}                                           0.@{int 300 990}ms reached
     Resume: pmtu 1500 hops 2 back 2
$ ssh fw01.@{dom} 'show conntrack timeouts | grep established; show log config | tail -3'
%wait .7 1.7
tcp established                 @{red 300}   (default 432000)
@{ago 1d %b %e %H:%M}  @{u3}  set conntrack timeout tcp established 300
@{ago 1d %b %e %H:%M}  @{u3}  comment "table was full"
%thought since yesterday the firewall forgets quiet connections after five minutes. silently
%thought and this report waits longer than that for its first answer
$ sudo py-spy dump --pid @{pid}
%wait .6 1.5
Process @{pid}: /usr/bin/python3 /opt/report/run.py --all
Python v3.14.@{int 0 3} (/usr/bin/python3.14)

Thread @{pid} (idle): "MainThread"
    recv_into (socket.py:719)
    readinto (http/client.py:480)
    send (requests/adapters.py:667)
    get (requests/api.py:73)
    @{bold fetch_year (report/fetch.py:58)}
    main (run.py:31)
$ sed -n '50,66p' /opt/report/report/fetch.py
def fetch_year(year):
    """The server needs a few minutes for a whole year."""
    url = f"{API}/orders?from={year}-01-01&to={year}-12-31"
    #
    # no timeout: takes long sometimes
    #
    r = requests.get(url, verify=CA)
    r.raise_for_status()
    return r.json()
%thought no timeout, on purpose. one request that takes minutes, without a sign of life
$ sudo -u report vim /opt/report/report/fetch.py
$ sudo git -C /opt/report diff
@{bold --- a/report/fetch.py}
@{bold +++ b/report/fetch.py}
@{cyan @@ -50,12 +50,19 @@}
@{red -def fetch_year(year):}
@{red -    """The server needs a few minutes for a whole year."""}
@{red}-    url = f"{API}/orders?from={year}-01-01&to={year}-12-31"@{off}
@{green +def fetch_year(year):}
@{green +    """Month by month, so that no request takes more than a few seconds."""}
@{green +    rows = []}
@{green +    for month in range(1, 13):}
@{green +        last = calendar.monthrange(year, month)[1]}
@{green}+        span = {"from": f"{year}-{month:02}-01", "to": f"{year}-{month:02}-{last}"}@{off}
@{green}+        r = session.get(f"{API}/orders", params=span, verify=CA, timeout=(5, 60))@{off}
@{green +        r.raise_for_status()}
@{green +        rows += r.json()}
@{green +    return rows}
$ sudo systemctl stop report && sudo systemctl start --no-block report && journalctl -fu report -o cat
%wait 2 3
Starting report.service - Nightly report...
%pace 2.2
@{ago 700d %Y}: @{int 30000 90000} orders
@{ago 350d %Y}: @{int 30000 90000} orders
@{now %Y}: @{int 30000 90000} orders
written /var/lib/report/@{now %Y-%m-%d}.pdf
Finished report.service - Nightly report.
^C
$ sudo mkdir -p /etc/systemd/system/report.service.d && printf '[Service]\nTimeoutStartSec=30min\n' | sudo tee /etc/systemd/system/report.service.d/timeout.conf && sudo systemctl daemon-reload
[Service]
TimeoutStartSec=30min
%thought if it hangs again, it at least complains
$ exit
logout
Connection to rep01.@{dom} closed.
%prompt
$ ssh fw01.@{dom} 'show conntrack summary | head -4'
%wait .7 1.7
entries       @{int 30000 60000}
maximum       65536
top source    @{net}.@{int 90 180}  @{int 20000 29000} entries
%thought table is still half full from one address. that is the real problem behind the setting
%notes
report waited five hours for an answer that the firewall had dropped
firewall forgets idle connections after 300 s since yesterday (@{u3}, "table was full")
report: asks per month now, with a timeout. unit stops after 30 minutes
ask @{first3}: one machine makes 20000+ connections, find that one and put the 300 back
%end
%shownotes
