%title New database version
%about moving a database four versions ahead, in one night
%group systems
%let a = 13
%let b = 17
%let gb = int 140 420
%let rows = int 20000000 90000000
%log postgres @{a} to @{b} on db01, window until 05:00, @{first3} knows
%cd ~/work/upgrade
$ mkdir -p work/upgrade && cd $_ && cat plan.md
1. rehearse on a copy              (done twice, 6 and 4 minutes)
2. stop the application, page "back at 5"
3. last backup, note the numbers
4. pg_upgrade --check, then --link
5. statistics, extensions, numbers again
6. application on, watch for 30 minutes
way back until step 4: start the old one. after that: the backup
%thought the best part of a plan is the last line
$ ssh db01.@{dom}
%wait .6 1.4
Last login: @{ago 1d %a %b %e %H:%M:%S %Y} from @{vpnip}
%prompt [root@db01 ~]#
$ sudo -u postgres psql -Atc "select version()" | cut -c1-20; du -sh /var/lib/pgsql/@{a}/data | cut -f1; df -h /var/lib/pgsql | tail -1 | awk '{print $4" free"}'
%wait 1 3
PostgreSQL @{a}.@{int 14 22}
@{gb}G
@{int 210 600}G free
$ ssh lb01.@{dom} 'haproxyctl maintenance shop on' && sudo -u postgres psql -Atc "select count(*) from pg_stat_activity where backend_type='client backend' and pid<>pg_backend_pid()"
%wait 3 6
shop: maintenance page
2
$ sudo -u postgres psql -Atc "select application_name, state, now()-xact_start from pg_stat_activity where backend_type='client backend' and pid<>pg_backend_pid()"
%wait .3 .8
pgbouncer|idle|
@{yellow excel}|idle in transaction|@{int 2 9} days 0@{int 1 9}:1@{int 0 9}:44.@{int 100000 900000}
%thought somebody has had excel open on the production database for days. goodbye excel
$ sudo -u postgres psql -Atc "select pg_terminate_backend(pid) from pg_stat_activity where application_name='excel'"
t
%vim numbers.sql
-- the same questions before and after
select 'orders', count(*), sum(total), max(id) from orders
union all select 'customers', count(*), sum(length(email)), max(id) from customers
union all select 'lines', count(*), sum(quantity), max(id) from order_lines
order by 1;
select count(*) as indexes from pg_indexes where schemaname = 'public';
select count(*) as functions from pg_proc p join pg_namespace n on n.oid = pronamespace
 where nspname = 'public';
%end
$ sudo -u postgres psql -d shop -f numbers.sql -o before.txt && cat before.txt
%wait 14 28
 ?column?  |   count    |     sum      |    max
-----------+------------+--------------+-----------
 customers |     @{int 200000 900000} |     @{int 5000000 9000000}  |    @{int 910000 990000}
 lines     |   @{rows} |    @{int 100000000 200000000} |  @{calc rows + 41822}
 orders    |    @{int 5000000 9000000} | @{int 1000000000 4000000000}   |   @{int 9000000 9900000}
(3 rows)
$ sudo -u postgres pgbackrest --stanza=shop --type=diff backup | tail -2
%bar 45 P00   INFO: backup file db01:/var/lib/pgsql/@{a}/data/base/16402/@{calc 24000 + pct} (1GB, @{pct}%)
P00   INFO: new backup label = @{now %Y%m%d-%H%M%S}D
P00   INFO: backup command end: completed successfully
$ systemctl stop postgresql-@{a} pgbouncer && /usr/pgsql-@{b}/bin/postgresql-@{b}-setup initdb && cd /var/lib/pgsql
%wait 6 11
%cd /var/lib/pgsql
Initializing database ... OK
$ sudo -u postgres /usr/pgsql-@{b}/bin/pg_upgrade -b /usr/pgsql-@{a}/bin -B /usr/pgsql-@{b}/bin -d @{a}/data -D @{b}/data --link --jobs 8 --check
%wait 3 5
%pace 1.1
Performing Consistency Checks
-----------------------------
Checking cluster versions                                     ok
Checking database user is the install user                    ok
Checking for prepared transactions                            ok
Checking for contrib/isn with bigint-passing mismatch         ok
Checking for valid logical replication slots                  ok
Checking for presence of required libraries                   @{red fatal}

Your installation references loadable libraries that are missing from the
new installation.  A list of problem libraries is in the file:
    /var/lib/pgsql/@{b}/data/pg_upgrade_output.d/loadable_libraries.txt
Failure, exiting
%thought that was not in the rehearsal. breathe. nothing has changed yet
$ cat /var/lib/pgsql/@{b}/data/pg_upgrade_output.d/*/loadable_libraries.txt
could not load library "$libdir/pg_trgm_extra": ERROR:  could not access file: No such file or directory
In database: shop
$ systemctl start postgresql-@{a} && sudo -u postgres psql -d shop -Atc "select extname, extversion from pg_extension; select count(*) from pg_depend d join pg_extension e on e.oid=refobjid where extname='pg_trgm_extra' and deptype<>'e'"; rpm -qa --last | grep trgm
%wait 3 6
plpgsql|1.0
pg_trgm|1.5
@{red pg_trgm_extra}|0.2
0
pg_trgm_extra_@{a}-0.2-1.x86_64          @{ago 4d %a %d %b %Y %I:%M:%S %p %Z}
%thought installed four days ago, after my last rehearsal. and nothing uses it. somebody was trying something out
$ sudo -u postgres psql -d shop -c 'drop extension pg_trgm_extra' && systemctl stop postgresql-@{a} && sudo -u postgres /usr/pgsql-@{b}/bin/pg_upgrade -b /usr/pgsql-@{a}/bin -B /usr/pgsql-@{b}/bin -d @{a}/data -D @{b}/data --link --jobs 8 --check | tail -2
%wait 7 12
DROP EXTENSION

*Clusters are compatible*
%thought now the real one. after this there is no way back but the backup
$ sudo -u postgres /usr/pgsql-@{b}/bin/pg_upgrade -b /usr/pgsql-@{a}/bin -B /usr/pgsql-@{b}/bin -d @{a}/data -D @{b}/data --link --jobs 8 | grep -vE '^(Checking|---|$)'
%wait 3 6
%pace 9
Performing Consistency Checks
Performing Upgrade
Setting locale and encoding for new cluster                   ok
Analyzing all rows in the new cluster                         ok
Freezing all rows in the new cluster                          ok
Restoring database schemas in the new cluster                 ok
Adding ".old" suffix to old global/pg_control                 ok
Linking user relation files                                   ok
Setting next OID for new cluster                              ok
Sync data directory to disk                                   ok
@{green Upgrade Complete}
$ cp -p @{a}/data/pg_hba.conf @{b}/data/ && diff <(grep -vE '^\s*(#|$)' @{a}/data/postgresql.conf | sort) <(grep -vE '^\s*(#|$)' @{b}/data/postgresql.conf | sort) | grep '^<' > diff.conf; wc -l < diff.conf; sed -i 's/^< //' diff.conf && mv diff.conf @{b}/data/conf.d-@{org}.conf && echo "include 'conf.d-@{org}.conf'" >> @{b}/data/postgresql.conf
%wait .5 1.5
@{int 14 29}
$ systemctl enable --now postgresql-@{b} pgbouncer && sudo -u postgres vacuumdb --all --analyze-in-stages --jobs 8 | tail -3
%wait 40 70
vacuumdb: processing database "shop": Generating minimal optimizer statistics (1 target)
vacuumdb: processing database "shop": Generating medium optimizer statistics (10 targets)
vacuumdb: processing database "shop": Generating default (full) optimizer statistics
%thought without statistics the first morning is terribly slow. learned that the hard way
$ cd && sudo -u postgres psql -d shop -f numbers.sql -o after.txt && diff before.txt after.txt && echo '@{green the same}'
%cd ~
%wait 12 24
@{green the same}
$ sudo -u postgres psql -d shop -c 'alter extension pg_trgm update' && ssh lb01.@{dom} 'haproxyctl maintenance shop off' && curl -so /dev/null -w '%{http_code} %{time_total}\n' https://shop.@{dom}/
%wait 3 6
ALTER EXTENSION
shop: online
200 0.0@{int 41 90}
$ sudo -u postgres psql -d shop -Atc "select round(mean_exec_time::numeric,1), calls, left(query,60) from pg_stat_statements order by total_exec_time desc limit 4"
%wait 60 90
@{int 1 9}.@{int 1 9}|@{int 900 4000}|select * from products where id = $1
@{int 10 40}.@{int 1 9}|@{int 90 400}|select o.*, c.name from orders o join customers c on c.id =
0.@{int 1 9}|@{int 4000 9000}|select value from settings where key = $1
0.@{int 1 9}|@{int 900 3000}|update carts set updated = now() where id = $1
%thought all fast. old directory stays until friday, but it may never be started again
$ chmod 000 /usr/pgsql-@{a}/bin/postgres && systemctl disable postgresql-@{a} 2>/dev/null; exit
%prompt
%cd ~/work/upgrade
%wait .2 .5
logout
Connection to db01.@{dom} closed.
%notes
db01 runs postgres @{b}. shop was offline for half an hour. all numbers equal before and after
an extension from four days ago stopped the check. unused, removed. ask who wanted that
old version stays on disk until friday, then remove it (hard links, takes little space)
next time: rehearse the evening before, not the week before
%end
%shownotes
