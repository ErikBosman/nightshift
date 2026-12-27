# nightshift

A text-only "hacking" screensaver for the Linux terminal that tries to look like
the real thing: one shell, someone typing at a human pace, and tool output whose
addresses, credentials and timings add up. No flashing panels, no green rain.

```
[root@web04 ~]# ps -eo user,pid,ppid,pcpu,etime,args --sort=-pcpu | head -3
USER         PID    PPID %CPU     ELAPSED COMMAND
apache    744948       1  389  1-02:00:28 [kworker/u9:2-events]
mysql       1204       1  1.8 235-04:11:09 /usr/libexec/mariadbd --basedir=/usr
[root@web04 ~]# # kernel thread owned by apache, sure
```

Eight storylines, about an hour in total before one repeats, with new made-up
details every time.

**Everything is fake.** The script runs no commands, opens no network
connections and reads or writes no files.

## Quick start

Needs Python 3 and nothing else.

```bash
git clone https://github.com/ErikBosman/nightshift.git
```

```bash
./nightshift/nightshift
```

Any key quits and gives you your terminal back.

See the **[user guide](GUIDE.md)** for installation, options, all storylines,
starting it automatically and troubleshooting.
