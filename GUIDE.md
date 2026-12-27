# User guide for Linux

- [Requirements](#requirements)
- [Install](#install)
- [Run and quit](#run-and-quit)
- [Options](#options)
- [The storylines](#the-storylines)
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

Mind the pauses. The "person" reads output, thinks, waits for scans and takes a
break of up to a minute between storylines. A blinking cursor is not a crash.

## Options

| Option | What it does |
| --- | --- |
| `--list` | list the storylines and exit |
| `--story NAME` | play only this storyline; repeat it to pick several |
| `--speed N` | speed factor: `2` is twice as fast, `0.7` is calmer |
| `--user NAME` | user name in the prompt (default: yours) |
| `--host NAME` | host name in the prompt (default: this computer's) |
| `--classic` | old-style prompt, `[user@host dir]$` |
| `--seed N` | fixed random seed, for the same names and choices again |
| `--help` | show a short summary |

Examples:

```bash
nightshift --story incident --story memory
```

```bash
nightshift --user sam --host fedora --speed 1.3
```

By default your real user and host name are on screen. Use `--user` and `--host`
if you are going to record or stream it.

## The storylines

They play in random order, and all of them come by before one repeats. Times are
at normal speed.

| Name | What happens | Time |
| --- | --- | --- |
| `pentest` | Network scan, a leaked `.git` directory, root on a web server, file shares, a cracked service password, domain admin, and the start of a report | 15 min |
| `firmware` | Unpacking router firmware, reading disassembly, getting its web server to run in an emulator, confirming a bug | 8 min |
| `capture` | A workstation that calls the same address every minute: tshark, Zeek and a list of indicators | 6 min |
| `incident` | A web server at full load: finding the fake kernel thread, tracing how it got in, saving evidence | 7 min |
| `fuzzing` | Fuzzing a C parser until AddressSanitizer reports a crash, then writing and testing the fix | 7 min |
| `cluster` | Read-only review of a Kubernetes cluster: privileged pods, role bindings, an image scan | 5 min |
| `memory` | A Windows memory image in Volatility: from an e-mail attachment to injected code and a YARA rule | 5 min |
| `puzzles` | Two crypto puzzles in the Python prompt | 6 min |

In `puzzles` the maths is real. The numbers on screen are generated on the spot,
and you can copy them and factor the key yourself.

Commands that print nothing did find nothing, just as on a real system.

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
paste or a key that is still held down.

**The terminal looks odd after the program was killed with `kill -9`** - type
`reset` and press Enter, even if you cannot see what you type.

## Is it safe?

Yes. It is one Python file that only prints text. It never runs the commands you
see, makes no network connections and reads or writes no files. The password
prompts are part of the show: do not type your own, a key press just quits.

Host names, people, companies, passwords, hashes and keys are random. Addresses
come from private ranges and from ranges reserved for documentation. The few CVE
numbers in `cluster` are real, public advisories.

Two warnings:

- **It is not a screen lock.** Anyone can press a key and use your session. Lock
  your desktop when you walk away.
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
