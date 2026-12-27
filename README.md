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

- **A whole night.** One shift takes about 8 hours: it starts with a to-do list,
  works through the storylines, and ends with a handover for the day shift. In
  between there are logs to watch, builds, backups and breaks.
- **30 storylines**, about 5 hours of them, with new made-up details every time.
- **Your own details.** Fill in a [configuration file](GUIDE.md#make-it-yours)
  with your computer, projects, colleagues and to-do list.
- **Your own storylines**, written as [plain text files](GUIDE.md#write-your-own-storyline).
- **Optional lock**, so that only Ctrl-C stops it.

**Everything is fake.** The program runs none of the commands you see and opens
no network connections. It only reads its own storylines and configuration.

## Quick start

Needs Python 3.8 or newer and nothing else.

```bash
git clone https://github.com/ErikBosman/nightshift.git
```

```bash
./nightshift/nightshift
```

Any key quits and gives you your terminal back. To make a configuration file and
fill in your own details:

```bash
./nightshift/nightshift --init-config
```

See the **[user guide](GUIDE.md)** for installation, options, the configuration
file, all storylines, starting it automatically and troubleshooting.
