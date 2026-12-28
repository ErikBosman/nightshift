%title Database
%about finding out who read too much in a database
%group forensics
%let t0 = epoch 38h
%let rows = int 41000 98000
%let ip = ip
%log @{Org} customers table, large read
%cd ~/cases/@{org}
$ cd cases/@{org} && ssh db01.@{dom} "sudo grep -hE 'duration: [0-9]{5,}' /var/lib/pgsql/data/log/postgresql-*.log" | cut -c1-170 | tail -5
%wait 1.5 3
@{at t0 -9000 %Y-%m-%d %H:%M:%S}.@{int 100 999} @{now %Z} [@{int 1000 9000}] app@shop LOG:  duration: @{int 10000 13000}.@{int 100 999} ms  statement: REFRESH MATERIALIZED VIEW sales_day
@{at t0 0 %Y-%m-%d %H:%M:%S}.@{int 100 999} @{now %Z} [@{int 1000 9000}] report@shop LOG:  duration: @{int 31000 48000}.@{int 100 999} ms  statement: COPY (SELECT * FROM customers) TO STDOUT WITH CSV HEADER
@{at t0 70000 %Y-%m-%d %H:%M:%S}.@{int 100 999} @{now %Z} [@{int 1000 9000}] app@shop LOG:  duration: @{int 10000 13000}.@{int 100 999} ms  statement: REFRESH MATERIALIZED VIEW sales_day
%thought select star from customers, as csv, by the report account. at @{at t0 0 %H:%M}
$ psql -h db01.@{dom} -U auditor shop
%wait .4 1
psql (17.6)
SSL connection (protocol: TLSv1.3, cipher: TLS_AES_256_GCM_SHA384, compression: off, ALPN: postgresql)
Type "help" for help.

%prompt shop=>
$ select count(*) from customers;
%wait .3 .8
 count
-------
 @{rows}
(1 row)

$ \dp customers
                                Access privileges
 Schema |   Name    | Type  |     Access privileges     | Column privileges | Policies
--------+-----------+-------+---------------------------+-------------------+----------
 public | customers | table | owner=arwdDxtm/owner     +|                   |
        |           |       | app=arw/owner            +|                   |
        |           |       | @{yellow report=r/owner}            +|                   |
        |           |       | auditor=r/owner           |                   |
(1 row)

%thought report can read the whole table. all columns. let's see what is in there
$ select column_name, data_type from information_schema.columns where table_name = 'customers' order by ordinal_position;
  column_name  |        data_type
---------------+--------------------------
 id            | bigint
 name          | text
 email         | text
 phone         | text
 birth_date    | date
 street        | text
 city          | text
 iban          | text
 created_at    | timestamp with time zone
 note          | text
(10 rows)

%thought birth dates and bank accounts. a sales report needs neither
$ select date_trunc('day', at)::date as day, client_addr, count(*), sum(rows) from audit.reads where role = 'report' group by 1, 2 order by 1 desc, 4 desc limit 8;
%wait .5 1.5
    day     | client_addr  | count |  sum
------------+--------------+-------+--------
%let r = @{net}.31
 @{ago 1d %Y-%m-%d} | @{r|<12} |    24 |   @{int 2000 2900}
 @{at t0 0 %Y-%m-%d} | @{ip|<12} |     1 | @{rows|>6}
 @{at t0 0 %Y-%m-%d} | @{r|<12} |    24 |   @{int 2000 2900}
 @{ago 3d %Y-%m-%d} | @{r|<12} |    24 |   @{int 2000 2900}
 @{ago 4d %Y-%m-%d} | @{r|<12} |    24 |   @{int 2000 2900}
(5 rows)

%thought every hour from .31, that is the report server. and once from @{ip}
$ \q
%prompt
$ grep -F '@{ip}' leases.txt; ssh jump.@{dom} "last -F | grep -F '@{ip}' | head -3"
%wait .8 2
@{ip} @{mac} ws-@{int 100 499} @{u3}
@{u3|<9} pts/4        @{ip}    @{at t0 -600 %a %b %e %H:%M:%S %Y} - @{at t0 900 %a %b %e %H:%M:%S %Y}  (00:25)
$ ssh jump.@{dom} "sudo ausearch -ua @{u3} -ts @{at t0 -600 %m/%d/%Y} @{at t0 -600 %H:%M:%S} -i | grep -oE 'proctitle=.*' | uniq | head"
%wait 1 3
proctitle=psql -h db01 -U report shop
proctitle=ls -la
proctitle=gzip customers.csv
proctitle=scp customers.csv.gz files01:/srv/share/marketing/
%thought scp to the marketing share. does not look like a thief, looks like a favour for a colleague
$ ssh files01.@{dom} "ls -l /srv/share/marketing/ | grep -i cust; sudo smbstatus -L 2>/dev/null | grep -c customers"
%wait .8 2
-rw-rw-r--. 1 @{u3} marketing @{int 2000000 6000000} @{at t0 700 %b %e %H:%M} customers.csv.gz
0
%think 5 11
$ ssh files01.@{dom} "sudo journalctl -t smbd_audit --since '@{at t0 0 %Y-%m-%d %H:%M}' -o cat | grep customers.csv | cut -d'|' -f1,3,5 | sort | uniq -c"
%wait 2 4
      1 @{u3}|create|ok
      2 @{u6}|pread|ok
%thought one person opened it. so it is contained. call both of them, do not mail
$ ssh files01.@{dom} "sudo chmod 000 /srv/share/marketing/customers.csv.gz && sudo chown root:root /srv/share/marketing/customers.csv.gz"
%wait .6 1.4
%vim fix.sql
-- the reports only need totals per city and month
create view report_customers as
    select id, city, date_trunc('month', created_at) as month
    from customers;

revoke select on customers from report;
grant select on report_customers to report;

-- nobody logs in as report by hand
alter role report connection limit 4;
alter role report set statement_timeout = '20s';
%end
$ psql -h db01.@{dom} -U owner shop -1 -f fix.sql
%wait .5 1.2
CREATE VIEW
REVOKE
GRANT
ALTER ROLE
ALTER ROLE
$ ssh rep01.@{dom} "sudo systemctl start report-hourly && systemctl show -p Result report-hourly"
%wait 6 12
Result=success
%notes
@{u3} exported all @{rows} customers @{at t0 0 %a %H:%M}, for marketing. @{u6} opened the file twice
no sign of bad intent, but it is personal data: tell @{p1} first thing, privacy officer decides
file locked, not deleted. report account sees totals only from now on
the shared password of "report" is the real problem. everybody knew it
%end
%shownotes
