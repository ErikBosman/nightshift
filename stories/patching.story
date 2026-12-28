%title Urgent update
%about rolling out an urgent security update over all servers
%group systems
%let cv = CVE-@{now %Y}-@{int 10000 59999}
%let old = 3.5.@{int 1 3}-1.fc@{fc}
%let new = 3.5.@{int 5 7}-1.fc@{fc}
%let h1 = web01.@{dom}
%log @{cv} in a tls library
%cd ~/ansible
$ cd ansible && less ~/mail/advisory.txt
%less advisory.txt
Security advisory                                             severity: high

  Identifier   @{cv}
  Component    TLS library, certificate parsing
  Affected     3.5.0 up to and including 3.5.4
  Fixed in     3.5.5

Summary

  A malformed certificate can make a process read past the end of a buffer.
  The most likely effect is a crash. Leaking memory contents has not been
  shown, but cannot be ruled out.

Who is affected

  Clients that connect to servers they do not trust, and servers that ask
  clients for a certificate. A normal web server that does not ask for client
  certificates is not affected by the most serious form.

What to do

  Update the package and restart every process that has the old library
  loaded. Installing the package alone does not fix running processes.

  If you cannot update now, switch off client certificates where possible.

Timeline

  @{ago 41d %Y-%m-%d}   reported to the project
  @{ago 33d %Y-%m-%d}   fix written and reviewed
  @{ago 0d %Y-%m-%d}   fixed release and this advisory

Notes

  There are no reports of abuse at the time of writing.
%end
%thought last part of "what to do" is what everybody forgets. restart
$ ansible all -i inventory/production -m shell -a 'rpm -q openssl-libs' -o | awk '{print $NF}' | sort | uniq -c
%wait 5 10
@{int 31 58|>7} openssl-libs-@{old}.x86_64
      4 openssl-libs-3.0.@{int 7 9}-2.el9.x86_64
      1 openssl-libs-@{new}.x86_64
%thought the four old ones are a different branch, not affected. who is that one with the new version
$ grep -rnE 'ssl_verify_client +(on|optional)|verify required' roles/*/templates | cut -c1-110
roles/portal/templates/nginx.conf.j2:31:    ssl_verify_client optional;
roles/vpn/templates/haproxy.cfg.j2:12:    bind :8443 ssl crt /etc/ssl/vpn.pem ca-file /etc/ssl/ca.pem verify required
%thought portal and vpn first. then clients, then the rest
%vim security.yml
- hosts: "{{ target | default('staging') }}"
  serial: "25%"
  max_fail_percentage: 0
  become: true
  tasks:
    - name: Update the library
      ansible.builtin.dnf:
        name: openssl-libs
        state: latest
        update_cache: true

    - name: Which services still use the old one
      ansible.builtin.command: needs-restarting --services
      register: stale
      changed_when: false
      failed_when: false

    - name: Restart those
      ansible.builtin.service:
        name: "{{ item }}"
        state: restarted
      loop: "{{ stale.stdout_lines | reject('match', 'dbus') | list }}"

    - name: Is it healthy
      ansible.builtin.uri:
        url: "http://127.0.0.1:{{ health_port }}/health"
      retries: 10
      delay: 3
%end
$ ansible-playbook -i inventory/staging security.yml
%wait 2 4

PLAY [staging] *****************************************************************

%pace 2.5
TASK [Update the library] ******************************************************
@{yellow changed: [stg-web01.@{dom}]}
@{yellow changed: [stg-db01.@{dom}]}
TASK [Which services still use the old one] ************************************
@{green ok: [stg-web01.@{dom}]}
@{green ok: [stg-db01.@{dom}]}
TASK [Restart those] ***********************************************************
@{yellow changed: [stg-web01.@{dom}] => (item=nginx.service)}
@{yellow changed: [stg-web01.@{dom}] => (item=@{project}.service)}
@{yellow changed: [stg-db01.@{dom}] => (item=postgresql.service)}
TASK [Is it healthy] ***********************************************************
@{green ok: [stg-web01.@{dom}]}
@{green ok: [stg-db01.@{dom}]}

PLAY RECAP *********************************************************************
@{yellow stg-db01.@{dom|<24}} : @{green ok=4}    @{yellow changed=2}    unreachable=0    failed=0
@{yellow stg-web01.@{dom|<23}} : @{green ok=4}    @{yellow changed=2}    unreachable=0    failed=0
%thought it restarts the database. in production that needs a plan. databases by hand
$ ./smoke-test.sh staging
%wait 6 12
login            @{green ok}   0.3@{int 10 99}s
search           @{green ok}   0.1@{int 10 99}s
invoice pdf      @{green ok}   1.2@{int 10 99}s
client cert      @{green ok}   0.4@{int 10 99}s
$ ansible-playbook -i inventory/production security.yml -e target=portal,vpn | grep -E 'fatal|failed=|RECAP'
%wait 40 70
PLAY RECAP *********************************************************************
portal01.@{dom|<22} : ok=4    changed=2    unreachable=0    failed=0
portal02.@{dom|<22} : ok=4    changed=2    unreachable=0    failed=0
vpn01.@{dom|<22}    : ok=4    changed=2    unreachable=0    failed=0
$ ansible-playbook -i inventory/production security.yml -e target='all:!db' | grep -E 'fatal|failed=[1-9]|unreachable=[1-9]'
%wait 90 130
@{red fatal: [cache01.@{dom}]: FAILED!} => {"changed": false, "msg": "No space left on device"}
%thought and there it stops, as it should
$ ssh cache01.@{dom} "df -h / | tail -1; sudo journalctl --disk-usage; sudo du -xsh /var/* 2>/dev/null | sort -rh | head -3"
%wait 2 5
/dev/vda3        20G   20G   12M 100% /
Archived and active journals take up 4.0G in the file system.
9.1G	/var/crash
4.2G	/var/log
1.1G	/var/lib
$ ssh cache01.@{dom} "sudo ls -lh /var/crash | tail -3; sudo journalctl --vacuum-size=500M 2>&1 | tail -1"
%wait 2 4
-rw-------. 1 root root 3.1G @{ago 210d %b %e} core.redis.@{int 1000 9000}
-rw-------. 1 root root 3.0G @{ago 209d %b %e} core.redis.@{int 1000 9000}
-rw-------. 1 root root 3.0G @{ago 209d %b %e} core.redis.@{int 1000 9000}
Vacuuming done, freed 3.5G of archived journals from /var/log/journal.
%thought crash dumps of months ago. ask before throwing those out, there is room now
$ «ansible-playbook -i inventory/production security.yml -e target='all:!db'» --limit cache01.@{dom} | tail -1
%wait 14 24
cache01.@{dom|<22} : ok=4    changed=2    unreachable=0    failed=0
$ ansible all -i inventory/production -m shell -a "grep -l 'libssl.*deleted' /proc/[0-9]*/maps 2>/dev/null | wc -l" -o | awk '$NF>0'
%wait 6 12
db01.@{dom} | CHANGED | rc=0 | (stdout) @{int 9 30}
db02.@{dom} | CHANGED | rc=0 | (stdout) @{int 9 30}
%thought only the databases still have the old one in memory
%notes
@{cv}: everything updated and restarted except db01 and db02
databases do not take client certificates, low risk. window tomorrow 05:30, db02 first
cache01 disk was full of old crash dumps (9 GB). ask @{p2} if they can go
security.yml stays in the repository, we need it again some day
%end
$ git add security.yml && git commit -qm 'playbook for urgent library updates' && git push -q
%wait 1 2
%shownotes
