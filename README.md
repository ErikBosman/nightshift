# nightshift

A text-only "hacking" screensaver for the Linux terminal that tries to look like
the real thing: one shell, someone typing at a human pace, and tool output whose
addresses, credentials and timings add up. No flashing panels, and no green rain
unless someone gets bored and types `cmatrix`.

```
[root@web04 ~]# ps -eo user,pid,ppid,pcpu,etime,args --sort=-pcpu | head -3
USER         PID    PPID %CPU     ELAPSED COMMAND
apache    744948       1  389  1-02:00:28 [kworker/u9:2-events]
mysql       1204       1  1.8 235-04:11:09 /usr/libexec/mariadbd --basedir=/usr
[root@web04 ~]# # kernel thread owned by apache, sure

 fedora  incident 3/32     cpu  12%  mem 39%  load 0.61 0.48 0.40  net ↓  4 kB/s ↑  1 kB/s  Mon 28 Dec 2026  02:14:07
```

- **A whole night.** One shift takes about 8 hours: someone sits down,
  works through the storylines, and ends with a handover for the day shift. In
  between there are logs to watch, builds, backups and breaks.
- **100 storylines**, almost 20 hours of them, so that two nights are never the
  same. All details are made up again every time.
- **AI, if you like.** Seven storylines are about chatbots, agents and cloned
  voices. Leave them out with `--ai no`, or watch only those with `--ai only`.
- **Funny ones, if you dare.** Eleven storylines are not serious at all: a coffee
  machine that thinks it is a teapot, a colleague stuck in vim for a year. They are
  off until you say `--funny`, or `--funny only`.
- **Familiar programs.** btop, htop, iftop, mc, ncdu and tig come by, all showing
  the same made-up computer. And `sl`, `cowsay` and friends, when nobody is looking.
- **More windows.** Now and then a second or third terminal window opens next to
  the first, with btop on the right for example, while the work goes on.
- **A status line** with the time, the date, and processor, memory and network
  load that goes up when a build or download is "running".
- **A menu** to choose storylines and settings, and to save them.
- **Your own details.** Fill in [your computer, projects, colleagues and to-do
  list](GUIDE.md#make-it-yours), in the menu or in a configuration file.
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

Any key quits and gives you your terminal back. To choose storylines, fill in your
own details and save it all:

```bash
./nightshift/nightshift --menu
```

See the **[user guide](GUIDE.md)** for installation, options, the menu, the
configuration file, all storylines, starting it automatically and troubleshooting.
