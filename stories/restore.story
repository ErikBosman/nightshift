%title Restore test
%about proving that the backup can really be put back
%group systems
%let snap = hex 8
%let rows = int 1200000 4900000
%let gb = int 38 96
%log quarterly restore test, not from paper but for real
%cd ~/restore
$ mkdir -p restore && cd $_
$ restic snapshots --tag nightly --latest 5 --compact
%wait 1 3
%secret enter password for repository:
repository @{hex 8} opened (version 2, compression level auto)
ID        Time                 Host        Tags
---------------------------------------------------------------
@{hex 8}  @{ago 4d %Y-%m-%d} 02:15:01  db01        nightly
@{hex 8}  @{ago 3d %Y-%m-%d} 02:15:02  db01        nightly
@{hex 8}  @{ago 2d %Y-%m-%d} 02:15:01  db01        nightly
@{hex 8}  @{ago 1d %Y-%m-%d} 02:15:01  db01        nightly
@{snap}  @{ago 0d %Y-%m-%d} 02:15:02  db01        nightly
---------------------------------------------------------------
5 snapshots
%thought five nights, no holes. but "it ran" is not "it works"
$ restic check --read-data-subset=5%
using temporary cache in /tmp/restic-check-cache-@{int 100000 999999}
create exclusive lock for repository
load indexes
check all packs
check snapshots, trees and blobs
%wait 6 12
%bar 34 [0:@{int 10 59}] @{pct}.00%  packs
no errors were found
%thought pretend db01 burned down. empty machine, only the manual and this repository
$ virt-install --name restore-test --memory 8192 --vcpus 4 --disk size=200 --import --cloud-init user-data=min.yaml --osinfo fedora@{fc} --noautoconsole
%wait 5 11

Starting install...
Creating domain...
Domain creation completed.
$ date +%s > /tmp/t0; ssh root@restore-test
%wait 9 16
Warning: Permanently added 'restore-test' (ED25519) to the list of known hosts.
%prompt [root@restore-test ~]#
$ dnf -y -q install postgresql17-server restic && postgresql-setup --initdb
%wait 25 45
 * Initializing database in '/var/lib/pgsql/data'
 * Initialized, logs are in /var/lib/pgsql/initdb_postgresql.log
$ restic -r sftp:backup@bak01.@{dom}:/srv/restic restore @{snap} --target /srv/restore
%wait 1 2
%secret enter password for repository:
repository @{hex 8} opened (version 2, compression level auto)
restoring snapshot @{snap} of [/var/backups/pg /etc] at @{ago 0d %Y-%m-%d} 02:15:02 by root@db01 to /srv/restore
%bar 80 [@{pct}%]  @{gb}.@{int 10 99} GiB total, @{int 90 240} MiB/s
Summary: Restored @{int 2000 4000} files/dirs (@{gb}.@{int 100 999} GiB) in 6:@{int 10 59}
$ ls -lh /srv/restore/var/backups/pg
total @{gb}G
-rw-r-----. 1 26 26 1.@{int 1 9}K @{ago 0d %b %e} 02:14 globals.sql
drwxr-x---. 2 26 26 4.0K @{ago 0d %b %e} 02:14 shop.dir
$ systemctl start postgresql && sudo -u postgres psql -qf /srv/restore/var/backups/pg/globals.sql
%wait 2 4
psql:/srv/restore/var/backups/pg/globals.sql:14: ERROR:  role "postgres" already exists
%thought that one is normal
$ sudo -u postgres createdb -O owner shop && sudo -u postgres pg_restore -j4 -d shop /srv/restore/var/backups/pg/shop.dir
%wait 55 90
pg_restore: error: could not execute query: ERROR:  @{red extension "pg_trgm" is not available}
DETAIL:  Could not open extension control file "/usr/share/pgsql/extension/pg_trgm.control": No such file or directory.
pg_restore: warning: errors ignored on restore: 3
%thought aha. contrib package. not in the manual. this is why we do this
$ dnf -y -q install postgresql17-contrib && sudo -u postgres dropdb shop && sudo -u postgres createdb -O owner shop
%wait 8 16
$ «sudo -u postgres pg_restore -j4 -d shop /srv/restore/var/backups/pg/shop.dir»; echo $?
%wait 70 110
0
$ sudo -u postgres psql shop -Atc "select count(*), max(created_at)::timestamp(0) from orders"
%wait 1 3
@{rows}|@{ago 0d %Y-%m-%d} 02:14:@{int 10 58}
%thought last order from just before the backup. compare with the real one
$ ssh db01.@{dom} "psql shop -Atc \"select count(*) from orders where created_at < '@{ago 0d %Y-%m-%d} 02:15'\""
%wait 1 3
@{rows}
%thought exactly the same. contents too?
$ Q="select md5(string_agg(t::text, '' order by id)) from (select * from customers order by id) t"; sudo -u postgres psql shop -Atc "$Q"; ssh db01.@{dom} "psql shop -Atc \"$Q\""
%wait 4 8
%let h = hex 32
@{h}
@{h}
$ systemctl list-units --failed --no-legend; ls /srv/restore/etc | wc -l; ls /srv/restore/etc/pki/tls/private /srv/restore/etc/@{project} 2>&1
@{int 180 260}
/srv/restore/etc/pki/tls/private:
portal.key

ls: cannot access '/srv/restore/etc/@{project}': No such file or directory
%thought config of @{project} is missing from the backup. where does it live then
$ exit
logout
Connection to restore-test closed.
%prompt
$ ssh db01.@{dom} 'readlink -f /etc/@{project}; grep -n -A6 "^\[paths\|exclude" /etc/backup.toml'
%wait .8 1.8
/opt/@{project}/etc
12:[paths]
13-include = ["/var/backups/pg", "/etc"]
14:exclude = ["*.log", "/etc/selinux"]
%thought a link. the backup saves the link, not what is behind it
$ ssh db01.@{dom} "sudo sed -i 's|\"/etc\"\]|\"/etc\", \"/opt/@{project}/etc\"]|' /etc/backup.toml && sudo systemctl start backup && restic ls latest --tag nightly | grep -c '/opt/@{project}/etc'"
%wait 25 45
@{int 5 14}
$ echo $(( ($(date +%s) - $(cat /tmp/t0)) / 60 )) minutes
@{int 41 58} minutes
%vim manual.diff
 ## Database server is lost

 1. Make a new Fedora machine with 200 GB disk
-2. Install postgresql17-server and restic
+2. Install postgresql17-server, postgresql17-contrib and restic
 3. Restore the latest snapshot to /srv/restore
 4. Load globals.sql. "role postgres already exists" is normal
 5. Create the database, then pg_restore -j4
+6. Copy /opt/@{project}/etc back, /etc/@{project} is only a link to it
+7. Compare the number of orders with the last report

+Time needed: about one hour. Tested @{now %d %B %Y}.
%end
$ virsh destroy restore-test && virsh undefine restore-test --remove-all-storage
Domain 'restore-test' destroyed

Domain 'restore-test' has been undefined
Volume 'vda'(/var/lib/libvirt/images/restore-test.qcow2) removed.
%notes
restore works: @{rows} orders, same checksum as production. under one hour
two holes: contrib package not in the manual, config of @{project} never was in the backup
both fixed tonight. next test in three months, then somebody else with only the manual
%end
%shownotes
