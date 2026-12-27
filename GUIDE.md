# User guide for Linux

- [Requirements](#requirements)
- [Install](#install)
- [Run and quit](#run-and-quit)
- [Options](#options)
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

One shift takes about 8 hours. It begins with a to-do list and ends with a
handover, and then the next shift starts. In between the storylines the screen
shows long jobs such as a log, a build or a backup, or nothing for a few minutes.
A blinking cursor is not a crash. For a shorter shift:

```bash
nightshift --hours 2
```

## Options

| Option | What it does |
| --- | --- |
| `--list` | list the storylines with their length and exit |
| `--story NAME` | play only this storyline; repeat it to pick several |
| `--hours N` | length of one shift, from 0.5 to 24 (default 8) |
| `--lock` | ignore the keyboard, only Ctrl-C quits |
| `--speed N` | speed factor: `2` is twice as fast, `0.7` is calmer |
| `--user NAME` | user name in the prompt (default: yours) |
| `--host NAME` | host name in the prompt (default: this computer's) |
| `--classic` | old-style prompt, `[user@host dir]$` |
| `--seed N` | fixed random seed, for the same names and choices again |
| `--init-config` | create a configuration file to fill in |
| `--check-config` | check the configuration and your own storylines |
| `--config FILE` | use another configuration file |
| `--no-config` | ignore the configuration file |
| `--help` | show a short summary |

Examples:

```bash
nightshift --story incident --story memory
```

```bash
nightshift --user sam --host fedora --speed 1.3
```

Options win over the configuration file. By default your real user and host name
are on screen. Use `--user` and `--host` if you are going to record or stream it.

## Make it yours

Create a configuration file:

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
| | `todo` | extra lines on the to-do list, one per line |
| | `thoughts` | things you would mutter, one per line |
| `[shift]` | `hours`, `speed` | same as the options |
| | `stories`, `skip` | only these storylines, or all but these |
| | `breaks` | `no` leaves out the quiet moments |
| | `lock` | `yes` is the same as `--lock` |
| `[variables]` | any name | your own values for your own storylines |

Check it after a change. Typing errors are reported with the setting they are in:

```bash
nightshift --check-config
```

## The storylines

They play in random order, and all of them come by once per shift of 8 hours. A
shorter shift takes a selection. Times are at normal speed.

| Name | What happens | Time |
| --- | --- | --- |
| `pentest` | Network scan, a leaked `.git` directory, root on a web server, a cracked service password, domain admin, and the report | 16 min |
| `firmware` | Unpacking router firmware, reading disassembly, running its web server in an emulator | 8 min |
| `capture` | A workstation that calls the same address every minute: tshark, Zeek and a list of indicators | 6 min |
| `incident` | A web server at full load: the fake kernel thread, how it got in, saving evidence | 7 min |
| `fuzzing` | Fuzzing a C parser until it crashes, then writing and testing the fix | 7 min |
| `cluster` | Read-only review of a Kubernetes cluster | 6 min |
| `memory` | A Windows memory image in Volatility, from an attachment to injected code | 5 min |
| `puzzles` | Two crypto puzzles in the Python prompt | 6 min |
| `android` | An Android app with a forgotten debug screen and a fixed key | 10 min |
| `aws` | A quiet account review that turns into an incident | 13 min |
| `container` | A private key that was deleted from a container image, but not really | 10 min |
| `crackme` | Reversing a small program and writing a key generator | 7 min |
| `database` | Who exported the whole customers table, and why | 9 min |
| `ddos` | Keeping a web shop up during a flood of searches | 13 min |
| `disk` | Recovering deleted files from a laptop image and building a timeline | 11 min |
| `dnstunnel` | Files leaving the building through DNS queries | 11 min |
| `honeypot` | What visitors typed on a fake server, and one who was not a script | 8 min |
| `npm` | Two releases of a package, and what the new one sends home | 10 min |
| `passwords` | An approved check on weak passwords | 8 min |
| `patching` | An urgent library update over all servers | 13 min |
| `phishing` | A phishing mail, from the headers to the reply to a colleague | 9 min |
| `plant` | Listening in on a factory network without touching anything | 12 min |
| `radio` | Wireless sensors around a server room | 15 min |
| `raid` | Replacing a dying disk in a storage server | 8 min |
| `rootkit` | Half the processor in use and no process that uses it | 12 min |
| `secrets` | Old keys in git history, and which ones still work | 12 min |
| `selinux` | Three SELinux denials, solved without turning it off | 9 min |
| `tls` | An expired certificate, and the next one that would have | 12 min |
| `webapi` | A web API where one route forgets to check the owner | 12 min |
| `winlogs` | An intruder's hour in Windows event logs | 13 min |

In `puzzles` the maths is real: you can copy the numbers and factor the key
yourself. The key that `crackme` shows really belongs to the name.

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
`@{ago 3d %Y-%m-%d}`. Colour: `@{red text}`, also green, yellow, blue and bold.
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
when you use `--init-config`. The password prompts are part of the show: do not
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
