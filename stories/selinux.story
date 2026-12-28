%title SELinux
%about fixing a service that SELinux blocks, without turning it off
%group systems
%let port = int 8900 8999
%let pid = int 20000 90000
%let t0 = epoch 11m
%log @{project} does not start on @{server}
%think 3 7
$ ssh @{server}
%wait .5 1.2
Last login: @{ago 2d %a %b %e %H:%M:%S %Y} from @{vpnip}
%prompt [@{me}@@{server} ~]$
$ systemctl status @{project} --no-pager
@{red ×} @{project}.service - @{project}
     Loaded: loaded (/etc/systemd/system/@{project}.service; @{green enabled}; preset: @{yellow disabled})
     Active: @{bred failed} (Result: exit-code) since @{at t0 0 %a %Y-%m-%d %H:%M:%S %Z}; 11min ago
    Process: @{pid} ExecStart=/opt/@{project}/bin/@{project} --config /etc/@{project}.toml @{bred (code=exited, status=1/FAILURE)}
   Main PID: @{pid} (code=exited, status=1/FAILURE)
        CPU: 41ms

@{at t0 0 %b %d %H:%M:%S} @{server} @{project}[@{pid}]: listening on 0.0.0.0:@{port}
@{at t0 0 %b %d %H:%M:%S} @{server} @{project}[@{pid}]: @{bold fatal: bind: permission denied}
@{at t0 0 %b %d %H:%M:%S} @{server} systemd[1]: @{byellow @{project}.service: Failed with result 'exit-code'.}
$ sudo ss -tlnp | grep @{port}
%thought nothing on that port, and it is above 1024. so not a normal permission
$ sudo ausearch -m avc -ts recent | tail -4
----
time->@{at t0 0 %a %b %e %H:%M:%S %Y}
type=PROCTITLE msg=audit(@{t0}.@{int 100 999}:@{int 1000 9999}): proctitle=@{HEX 40}
type=AVC msg=audit(@{t0}.@{int 100 999}:@{int 1000 9999}): avc:  denied  { name_bind } for  pid=@{pid} comm="@{project}" src=@{port} scontext=system_u:system_r:httpd_t:s0 tcontext=system_u:object_r:unreserved_port_t:s0 tclass=tcp_socket permissive=0
%thought there. and please nobody say setenforce 0
$ getenforce; ls -Z /opt/@{project}/bin/
Enforcing
system_u:object_r:httpd_exec_t:s0 @{project}
$ sudo semanage port -l | grep -E '^http_port_t'
http_port_t                    tcp      80, 81, 443, 488, 8008, 8009, 8443, 9000
$ sudo semanage port -a -t http_port_t -p tcp @{port}
%wait 4 8
$ sudo systemctl start @{project} && sleep 2 && systemctl is-active @{project}
%wait 2 2.5
active
$ curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:@{port}/upload -F file=@/etc/hostname
500
$ journalctl -u @{project} -n 3 --no-pager -o cat
listening on 0.0.0.0:@{port}
POST /upload 500 3ms
error: open /srv/@{project}/incoming/@{hex 8}: permission denied
%thought next one
$ ls -ldZ /srv/@{project}/incoming
drwxrwx---. 2 apache apache system_u:object_r:var_t:s0 4096 @{ago 1d %b %e %H:%M} /srv/@{project}/incoming
$ matchpathcon /srv/@{project}/incoming
/srv/@{project}/incoming	system_u:object_r:var_t:s0
$ sudo semanage fcontext -a -t httpd_sys_rw_content_t '/srv/@{project}/incoming(/.*)?'
%wait 4 8
$ sudo restorecon -Rv /srv/@{project}/incoming
Relabeled /srv/@{project}/incoming from system_u:object_r:var_t:s0 to system_u:object_r:httpd_sys_rw_content_t:s0
$ «curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:@{port}/upload -F file=@/etc/hostname»
201
%thought does it talk to the database
$ curl -s http://127.0.0.1:@{port}/health | jq -c
{"http":"ok","storage":"ok","database":"dial tcp @{net}.40:5432: permission denied"}
$ sudo ausearch -m avc -ts recent | audit2why | tail -9
type=AVC msg=audit(@{now %s}.@{int 100 999}:@{int 1000 9999}): avc:  denied  { name_connect } for  pid=@{calc pid + 212} comm="@{project}" dest=5432 scontext=system_u:system_r:httpd_t:s0 tcontext=system_u:object_r:postgresql_port_t:s0 tclass=tcp_socket permissive=0

	Was caused by:
	The boolean httpd_can_network_connect_db was set incorrectly.
	Description:
	Allow httpd to can network connect db

	Allow access by executing:
	# setsebool -P httpd_can_network_connect_db 1
%thought a boolean exists for exactly this. do not use the broad httpd_can_network_connect
$ sudo setsebool -P httpd_can_network_connect_db 1
%wait 5 10
$ «curl -s http://127.0.0.1:@{port}/health | jq -c»
{"http":"ok","storage":"ok","database":"ok"}
$ sudo ausearch -m avc -ts recent | audit2allow
#============= httpd_t ==============

#!!!! This avc is allowed in the current policy
allow httpd_t postgresql_port_t:tcp_socket name_connect;

#!!!! This avc is allowed in the current policy
allow httpd_t unreserved_port_t:tcp_socket name_bind;

#!!!! This avc is allowed in the current policy
allow httpd_t var_t:dir write;
$ sudo semanage export | grep -E '@{port}|@{project}|connect_db'
boolean -m -1 httpd_can_network_connect_db
port -a -t http_port_t -r 's0' -p tcp @{port}
fcontext -a -f a -t httpd_sys_rw_content_t -r 's0' '/srv/@{project}/incoming(/.*)?'
%thought three lines. put them in ansible or the next server has the same problem
$ exit
logout
Connection to @{server} closed.
%prompt
%cd ~/ansible
$ cd ansible
%vim roles/@{project}/tasks/selinux.yml
- name: Allow the service port
  community.general.seport:
    ports: @{port}
    proto: tcp
    setype: http_port_t
    state: present

- name: Label the upload directory
  community.general.sefcontext:
    target: "/srv/@{project}/incoming(/.*)?"
    setype: httpd_sys_rw_content_t
    state: present
  notify: restorecon incoming

- name: Allow database connections only
  ansible.posix.seboolean:
    name: httpd_can_network_connect_db
    state: true
    persistent: true
%end
$ ansible-lint roles/@{project} && ansible-playbook site.yml --limit @{server} --tags selinux --check | tail -3
%wait 6 12

@{green Passed}: 0 failure(s), 0 warning(s) in 4 files processed of 4 encountered.
PLAY RECAP *********************************************************************
@{green @{server}}  : @{green ok=4}    changed=0    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0
%notes
@{project} on @{server}: three selinux settings missing, service runs again
port @{port}, upload directory label, database boolean. all in ansible now
selinux stayed on the whole time
%end
$ git add roles/@{project} && git commit -qm '@{project}: selinux port, label and boolean' && git push -q
%wait 1 3
