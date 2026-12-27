# nightshift

A text-only "hacking" screensaver for the Linux terminal that tries to look like
the real thing: one shell, someone typing at a human pace, and tool output whose
addresses, credentials and timings add up.

Three storylines alternate, with new made-up details every round:

- a pentest, from network scan to web server to Windows domain
- picking apart router firmware
- tracing a beacon in a packet capture

Everything is fake. The script runs no commands, opens no network connections
and reads or writes no files.

## Usage

Needs Python 3 and nothing else. Any key quits and restores your terminal.

```bash
./nightshift
```

| Option | Effect |
| --- | --- |
| `--speed 1.5` | run faster or slower |
| `--user`, `--host` | name shown in the prompt (default: your own) |
| `--classic` | old-style `[user@host dir]$` prompt |
| `--seed 42` | fixed random seed |

Best in a window at least 120 columns wide.

## Start automatically in tmux

Add to `~/.tmux.conf`, with the path to your copy. This does not lock your screen.

```
set -g lock-after-time 300
set -g lock-command "python3 ~/nightshift/nightshift"
```
