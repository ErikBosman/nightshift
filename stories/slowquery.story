%title Slow query
%about finding out why one page takes nine seconds
%group systems
%let n = int 3 9
%let tot = int 21000000 64000000
%let cust = int 10000 99000
%log orders page takes @{n} seconds
$ curl -s -o /dev/null -w '%{time_total}\n' 'https://portal.@{dom}/orders?customer=@{cust}'
%wait @{n} @{n}.9
@{n}.@{int 100 899}412
%thought it is not the network. ask the database what it is busy with
$ psql -h db01.@{dom} -U @{me} shop
%wait .3 .9
psql (17.6)
SSL connection (protocol: TLSv1.3, cipher: TLS_AES_256_GCM_SHA384, compression: off, ALPN: postgresql)
Type "help" for help.

%prompt shop=>
$ select calls, round(mean_exec_time) as ms, rows/calls as rows, left(query, 60) as query from pg_stat_statements order by total_exec_time desc limit 5;
%wait .2 .8
 calls  |  ms  | rows |                            query
--------+------+------+--------------------------------------------------------------
   @{int 1000 9000} | @{red @{n}@{int 100 899}} |   20 | select o.*, c.name from orders o join customers c on c.id =
 @{int 100000 900000} |    2 |    1 | select * from sessions where token = $1
  @{int 10000 90000} |    7 |   12 | select * from order_lines where order_id = $1
    @{int 200 900} |  @{int 110 480} |    1 | refresh materialized view concurrently sales_day
  @{int 10000 90000} |    1 |    1 | update sessions set seen_at = now() where token = $1
(5 rows)

%thought first one, no contest
$ \x on
Expanded display is on.
$ select query from pg_stat_statements order by total_exec_time desc limit 1;
-[ RECORD 1 ]----------------------------------------------------------------
query | select o.*, c.name from orders o join customers c on c.id = o.customer_id+
      | where o.customer_id = $1 and lower(o.status) = $2                       +
      | order by o.created_at desc limit $3

$ \x off
Expanded display is off.
$ explain (analyze, buffers) select o.*, c.name from orders o join customers c on c.id = o.customer_id where o.customer_id = @{cust} and lower(o.status) = 'open' order by o.created_at desc limit 20;
%wait @{n} @{n}.9
                                                      QUERY PLAN
----------------------------------------------------------------------------------------------------------------------
 Limit  (cost=0.56..18210.44 rows=20 width=214) (actual time=@{n}102.551..@{n}391.204 rows=20 loops=1)
   Buffers: shared hit=@{int 10000 60000} read=@{int 400000 900000}
   ->  Nested Loop  (cost=0.56..@{int 200000 900000}.10 rows=214 width=214) (actual time=@{n}102.550..@{n}391.198 rows=20 loops=1)
         ->  @{yellow Index Scan Backward using orders_created_at_idx on orders o}  (actual time=@{n}102.519..@{n}390.988 rows=20 loops=1)
               Filter: ((customer_id = @{cust}) AND (lower(status) = 'open'::text))
               @{red Rows Removed by Filter: @{calc tot * 3 // 4}}
         ->  Index Scan using customers_pkey on customers c  (actual time=0.004..0.004 rows=1 loops=20)
               Index Cond: (id = @{cust})
 Planning Time: 0.@{int 200 900} ms
 Execution Time: @{n}391.@{int 100 900} ms
(10 rows)

%thought it walks back through all orders by date until it has twenty for this customer
%thought fine for a busy customer, terrible for one that ordered twice in five years
$ \d orders
                                       Table "public.orders"
   Column    |           Type           | Collation | Nullable |              Default
-------------+--------------------------+-----------+----------+------------------------------------
 id          | bigint                   |           | not null | nextval('orders_id_seq'::regclass)
 customer_id | bigint                   |           | not null |
 status      | text                     |           | not null | 'new'::text
 total       | numeric(12,2)            |           | not null |
 created_at  | timestamp with time zone |           | not null | now()
Indexes:
    "orders_pkey" PRIMARY KEY, btree (id)
    "orders_created_at_idx" btree (created_at)
Foreign-key constraints:
    "orders_customer_id_fkey" FOREIGN KEY (customer_id) REFERENCES customers(id)

%thought a foreign key does not come with an index. everybody learns that once
$ select reltuples::bigint, pg_size_pretty(pg_relation_size('orders')) from pg_class where relname = 'orders';
 reltuples | pg_size_pretty
-----------+----------------
  @{tot} | @{int 4 9}@{int 100 900} MB
(1 row)

%thought try it on the copy first
$ \c shop_copy
You are now connected to database "shop_copy" as user "@{me}".
%prompt shop_copy=>
$ create index concurrently orders_customer_created_idx on orders (customer_id, created_at desc);
%wait 40 75
CREATE INDEX
$ analyze orders;
%wait 2 5
ANALYZE
$ explain (analyze, costs off) select o.*, c.name from orders o join customers c on c.id = o.customer_id where o.customer_id = @{cust} and lower(o.status) = 'open' order by o.created_at desc limit 20;
%wait .1 .3
                                                    QUERY PLAN
------------------------------------------------------------------------------------------------------------------
 Limit (actual time=0.041..0.112 rows=20 loops=1)
   ->  Nested Loop (actual time=0.040..0.108 rows=20 loops=1)
         ->  @{green Index Scan using orders_customer_created_idx on orders o} (actual time=0.029..0.071 rows=20 loops=1)
               Index Cond: (customer_id = @{cust})
               Filter: (lower(status) = 'open'::text)
               Rows Removed by Filter: @{int 4 40}
         ->  Index Scan using customers_pkey on customers c (actual time=0.001..0.001 rows=1 loops=20)
               Index Cond: (id = @{cust})
 Planning Time: 0.311 ms
 @{green Execution Time: 0.1@{int 20 90} ms}
(10 rows)

%thought from @{n} seconds to a tenth of a millisecond. now for real, concurrently, so nobody waits
$ \c shop
You are now connected to database "shop" as user "@{me}".
%prompt shop=>
$ set lock_timeout = '3s';
SET
$ create index concurrently orders_customer_created_idx on orders (customer_id, created_at desc);
%wait 50 90
CREATE INDEX
$ select indexrelid::regclass, indisvalid from pg_index where indrelid = 'orders'::regclass;
         indexrelid          | indisvalid
-----------------------------+------------
 orders_pkey                 | t
 orders_created_at_idx       | t
 orders_customer_created_idx | t
(3 rows)

$ \q
%prompt
$ for i in 1 2 3; do curl -s -o /dev/null -w '%{time_total}\n' 'https://portal.@{dom}/orders?customer=@{cust}'; done
%pace .4
0.2@{int 100 900}08
0.1@{int 100 900}51
0.1@{int 100 900}77
%cd ~/src/@{project}
$ cd src/@{project}
%vim migrations/0@{int 112 190}_orders_customer_index.sql
-- The orders page of one customer read the whole table backwards.
-- Already made by hand in production, so this does nothing there.
create index concurrently if not exists orders_customer_created_idx
    on orders (customer_id, created_at desc);
%end
$ git add migrations && git commit -qm 'index for orders per customer' && git push -q
%wait 1 2.5
%notes
orders page: index on (customer_id, created_at) was missing. @{n} s -> 0.2 s
worst for customers with few orders, that is why nobody here saw it
todo: which other foreign keys have no index?
%end
%shownotes
