# User guide for Linux

- [Requirements](#requirements)
- [Install](#install)
- [Run and quit](#run-and-quit)
- [Options](#options)
- [The menu](#the-menu)
- [Extra windows](#extra-windows)
- [The status line](#the-status-line)
- [Make it yours](#make-it-yours)
- [The storylines](#the-storylines)
- [Write your own storyline](#write-your-own-storyline)
- [Start it automatically](#start-it-automatically)
- [Tips for a convincing look](#tips-for-a-convincing-look)
- [Troubleshooting](#troubleshooting)
- [Is it safe?](#is-it-safe)
- [Update and uninstall](#update-and-uninstall)

## Requirements

- Linux with Python 3.8 or newer. No extra Python packages.
- A terminal with colour and UTF-8 support, which is any current one.
- A window at least 120 columns wide looks best. 80 works, but long lines wrap.

Fedora, Ubuntu, Debian, Arch and openSUSE desktops normally have Python already.
To check:

```bash
python3 --version
```

If it is missing, install the `python3` package (`python` on Arch) with your
package manager.

## Install

Download it:

```bash
git clone https://github.com/ErikBosman/nightshift.git ~/nightshift
```

Keep the files together: the program needs the other files in that directory.
You can run it from there as `~/nightshift/nightshift`. To be able to type just
`nightshift` anywhere, link it into your personal bin directory:

```bash
mkdir -p ~/.local/bin && ln -s ~/nightshift/nightshift ~/.local/bin/nightshift
```

Fedora has `~/.local/bin` in the path by default. Ubuntu and Debian add it at
your next login, once the directory exists. If the command is still not found,
add this line to `~/.bashrc` (or `~/.zshrc`) and open a new terminal:

```bash
export PATH="$HOME/.local/bin:$PATH"
```

You do not need root for any of this.

## Run and quit

```bash
nightshift
```

Press **any key** to quit, including Ctrl-C, Escape or an arrow key. The screen
goes back to what it showed before. What you type is not passed on to your shell.

To make only **Ctrl-C** stop it, so that a bump against the keyboard does not:

```bash
nightshift --lock
```

All other keys are then ignored, also Escape and Ctrl-Z. This is **not a security
lock**: anyone can press Ctrl-C and use your session.

One shift takes about 8 hours. It ends with a handover, and then the next shift
starts. In between the storylines the screen shows long jobs such as a log, a
build or a backup, or nothing for a few minutes. There are also programs that fill
the window: `btop`, `htop`, `iftop`, `mc`, `ncdu` and `tig`. They are drawn by
nightshift itself, so you do not need to install them, and the files and processes
in them are made up. They need a window of at least 80 by 21. And sometimes it is
time for `sl`, `cowsay`, `fortune`, `figlet` or `cmatrix`.

A blinking cursor is not a crash. For a shorter shift:

```bash
nightshift --hours 2
```

## Options

| Option | What it does |
| --- | --- |
| `--menu` | choose storylines and settings, and save them |
| `--list` | list the storylines with their length and exit |
| `--story NAME` | play only this storyline or group; repeat it to play several in that order |
| `--funny` | also play the funny storylines; `--funny only` plays nothing else |
| `--ai no` | leave out the storylines about AI; `--ai only` plays nothing else |
| `--hours N` | length of one shift, from 0.5 to 24 (default 8) |
| `--lock` | ignore the keyboard, only Ctrl-C quits |
| `--no-windows` | never open a second terminal window |
| `--no-status` | hide the status line at the bottom |
| `--speed N` | speed factor: `2` is twice as fast, `0.7` is calmer |
| `--user NAME` | user name in the prompt (default: yours) |
| `--host NAME` | host name in the prompt (default: this computer's) |
| `--classic` | old-style prompt, `[user@host dir]$` |
| `--seed N` | fixed random seed, for the same names and choices again |
| `--init-config` | create a configuration file to fill in |
| `--check-config` | check the configuration and your own storylines |
| `--config FILE` | use another configuration file |
| `--no-config` | ignore the configuration file |
| `--version` | show the version |
| `--help` | show a short summary |

Examples:

```bash
nightshift --story incident --story memory
```

```bash
nightshift --funny only
```

```bash
nightshift --user sam --host fedora --speed 1.3
```

Options win over the configuration file. By default your real user and host name
are on screen. Use `--user` and `--host` if you are going to record or stream it.

## The menu

```bash
nightshift --menu
```

Move with the arrow keys and choose with Enter. Under **Storylines** you turn
storylines on and off with Space, one at a time or a whole group. `a` turns all of
them on, `n` none, and `p` plays the current one right away. The other pages hold
the length of the shift, the funny and the AI storylines (no, yes, or only
those), the lock, the status line, and your own names, projects and to-do list.

**Save** (or `s`) writes your choices to the configuration file, and makes that file
if you do not have one. Comments and other settings in it stay as they are.
**Start** begins the shift, also with changes that you did not save.

## Extra windows

Now and then a second terminal window opens inside the first one, and closes again
after a few minutes. It has its own shell with its own work: btop, a build, a log, a
backup. Meanwhile the storyline continues in the main window. The first one opens
within about a minute.

How many fit depends on the size of your terminal, in characters:

| Your terminal | Extra windows |
| --- | --- |
| at least 110 wide and 23 high | one on the right |
| at least 160 wide and 43 high | up to two on the right, with every program |
| at least 80 wide and 41 high | one at the bottom |
| smaller | none |

A full-screen terminal or a smaller font gives more room. These are not real
windows of your desktop, so they also work over SSH and in tmux. Turn them off with
`--no-windows`, in the menu, or with `windows = no` in the configuration file.

## The status line

The bottom line shows the computer name, the storyline and how far the shift is,
load, network traffic, date and time. The clock is right at normal speed. The load
is made up, but it follows the work: a build makes the processor busy, a download
the network. Commands on another server do not.

In a narrow window the least important parts disappear, and in a very small one
the whole line. Turn it off with `--no-status`, or choose the parts and the colour
in the menu.

## Make it yours

The [menu](#the-menu) covers all of this. If you prefer a text editor, create a
configuration file:

```bash
nightshift --init-config
```

This writes `~/.config/nightshift/nightshift.conf`, with your user name, computer
name, processor, network interface and Fedora release already filled in. It never
overwrites a file that is there. Open it in any editor and remove the `#` in front
of the lines you want to use. Everything is optional.

> What you fill in shows up on your screen. Do not put real passwords or anything
> confidential in it.

A small example:

```ini
[operator]
user = sam
host = thinkpad

[client]
organizations = Acme Shipping, Blue Harbor Foods

[people]
names =
    Alex Morgan
    Robin Clarke

[personal]
projects = my-website, photo-sorter
todo =
    renew parking permit

[shift]
hours = 6
lock = yes
```

Lists go on one line with commas, or one item per line, indented.

| Section | Setting | What it is |
| --- | --- | --- |
| `[operator]` | `user`, `host` | names in the prompt |
| | `prompt` | `fedora`, `classic`, or your own with `{user}` `{host}` `{cwd}` `{dir}` |
| | `cpu`, `interface` | your processor and network interface |
| | `lan_ip`, `vpn_ip` | your addresses in the show |
| | `fedora_release` | a number, used in package names |
| `[client]` | `organizations` | the companies the work is about |
| | `domain_suffix` | for example `.internal` |
| | `networks` | networks with a `/24`, for example `10.20.30.0/24` |
| `[people]` | `names` | colleagues and users, first and last name |
| `[personal]` | `projects`, `servers` | your own projects and servers |
| | `todo` | your to-do list, shown at the start of a shift, one per line |
| | `thoughts` | things you would mutter, one per line |
| `[shift]` | `hours`, `speed` | same as the options |
| | `stories`, `skip` | only these storylines or groups, or all but these; what you name in `stories` plays, whatever `funny` and `ai` say, unless one of them is `only` |
| | `funny` | the funny storylines: `no` (default), `yes` or `only` |
| | `ai` | the storylines about AI: `yes` (default), `no` or `only` |
| | `breaks` | `no` leaves out the quiet moments |
| | `windows` | `no` never opens a second terminal window |
| | `lock` | `yes` is the same as `--lock` |
| `[status]` | `show` | `no` hides the status line |
| | `items` | any of `host` `task` `cpu` `temp` `memory` `load` `network` `uptime` `date` `time` |
| | `color` | `plain`, `inverse`, `green` or `blue` |
| `[variables]` | any name | your own values for your own storylines |

Check it after a change. Typing errors are reported with the setting they are in:

```bash
nightshift --check-config
```

## The storylines

They play in random order, and which ones come is not shown in advance. With
`--story` you decide: they play in the order in which you name them. You can use
the name of a group instead of a storyline, for example `--story network`.

There are 100: 89 that play by default and 11 funny ones that you switch on
yourself. One night of 8 hours takes about 30, and if you leave it running the next
night continues with the rest, so nothing repeats before all of them came by. Times are at
normal speed.

### Tests with permission: `testing`

| Name | What happens | Time |
| --- | --- | --- |
| `android` | An Android app with a forgotten debug screen and a fixed key | 10 min |
| `camera` | A cheap network camera in the lab, before it goes on the wall | 13 min |
| `cluster` | Read-only review of a Kubernetes cluster | 6 min |
| `container` | A private key that was deleted from a container image, but not really | 10 min |
| `firmware` | Unpacking router firmware, reading disassembly, running its web server in an emulator | 8 min |
| `fuzzing` | Fuzzing a C parser until it crashes, then writing and testing the fix | 7 min |
| `graphql` | An API that answers more than was asked | 10 min |
| `passwords` | An approved check on weak passwords | 8 min |
| `pentest` | Network scan, a leaked `.git` directory, root on a web server, a cracked service password, domain admin, and the report | 17 min |
| `segment` | Can a visitor reach the servers, yes or no | 9 min |
| `shop` | Buying a bicycle for one cent, in the test shop | 15 min |
| `sso` | Logging in as somebody else, by typing another address | 16 min |
| `subdomain` | Looking for DNS names that point to nothing | 12 min |
| `upload` | How much a form for profile pictures really accepts | 12 min |
| `webapi` | A web API where one route forgets to check the owner | 12 min |

### Attacks, and stopping them: `defense`

| Name | What happens | Time |
| --- | --- | --- |
| `aws` | A quiet account review that turns into an incident | 13 min |
| `canary` | A fake password that somebody tried to use | 11 min |
| `ddos` | Keeping a web shop up during a flood of searches | 13 min |
| `extension` | A browser extension that was sold, and what the new owner added | 15 min |
| `honeypot` | What visitors typed on a fake server, and one who was not a script | 8 min |
| `incident` | A web server at full load: the fake kernel thread, how it got in, saving evidence | 7 min |
| `npm` | Two releases of a package, and what the new one sends home | 10 min |
| `oauth` | An app that reads the mail, with permission | 13 min |
| `persist` | A cleaned server where the visitor returns every night | 11 min |
| `phishing` | A phishing mail, from the headers to the reply to a colleague | 9 min |
| `pipeline` | Who could have changed our releases, and closing that door | 14 min |
| `ransom` | Files with a strange name: stopping it, then getting everything back | 14 min |
| `secrets` | Old keys in git history, and which ones still work | 12 min |
| `skimmer` | A script on the payment page that copies along | 12 min |
| `sshflood` | Thousands of guesses a day, and one that was right | 10 min |
| `webshell` | A strange file between the pictures of a website | 12 min |

### Finding out what happened: `forensics`

| Name | What happens | Time |
| --- | --- | --- |
| `capture` | A workstation that calls the same address every minute: tshark, Zeek and a list of indicators | 6 min |
| `database` | Who exported the whole customers table, and why | 9 min |
| `deleted` | A folder that disappeared, and the question who did it | 9 min |
| `disk` | Recovering deleted files from a laptop image and building a timeline | 10 min |
| `dnstunnel` | Files leaving the building through DNS queries | 11 min |
| `leaver` | What went along with an employee who left | 12 min |
| `macro` | A Word document, taken apart without opening it | 12 min |
| `memory` | A Windows memory image in Volatility, from an attachment to injected code | 5 min |
| `pdf` | Two versions of one contract, and only one is right | 9 min |
| `photo` | Is this picture of the damage really from yesterday | 9 min |
| `rootkit` | Half the processor in use and no process that uses it | 12 min |
| `router` | A home router that sends people to the wrong bank | 13 min |
| `usbstick` | A USB stick from the car park, opened the careful way | 16 min |
| `winlogs` | An intruder's hour in Windows event logs | 13 min |

### Networks and radio: `network`

| Name | What happens | Time |
| --- | --- | --- |
| `arp` | A printer and a server that share one address | 13 min |
| `bgp` | Traffic that takes a detour through somebody else's network | 14 min |
| `certchain` | A certificate that is fine everywhere, except where it is not | 13 min |
| `dhcp` | Computers that get an address from a stranger | 13 min |
| `dnssec` | A domain that half of the world cannot find | 12 min |
| `ipv6` | Every website waits a moment, for no reason | 11 min |
| `loop` | One cable under a desk takes down a whole office | 12 min |
| `mailauth` | Why our own invoices land in the spam folder | 13 min |
| `plant` | Listening in on a factory network without touching anything | 12 min |
| `radio` | Wireless sensors around a server room | 14 min |
| `voip` | Phone calls that break up every day at the same time | 11 min |
| `vpn` | A VPN that works, except for everything that is big | 12 min |
| `wifi` | An access point with our name that is not ours | 15 min |

### Keeping servers running: `systems`

| Name | What happens | Time |
| --- | --- | --- |
| `boot` | A server that stays in the emergency shell after an update | 11 min |
| `btrfs` | A disk that returns the wrong data, without an error | 17 min |
| `clock` | Nobody can log in, because of seven minutes | 13 min |
| `diskfull` | A full disk on which no large file can be found | 12 min |
| `drift` | What runs in the cloud, compared with what the code says | 20 min |
| `hang` | A program that waits for five hours and says nothing | 9 min |
| `mailqueue` | Two automatic replies that found each other | 15 min |
| `panic` | A server that restarts at night and says nothing about it | 12 min |
| `patching` | An urgent library update over all servers | 13 min |
| `raid` | Replacing a dying disk in a storage server | 8 min |
| `restore` | Putting a backup back on an empty machine, with only the manual | 17 min |
| `selinux` | Three SELinux denials, solved without turning it off | 9 min |
| `slowquery` | A page that takes nine seconds, and the index that was missing | 11 min |
| `sshcert` | Hundreds of old SSH keys replaced by certificates | 14 min |
| `tls` | An expired certificate, and the next one that would have | 12 min |
| `upgrade` | Moving a database four versions ahead, in one night | 19 min |

### Programs and puzzles: `code`

| Name | What happens | Time |
| --- | --- | --- |
| `bisect` | Four hundred commits, one of them broke large uploads | 11 min |
| `coredump` | One crash in half a year: reading what is left of it | 14 min |
| `crackme` | Reversing a small program and writing a key generator | 7 min |
| `floppy` | A floppy from an attic, in a file format that nobody remembers | 14 min |
| `leak` | A service that is killed every four days, and the bytes it forgets | 13 min |
| `puzzles` | Two crypto puzzles in the Python prompt | 6 min |
| `race` | A test that fails once in five hundred times, and is right | 14 min |
| `satellite` | Waiting for a weather satellite and drawing its picture in the terminal | 18 min |

In `puzzles` the maths is real: you can copy the numbers and factor the key
yourself. The key that `crackme` shows really belongs to the name.

### Artificial intelligence: `ai`

These play along with the rest. Leave them out with `--ai no`, or play nothing else
with `--ai only`.

| Name | What happens | Time |
| --- | --- | --- |
| `agent` | An AI that repaired the software in its own way | 13 min |
| `chatbot` | A chatbot that can be talked into anything | 14 min |
| `injection` | A mail that is not meant for the reader, but for the AI | 11 min |
| `modelfile` | A downloaded AI model that does more than calculate | 14 min |
| `ragleak` | An internal AI search that knows the salaries | 14 min |
| `voiceclone` | A phone call from somebody who did not call | 13 min |
| `weirdmodel` | An AI that suddenly gives strange answers | 20 min |

### Not entirely serious: `funny`

These are **off by default**, because nobody believes the screen any more after a
coffee machine with feelings. Add them with `--funny`, or play nothing else with
`--funny only`.

| Name | What happens | Time |
| --- | --- | --- |
| `coffee` | The coffee machine is online, and it has an opinion | 10 min |
| `dog` | An account that belongs to somebody who does not exist, on two legs at least | 9 min |
| `duck` | Explaining a bug to a rubber duck that has seen it all | 10 min |
| `fridge` | A smart fridge that sends far too much mail | 9 min |
| `goldfish` | The best trader of the company lives in a bowl | 13 min |
| `haunted` | A printer that prints messages at night | 12 min |
| `keyboardcat` | Somebody typed very strange commands on a server | 12 min |
| `microwave` | A mysterious radio signal, every day around noon | 12 min |
| `standup` | A video meeting that is still going on, and who is in it | 11 min |
| `vacuum` | A device that walks through the building at night | 12 min |
| `vimexit` | A colleague who has been in vim for months and does not dare to ask | 10 min |

Commands that print nothing did find nothing, just as on a real system.

## Write your own storyline

A storyline is a text file that ends in `.story`. Put it in
`~/.config/nightshift/stories/` and it plays along with the others. For example
`printer.story`:

```
%about a printer that prints by itself
%let jobs = int 40 90
%log printer on the second floor, @{Org}
$ ssh print01.@{dom} lpstat -o | wc -l
%wait 1 2
@{jobs}
%thought who prints @{jobs} pages at night
%think 3 8
$ ssh print01.@{dom} lpstat -o | tail -2
laser-2    @{u3}    20480   @{now %a %b %e %H:%M:%S %Y}
laser-2    @{u3}    20480   @{now %a %b %e %H:%M:%S %Y}
%notes
@{p3} left a test script running. told them
%end
%shownotes
```

A line that starts with `$ ` is typed as a command. Lines without a mark are
output. Lines that start with `%` control the show, and `%%` is a comment. Put a
`\` in front of output that starts with one of those marks.

| Line | What it does |
| --- | --- |
| `%about text` | description for `--list`, required |
| `%group text` | group in the list and the menu; without it, `own` |
| `%let name = ...` | keep a value, used as `@{name}` |
| `%wait 1 2` | the command takes 1 to 2 seconds |
| `%think 3 8` | wait 3 to 8 seconds before the next command |
| `%pace 0.5` | half a second between the next lines of output |
| `%rep 5 0.2 text` | the same line 5 times with new values, `@{i}` counts |
| `%thought text` | type a comment |
| `%log text` | start `notes.md` with this title |
| `%notes` ... `%end` | add lines to `notes.md` |
| `%shownotes` | show `notes.md` |
| `%vim file` ... `%end` | write a file in vim |
| `%less name` ... `%end` | read a text in less |
| `%maybe 0.5` ... `%end` | play this part half of the time |
| `%cd dir` | the directory in the prompt |
| `%prompt text` | another prompt, for example on a server; empty for your own |

Useful values: `@{me}` `@{host}` `@{Org}` `@{org}` `@{dom}` `@{net}` `@{project}`
`@{server}`, `@{p1}` to `@{p9}` for people and `@{u1}` to `@{u9}` for their user
names. Made up on the spot: `@{int 1 99}` `@{hex 8}` `@{b64 20}` `@{ip}` `@{ext}`
`@{mac}` `@{uuid}` `@{pick a;b;c}`. Time: `@{now %H:%M}` and
`@{ago 3d %Y-%m-%d}`. Colour: `@{red text}`, also green, yellow, blue and bold. For
text with braces in it: `@{red}{"a": 1}@{off}`.
What you put under `[variables]` in the configuration works the same way.

The files in [`stories/`](stories) are good examples. Check and try yours:

```bash
nightshift --check-config
```

```bash
nightshift --story printer
```

## Start it automatically

### tmux

This works in any terminal and shell. Add to `~/.tmux.conf`:

```
set -g lock-after-time 300
set -g lock-command "~/nightshift/nightshift"
```

Then reload the configuration:

```bash
tmux source-file ~/.tmux.conf
```

It starts after 300 seconds without activity in the session. To start it by hand,
press the tmux prefix (Ctrl-b), type `:lock-session` and press Enter.

### zsh

Add to `~/.zshrc`:

```
TMOUT=300
TRAPALRM() { ~/nightshift/nightshift; zle && zle reset-prompt }
```

It starts after 300 seconds at an idle prompt, not while a program is running.

### bash

Bash has no safe hook for this: its own `TMOUT` closes the shell. Use tmux.

## Tips for a convincing look

- Use full screen (F11 in most terminals) and a normal font size.
- Leave your usual colour theme on. A black and green one gives it away.
- On a second monitor, `--speed 0.8` draws less attention.
- Your desktop will still blank the screen. On GNOME you can prevent that while
  it runs:

  ```bash
  gnome-session-inhibit --inhibit idle ~/nightshift/nightshift
  ```

- On a text console (Ctrl-Alt-F3), turn off blanking first. `setterm --blank 10`
  turns it back on, after 10 minutes.

  ```bash
  setterm --blank 0
  ```

## Troubleshooting

**`Permission denied`** - the file lost its executable bit. Restore it:

```bash
chmod +x ~/nightshift/nightshift
```

**`python3: No such file or directory`** - install Python 3, see
[Requirements](#requirements).

**`nightshift: needs a terminal`** - input or output is redirected, for example
through a pipe or from cron. Start it in a terminal window.

**Lines wrap in ugly places** - make the window wider or the font smaller.

**Boxes or question marks instead of lines and arrows** - your locale is not
UTF-8. Check with `locale`; `LANG` should end in `UTF-8`.

**It quits right away** - something sent a key press. Any input counts, also a
paste or a key that is still held down. Use `--lock` to ignore those.

**`the menu cannot be shown in this terminal`** - the variable `TERM` is wrong or
missing. In a normal terminal window it is fine.

**The time in the status line is ahead or behind** - that is what `--speed` does.

**No key stops it** - the lock is on. Press Ctrl-C.

**`unknown setting` or `unknown section`** - a typing error in the configuration
file. The message says where, and often what you may have meant.

**`No module named 'nsapp'`** - the `nightshift` file was copied without the rest.
Make a link instead, see [Install](#install).

**The terminal looks odd after the program was killed with `kill -9`** - type
`reset` and press Enter, even if you cannot see what you type.

## Is it safe?

Yes. It is a Python program that only prints text. It never runs the commands you
see and makes no network connections. It reads its own storylines, your
configuration, and a few system details such as the processor name. It writes only
when you use `--init-config` or save in the menu, and only your configuration file. The password prompts are part of the show: do not
type your own.

Host names, people, companies, passwords, hashes and keys are random. Addresses
come from private ranges and from ranges reserved for documentation. The few CVE
numbers in `cluster` are real, public advisories.

Two warnings:

- **It is not a screen lock**, also not with `--lock`. Anyone can stop it and use
  your session. Lock your desktop when you walk away.
- **It looks real.** Think twice before running it at work, on a train or in an
  airport. Someone may take it seriously.

## Update and uninstall

Update:

```bash
git -C ~/nightshift pull
```

To uninstall, remove the lines you added to `~/.tmux.conf` or `~/.zshrc`, and
then:

```bash
rm -r ~/nightshift ~/.local/bin/nightshift
```

Your configuration and own storylines are in `~/.config/nightshift`. Remove that
directory too if you do not need them any more.
