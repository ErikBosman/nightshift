%title Memory leak
%about a service that grows until it is killed
%group code
%let pid = int 2000 90000
%let day = int 380 620
%log @{project} gets killed every four days
$ ssh @{server} 'journalctl -k --no-pager | grep -i "out of memory" | tail -3'
%wait .8 2
@{ago 9d %b %d %H:%M:%S} @{server} kernel: Out of memory: Killed process @{int 2000 90000} (@{project}) total-vm:@{int 4000000 5000000}kB, anon-rss:@{int 3000000 3900000}kB
@{ago 5d %b %d %H:%M:%S} @{server} kernel: Out of memory: Killed process @{int 2000 90000} (@{project}) total-vm:@{int 4000000 5000000}kB, anon-rss:@{int 3000000 3900000}kB
@{ago 1d %b %d %H:%M:%S} @{server} kernel: Out of memory: Killed process @{int 2000 90000} (@{project}) total-vm:@{int 4000000 5000000}kB, anon-rss:@{int 3000000 3900000}kB
%thought every four days, like clockwork. a straight line up, then
$ ssh @{server} 'sar -r -f /var/log/sa/sa@{ago 1d %d} | awk "NR%12==4 {print \$1, \$5}"'
%wait .8 2
@{ago 1d %H:00:01} 41.@{int 10 99}
@{ago 23h %H:00:01} 42.@{int 10 99}
@{ago 21h %H:00:01} 44.@{int 10 99}
@{ago 19h %H:00:01} 45.@{int 10 99}
@{ago 17h %H:00:01} 47.@{int 10 99}
@{ago 15h %H:00:01} 48.@{int 10 99}
@{ago 13h %H:00:01} 50.@{int 10 99}
%thought day and night the same. so it does not depend on visitors. a timer?
%cd ~/src/@{project}
$ cd src/@{project} && grep -rn 'timer_add\|every(' src | head
src/main.c:88:    timer_add(loop, 60 * 60, rotate_log, srv);
src/main.c:89:    timer_add(loop, 5, health_check, srv);
src/main.c:90:    timer_add(loop, 30, reload_if_changed, srv);
%thought three candidates. make it hurry up: all of them a hundred times a second
$ cmake -B build-prof -DCMAKE_BUILD_TYPE=RelWithDebInfo -DTIMER_SCALE=1000 >/dev/null && cmake --build build-prof -j8 | tail -1
%wait 18 32
[100%] Built target @{project}
$ timeout 60 heaptrack ./build-prof/@{project} --config test.toml
heaptrack output will be written to "/home/@{me}/src/@{project}/heaptrack.@{project}.@{pid}.zst"
starting application, this might take some time...
%wait 59 61
heaptrack stats:
	allocations:          	@{int 400000 900000}
	leaked allocations:   	@{int 11000 12500}
	temporary allocations:	@{int 90000 200000}
Heaptrack finished! Now run the following to investigate the data:

  heaptrack --analyze "/home/@{me}/src/@{project}/heaptrack.@{project}.@{pid}.zst"
$ heaptrack_print -l 1 -f heaptrack.@{project}.@{pid}.zst | sed -n '/MEMORY LEAKS/,/^$/p' | head -16
%wait 3 6
MEMORY LEAKS
@{red @{int 46 49}.@{int 10 99}M leaked over 11964 calls from}
getdelim
  in /lib64/libc.so.6
read_file
  at src/util/file.c:41
load_config
  at src/config.c:118
health_check
  at src/health.c:27
timer_fire
  at src/loop.c:203

$ sed -n '19,48p' src/health.c
static bool health_check(struct server *srv)
{
    struct config *cfg = load_config(srv->path);

    if (!cfg)
        return report(srv, "config is not readable");

    if (cfg->port != srv->port)
        return report(srv, "config changed, restart needed");

    if (!db_ping(srv->db))
        return report(srv, "database does not answer");

    config_free(cfg);
    return report(srv, NULL);
}
%thought config_free only when all is well. but it is well, mostly? look at config_free
$ grep -n -A9 '^void config_free' src/config.c
131:void config_free(struct config *cfg)
132-{
133-    free(cfg->host);
134-    free(cfg->db_url);
135-    free(cfg);
136-}
$ grep -n -B2 -A12 'struct config {' src/config.h | grep -n char
6:7-    char *host;
7:8-    char *db_url;
8:9-    char *text;      /* the whole file, others point into it */
%thought text was added later. nobody told config_free. 4 kB every five seconds
$ python3 -c "print(4096 * 86400 / 5 / 1e6, 'MB a day')"
70.7788 MB a day
%thought not enough for four days. what else. early returns, and the reload
$ ssh @{server} "journalctl -u @{project} --since -1h --no-pager -o cat | sort | uniq -c | sort -rn | head -3"
%wait .8 2
    @{int 690 720} health: config changed, restart needed
     12 GET /status 200
%thought somebody edited the config and never restarted. so production takes the early return, every single time
%vim src/health.c
static bool health_check(struct server *srv)
{
    struct config *cfg = load_config(srv->path);
    const char *problem = NULL;

    if (!cfg)
        return report(srv, "config is not readable");

    if (cfg->port != srv->port)
        problem = "config changed, restart needed";
    else if (!db_ping(srv->db))
        problem = "database does not answer";

    config_free(cfg);
    return report(srv, problem);
}
%end
$ sed -i 's|^    free(cfg->db_url);|&\n    free(cfg->text);|' src/config.c && cmake --build build-prof -j8 | tail -1
%wait 6 11
[100%] Built target @{project}
$ «timeout 60 heaptrack ./build-prof/@{project} --config test.toml» 2>&1 | grep leaked
%wait 60 62
	leaked allocations:   	@{int 2 6}
$ cmake -B build-asan -DSANITIZE=address >/dev/null && cmake --build build-asan -j8 | tail -1 && ctest --test-dir build-asan | tail -3
%wait 35 60
[100%] Built target @{project}
100% tests passed, 0 tests failed out of @{int 80 170}

$ git commit -qam 'free the config on every path, including its text' && git push -q
%wait 1 2.5
$ ssh @{server} 'systemctl show -p MemoryCurrent @{project}; sudo systemctl restart @{project}; sleep 5; systemctl show -p MemoryCurrent @{project}'
%wait 6 8
MemoryCurrent=@{int 1200 2900}@{int 100000 900000}
MemoryCurrent=@{int 21 48}@{int 100000 900000}
%notes
leak in the health check: config not freed on early return, and config_free forgot one field
only in production, because the config was edited there and never reloaded
restarted, that also buys four days. fix goes out with the next release
add MemoryMax= and an alarm at half of it
%end
%shownotes
