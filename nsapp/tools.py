"""The programs that fill the screen: btop, htop, iftop, mc, ncdu and tig.

They show the same made-up computer as the status line, and one made-up home
directory. Nothing is read from the real one.
"""
import os
import time

from .engine import R, hx
from .screen import Screen, fits
from .status import Status

CORES = 16
GIB = 2 ** 30
TOTAL = 27.2 * GIB
PROCS = [       # command, who, share of the load, memory in MB, threads
    ("/usr/lib64/firefox/firefox", 1, 9, 912, 141), ("/usr/bin/gnome-shell", 1, 8, 402, 36), ("nvim notes.md", 1, 1, 38, 2),
    ("/usr/lib64/firefox/firefox -contentproc -isForBrowser", 1, 6, 388, 29), ("/usr/libexec/gnome-terminal-server", 1, 4, 71, 7),
    ("/usr/bin/Xwayland :0 -rootless -noreset", 1, 2, 96, 13), ("/usr/bin/pipewire", 1, 1.5, 19, 3), ("/usr/bin/wireplumber", 1, .6, 24, 6),
    ("/usr/libexec/tracker-miner-fs-3", 1, .4, 44, 7), ("podman run --rm -p 5432:5432 postgres:17", 1, .5, 46, 15),
    ("postgres: checkpointer", 1, .8, 31, 1), ("postgres: background writer", 1, .3, 14, 1), ("tmux: server", 1, .4, 9, 1),
    ("/usr/bin/bash", 1, .1, 6, 1), ("ssh-agent -D -a /run/user/1000/ssh-agent.socket", 1, .1, 5, 1),
    ("/usr/lib/systemd/systemd --switched-root --system", 0, .5, 21, 1), ("/usr/lib/systemd/systemd-journald", 0, .7, 58, 1),
    ("/usr/lib/systemd/systemd-udevd", 0, .1, 13, 1), ("/usr/bin/NetworkManager --no-daemon", 0, .4, 23, 4),
    ("/usr/sbin/wpa_supplicant -c /etc/wpa_supplicant.conf -u -s", 0, .2, 11, 1), ("/usr/bin/dockerd --host=fd://", 0, .7, 92, 24),
    ("/usr/sbin/chronyd -F 2", 0, .1, 4, 1), ("/usr/lib/polkit-1/polkitd --no-debug", 0, .1, 12, 4), ("/usr/sbin/auditd", 0, .2, 5, 2),
    ("/usr/bin/python3 -Es /usr/sbin/firewalld --nofork --nopid", 0, .1, 49, 2), ("/usr/libexec/packagekitd", 0, .3, 84, 4),
    ("[kworker/u64:3-events_unbound]", 0, .9, 0, 1), ("[kworker/3:1H-kblockd]", 0, .4, 0, 1), ("[irq/98-iwlwifi]", 0, .7, 0, 1),
    ("[rcu_preempt]", 0, .5, 0, 1), ("[ksoftirqd/2]", 0, .2, 0, 1), ("[migration/0]", 0, .1, 0, 1)]


class Machine:
    """Processes and their load, in line with the status line."""

    def __init__(self, sh, me):
        self.sh, conf = sh, sh.conf
        self.own = None if sh.t.bar else Status(conf, sh.t.t)
        pids = sorted(R.sample(range(2, 900), len(PROCS)))
        users = sorted(R.sample(range(2000, 60000), len(PROCS)))
        self.procs = [dict(pid=users[i] if own else 1 if "switched-root" in cmd else pids[i], cmd=cmd, user=conf.user if own else "root",
                           share=share, mem=mem * R.uniform(.9, 1.1), thr=thr, secs=share * R.uniform(200, 900), cpu=0.0)
                      for i, (cmd, own, share, mem, thr) in enumerate(PROCS)]
        self.procs.append(dict(pid=max(users) + R.randint(20, 900), cmd=me, user=conf.user, share=2, mem=9, thr=2, secs=0, cpu=0.0))
        self.cores = [4.0] * CORES
        self.step(2)

    @property
    def vit(self):
        return self.sh.t.bar or self.own

    def step(self, secs):
        if self.own:
            self.own.step(self.sh.t.t, (False, False))
        v = self.vit
        for p in self.procs:
            p["w"] = p["share"] * R.lognormvariate(0, .7)
        total = sum(p["w"] for p in self.procs)
        for p in self.procs:
            p["cpu"] = v.cpu * .9 * p["w"] / total
            p["secs"] += p["cpu"] / 100 * CORES * secs
        self.cores = [min(100, max(0, v.cpu * R.lognormvariate(-.25, .7))) for _ in self.cores]

    def order(self, by="cpu"):
        return sorted(self.procs, key=lambda p: -p[by])


# -- btop ---------------------------------------------------------------------

UP = ((0, 0x40, 0x44, 0x46, 0x47), (0, 0x80, 0xa0, 0xb0, 0xb8))
DOWN = ((0, 0x01, 0x03, 0x07, 0x47), (0, 0x08, 0x18, 0x38, 0xb8))
LOAD = ["38;5;114", "38;5;150", "38;5;185", "38;5;179", "38;5;167"]
DOWNC = ["38;5;61", "38;5;98", "38;5;141"]
UPC = ["38;5;96", "38;5;133", "38;5;176"]
MEMC = ["38;5;65", "38;5;107", "38;5;149"]
DIM, FG, TITLE, HOT = "38;5;240", "38;5;251", "1;38;5;255", "38;5;131"


def shade(colors, part):
    return colors[min(len(colors) - 1, int(max(0, part) * len(colors)))]


def graph(s, y, x, h, w, values, colors, up=True):
    """Two samples and four steps per character, as btop does."""
    plain = os.environ.get("TERM") == "linux"           # its font has no braille
    vals = [0] * max(0, 2 * w - len(values)) + list(values[-2 * w:])
    for i in range(w):
        a, b = (max(1, round(min(1, v) * h * 4)) for v in vals[2 * i:2 * i + 2])
        for r in range(h):
            l, m = (max(0, min(4, v - r * 4)) for v in (a, b))
            if l or m:
                ch = " ░▒▓█"[max(l, m)] if plain else chr(0x2800 + (UP if up else DOWN)[0][l] + (UP if up else DOWN)[1][m])
                s.put(y + h - 1 - r if up else y + r, x + i, ch, shade(colors, r / h))


def box(s, y, x, h, w, style, titles=(), right=(), corners="╭╮╰╯"):
    s.put(y, x, corners[0] + "─" * (w - 2) + corners[1], style)
    s.put(y + h - 1, x, corners[2] + "─" * (w - 2) + corners[3], style)
    for r in range(y + 1, y + h - 1):
        s.put(r, x, "│", style)
        s.put(r, x + w - 1, "│", style)
    at = x + 2
    for num, t in titles:
        s.put(y, at, "┐" + num + t + "┌", style)
        s.put(y, at + 1, num, HOT)
        s.put(y, at + 1 + len(num), t, TITLE)
        at += len(num + t) + 2
    at = x + w - 2
    for t in right:
        at -= len(t) + 2
        s.put(y, at, "┐" + t + "┌", style)
        s.put(y, at + 1, t, TITLE)


def human(b, unit="iB"):
    for u in "KMG":
        b /= 1024
        if b < 1000 or u == "G":
            return f"{b:.{0 if b >= 100 else 1 if b >= 10 else 2}f} {u}{unit}"


class Btop:
    def __init__(self, sh):
        self.sh, self.m = sh, Machine(sh, "btop")
        v = self.m.vit
        self.cpu, self.down, self.up = [], [], []
        c, d, u = v.cpu, v.down, v.up
        for _ in range(500):            # as if it kept a history
            c += (R.uniform(1, 11) - c) * .4
            self.cpu.append((c + (R.uniform(10, 40) if R.random() < .03 else 0)) / 100)
            self.down.append(R.expovariate(1 / 6e3))
            self.up.append(R.expovariate(1 / 3e3))
        self.got, self.sent = R.uniform(2, 30) * GIB, R.uniform(.2, 3) * GIB
        self.sel, self.disk = None, R.uniform(.35, .85)

    def step(self, secs):
        self.m.step(secs)
        v = self.m.vit
        self.cpu.append(v.cpu / 100)
        self.down.append(v.down)
        self.up.append(v.up)
        for x in (self.cpu, self.down, self.up):
            del x[0]
        self.got += v.down * secs
        self.sent += v.up * secs

    def draw(self, s):
        W, H = max(80, s.cols), max(20, s.rows)
        v, T = self.m.vit, self.sh.t
        if s.cols < 80:
            return self.small(s, max(44, s.cols), H, v)
        ch = max(9, H * 32 // 100)
        left = W * 45 // 100
        mh = max(6, round((H - ch) * .6))
        self.top(s, W, ch, v, T)
        self.memory(s, ch, mh, left, v)
        self.net(s, ch + mh, H - ch - mh, left, v)
        self.table(s, ch, left, H - ch, W - left)

    def small(self, s, W, H, v):
        """Only cpu, memory and processes, for a narrow window."""
        ch = max(8, H * 3 // 10)
        green = "38;5;65"
        box(s, 0, 0, ch, W, green, (("¹", "cpu"), ("", "menu")), (self.sh.t.fmt("%H:%M:%S"),))
        up = (ch - 3) // 2
        graph(s, 1, 1, ch - 3 - up, W - 2, self.cpu, LOAD)
        graph(s, 1 + ch - 3 - up, 1, up, W - 2, [x * .7 for x in self.cpu], LOAD, False)
        s.put(ch - 2, 2, f"{v.cpu:>3.0f}%  {v.temp:.0f}°C", shade(LOAD, v.cpu / 100))
        avg = "  ".join(f"{q:.2f}" for q in v.load)
        s.put(ch - 2, W - 2 - len(avg), avg, FG)
        box(s, ch, 0, 5, W, "38;5;101", (("²", "mem"),))
        used, n = v.mem / 100, W - 26
        for y, name, part, size, col in ((ch + 1, "Used", used, TOTAL * used, LOAD), (ch + 2, "Cached", min(.95 - used, .43), TOTAL * min(.95 - used, .43), DOWNC),
                                         (ch + 3, "Disk", self.disk, 475 * GIB * self.disk, LOAD)):
            s.put(y, 2, name, TITLE)
            for i in range(n):
                s.put(y, 10 + i, "■", shade(col, i / n) if i < part * n else DIM)
            t = human(size)
            s.put(y, W - 2 - len(t), t, FG)
        self.table(s, ch + 5, 0, H - ch - 5, W)

    def top(self, s, W, ch, v, T):
        green = "38;5;65"
        box(s, 0, 0, ch, W, green, (("¹", "cpu"), ("", "menu"), ("", "preset *")), ("- 2000ms +",))
        s.put(0, W // 2 - 5, "┐" + T.fmt("%H:%M:%S") + "┌", green)
        s.put(0, W // 2 - 4, T.fmt("%H:%M:%S"), TITLE)
        lines = max(1, ch - 6)
        across = -(-CORES // lines)
        cell = 15 if across * 15 + 3 <= W * .48 else 10     # without the small graphs when it is tight
        bw = max(42, across * cell + 3)
        gw = W - 2 - bw
        up = (ch - 2) // 2
        graph(s, 1, 1, ch - 2 - up, gw, self.cpu, LOAD)
        graph(s, 1 + ch - 2 - up, 1, up, gw, [x * .7 for x in self.cpu], LOAD, False)
        secs = int(v.t - v.boot)
        s.put(ch - 2, 2, f"up {secs // 86400}d {secs // 3600 % 24:02d}:{secs // 60 % 60:02d}:{secs % 60:02d}", DIM)
        x = W - 1 - bw
        name = " ".join(p for p in self.sh.conf.cpu.replace("(R)", "").replace("(TM)", "").split() if p not in ("AMD", "Intel", "CPU", "with", "Radeon", "Graphics"))
        box(s, 1, x, ch - 2, bw, DIM, (("", name[:bw - 16]),), (f"{1.4 + v.cpu * .03:.1f} GHz",))
        n = bw - 20
        for i in range(n):
            s.put(2, x + 6 + i, "■", shade(LOAD, i / n) if i < v.cpu / 100 * n else DIM)
        s.put(2, x + 2, "CPU", TITLE)
        s.put(2, x + 6 + n, f"{v.cpu:>4.0f}%", FG)
        s.put(2, x + 12 + n, f"{v.temp:>4.0f}°C", shade(LOAD, (v.temp - 35) / 60))
        for i, u in enumerate(self.m.cores):
            y, cx = 3 + i % lines, x + 2 + i // lines * cell
            s.put(y, cx, f"C{i}", FG)
            if cell == 15:
                graph(s, y, cx + 4, 1, 4, [u / 100 * R.uniform(.6, 1.2) for _ in range(8)], [shade(LOAD, u / 100)])
            s.put(y, cx + cell - 7, f"{u:>4.0f}%", FG)
        s.put(ch - 3, x + 2, "Load avg:  " + "  ".join(f"{q:.2f}" for q in v.load), FG)

    def memory(self, s, y, h, w, v):
        olive = "38;5;101"
        box(s, y, 0, h, w, olive, (("²", "mem"),))
        half = w // 2
        s.put(y, half, "┬─┐disks┌", olive)
        s.put(y, half + 3, "disks", TITLE)
        s.put(y, w - 6, "┐io┌", olive)
        s.put(y, w - 5, "io", TITLE)
        for r in range(y + 1, y + h - 1):
            s.put(r, half, "│", olive)
        s.put(y + h - 1, half, "┴", olive)

        def meter(yy, x, ww, label, size, part, colors):
            s.put(yy, x, label, TITLE)
            s.put(yy, x + ww - len(size), size, FG)
            n = ww - 5
            for i in range(n):
                s.put(yy + 1, x + i, "■", shade(colors, i / n) if i < part * n else DIM)
            s.put(yy + 1, x + n, f"{part * 100:>4.0f}%", FG)

        used = v.mem / 100
        s.put(y + 1, 2, "Total:", TITLE)
        s.put(y + 1, half - 1 - len(human(TOTAL)), human(TOTAL), FG)
        cached = min(.95 - used, .43)
        for i, (n, part, col) in enumerate((("Used:", used, LOAD), ("Available:" if half > 23 else "Avail:", 1 - used, MEMC), ("Cached:", cached, DOWNC), ("Free:", 1 - used - cached, MEMC))):
            if 2 + i * 2 + 1 < h - 1:
                meter(y + 2 + i * 2, 2, half - 3, n, human(TOTAL * part), part, col)
        for i, (n, size, part) in enumerate((("root", 475, self.disk), ("boot", .96, .47), ("swap", 8, .0))):
            if 1 + i * 3 + 2 < h - 1:
                s.put(y + 1 + i * 3, half + 2, n, TITLE)
                t = human(size * GIB)
                s.put(y + 1 + i * 3, w - 2 - len(t), t, FG)
                meter(y + 2 + i * 3, half + 2, w - half - 4, "Used:", human(max(2 ** 20, size * part * GIB)), part, LOAD)

    def net(self, s, y, h, w, v):
        blue = "38;5;61"
        iface = self.sh.conf.interface
        box(s, y, 0, h, w, blue, (("³", "net"),), (f"<b {iface} n>"[:w - 24], "auto"))
        bw = 25
        gw = w - 2 - bw
        up = (h - 2) // 2
        n = 2 * gw
        for vals, yy, hh, col, way in ((self.down, y + 1, h - 2 - up, DOWNC, True), (self.up, y + h - 1 - up, up, UPC, False)):
            top = max(10240, max(vals[-n:]))
            graph(s, yy, 1, hh, gw, [q / top for q in vals], col, way)
            s.put(yy if way else y + h - 2, 1, human(top, "").replace(" ", "").split(".")[0].rstrip("KMG") + human(top, "")[-1], DIM)
        x = w - 1 - bw
        box(s, y + 1, x, h - 2, bw, DIM, (("", "download"),))
        s.put(y + h - 2, x + 2, "┘upload└", DIM)
        s.put(y + h - 2, x + 3, "upload", TITLE)
        rows = [(f"▼ {human(v.down)}/s", DOWNC[2]), (f"▼ Total: {human(self.got):>14}", FG), (f"▲ {human(v.up)}/s", UPC[2]), (f"▲ Total: {human(self.sent):>14}", FG)]
        for i, (t, st) in enumerate(rows[:h - 4] if h >= 8 else rows[::2]):
            if i < h - 4:
                s.put(y + 2 + i, x + 1, t[:bw - 2], st)

    def table(self, s, y, x, h, w):
        red = "38;5;95"
        box(s, y, x, h, w, red, (("⁴", "proc"), ("", "filter")), ("< cpu lazy >", "tree", "reverse")[:3 if w > 50 else 1])
        cw = w - 2 - 8 - 13 - 9 - 7 - 12
        uw = 9 if cw >= 0 else 0        # a narrow window has no room for the user, or the command
        cw = max(0, cw if uw else cw + 9)
        cw, pw = (cw, 13) if cw >= 9 else (0, 13 + cw)
        s.put(y + 1, x + 1, f"{'Pid:':>7} {'Program:':<{pw}}{'Command:'[:max(0, cw - 1)]:<{cw}}{'User:'[:uw]:<{uw}}{'MemB':>5}  {'Cpu%':>10}", TITLE)
        for i, p in enumerate(self.m.order()[:h - 3]):
            word = p["cmd"].strip("[]").split()[0]
            prog = (word if p["cmd"][0] == "[" else word.split("/")[-1]).rstrip(":")[:12]
            cmd = "" if p["cmd"][0] == "[" else p["cmd"][:max(0, cw - 1)]
            mem = f"{p['mem']:.0f}M" if p["mem"] >= 10 else f"{p['mem']:.1f}M" if p["mem"] else "0B"
            st = "1;48;5;52;38;5;255" if i == self.sel else f"38;5;{max(240, 253 - i // 2)}"
            row = y + 2 + i
            s.put(row, x + 1, f"{p['pid']:>7} {prog:<{pw}}{cmd:<{cw}}{p['user'][:max(0, uw - 1)]:<{uw}}{mem:>5}  {'':5}{p['cpu']:>5.1f}", st)
            if i != self.sel:
                graph(s, row, x + 1 + 8 + pw + cw + uw + 7, 1, 5, [p["cpu"] / 20 * R.uniform(.5, 1.2) for _ in range(10)], [shade(LOAD, p["cpu"] / 20)])
        n = f"┘{(self.sel or -1) + 1}/{len(self.m.procs) + 288}└"
        for t in ("↑ select ↓", "info ↵", "kill", "signals")[:4 if w > 52 else 2]:
            s.put(y + h - 1, x + 2, "┘" + t + "└", red)
            s.put(y + h - 1, x + 3, t, TITLE)
            x, w = x + len(t) + 2, w - len(t) - 2
        s.put(y + h - 1, x + w - 2 - len(n), n, red)


def live(sh, cmd, view, secs, every):
    """Keep a monitor open, and now and then move the cursor in it."""
    sh.cmd(cmd)
    sh.wait(.2, .5)
    s, end = Screen(sh, view.draw), sh.t.t + secs
    while sh.t.t < end:
        if R.random() < .05:
            for _ in range(R.randint(1, 6)):
                view.sel = 0 if view.sel is None else min(12, view.sel + 1)
                s.key()
        s.wait(every, every)
        view.step(every)
        s.show()
    s.close()


def btop(sh, w=None, secs=None):
    live(sh, "btop", Btop(sh), secs or R.uniform(22, 50), 2)


# -- htop ---------------------------------------------------------------------

class Htop:
    def __init__(self, sh):
        self.sh, self.m, self.sel, self.by = sh, Machine(sh, "htop"), 0, "cpu"

    def step(self, secs):
        self.m.step(secs)
        if R.random() < .02:            # M or P
            self.by = "mem" if self.by == "cpu" else "cpu"

    def meter(self, s, y, x, w, label, parts, text):
        s.put(y, x, f"{label:>3}", "36")
        s.put(y, x + 3, "[", "1")
        n, at = w - 5, 0
        for part, col in parts:
            k = round(part * n)
            s.put(y, x + 4 + at, "|" * k, col)
            at += k
        s.put(y, x + 4 + n - len(text), text, "90")
        s.put(y, x + 4 + n, "]", "1")

    def draw(self, s):
        W, H, v = s.cols, s.rows, self.m.vit
        q = (W - 4) // 4
        for i, u in enumerate(self.m.cores):
            self.meter(s, 1 + i % 4, 2 + i // 4 * q, q, str(i), ((u * .75 / 100, "32"), (u * .25 / 100, "31")), f"{u:.1f}%")
        used = v.mem / 100
        self.meter(s, 5, 2, 2 * q, "Mem", ((used, "32"), (.04, "34"), (min(.4, .92 - used), "33")), f"{TOTAL * used / GIB:.1f}G/27.2G")
        self.meter(s, 6, 2, 2 * q, "Swp", (), "0K/8.00G")
        x, up = 3 + 2 * q, int(v.t - v.boot)
        thr = sum(p["thr"] for p in self.m.procs)
        for y, label, text in ((5, "Tasks: ", f"{len(self.m.procs) + 61}, {thr + 214} thr, 288 kthr; {1 + int(v.cpu > 30)} running"),
                               (6, "Load average: ", " ".join(f"{q:.2f}" for q in v.load)),
                               (7, "Uptime: ", f"{up // 86400} days, {up // 3600 % 24:02d}:{up // 60 % 60:02d}:{up % 60:02d}")):
            s.put(y, x, label, "36")
            s.put(y, x + len(label), text, "1;36")
        s.put(8, 2, "[Main]", "30;42")
        s.put(8, 9, "[I/O]", "30;44")
        c, m = ("▽", " ") if self.by == "cpu" else (" ", "▽")
        s.put(9, 0, f"{'PID':>7} {'USER':<10} PRI  NI  VIRT   RES   SHR S  CPU%{c}MEM%{m}  TIME+  Command".ljust(W), "30;42")
        for i, p in enumerate(self.m.order(self.by)[:H - 11]):
            size = lambda mb: f"{mb / 1024:.1f}G" if mb >= 1000 else f"{mb:.0f}M" if mb >= 100 else f"{mb * 1024:.0f}"
            t = p["secs"]
            run = "R" if p["cmd"] == "htop" else "S" if p["mem"] else "I"
            row = (f"{p['pid']:>7} {p['user'][:10]:<10} {20:>3} {0:>3} {size(p['mem'] * 5.3):>5} {size(p['mem']):>5} {size(p['mem'] * .4):>5} {run} "
                   f"{p['cpu'] * CORES:>5.1f} {p['mem'] / 27.2 / 10.24:>4.1f} {t // 60:>3.0f}:{t % 60:05.2f} ")
            if i == self.sel:
                s.put(10 + i, 0, (row + p["cmd"]).ljust(W), "30;46")
                continue
            s.put(10 + i, 0, row, "" if p["user"] != "root" else "90")
            head, _, tail = p["cmd"].partition(" ")
            base = head.rfind("/") + 1
            s.put(10 + i, len(row), head[:base])
            s.put(10 + i, len(row) + base, head[base:], "36" if p["mem"] else "90")
            s.put(10 + i, len(row) + len(head) + 1, tail)
        fkeys(s, H - 1, ("Help", "Setup", "Search", "Filter", "Tree", "SortBy", "Nice -", "Nice +", "Kill", "Quit"), 6, "F", "")


def fkeys(s, y, names, width, f, num):
    x = 0
    for i, n in enumerate(names, 1):
        s.put(y, x, f"{f}{i}", num)
        x += len(f"{f}{i}")
        s.put(y, x, n.ljust(width), "30;46")
        x += width


def htop(sh, w=None, secs=None):
    live(sh, "htop", Htop(sh), secs or R.uniform(18, 45), 1.5)


# -- iftop --------------------------------------------------------------------

class Iftop:
    def __init__(self, sh, w):
        self.sh, self.sel = sh, None
        self.v = sh.t.bar or Status(sh.conf, sh.t.t)
        hosts = R.sample(w.servers, min(4, len(w.servers))) + ["fedora.mirror.example", "ntp1.time.example", "push.mail.example", "dns.resolver.example",
                                                               "cdn.pkgs.example", "203.0.113.%d" % R.randint(4, 250), "198.51.100.%d" % R.randint(4, 250)]
        self.rows = [[h, R.lognormvariate(0, 1.4), [0.0] * 3, [0.0] * 3] for h in hosts]
        self.sum, self.peak = [R.uniform(1e6, 9e6), R.uniform(1e7, 9e7)], [0.0, 0.0]
        self.step(2)

    def step(self, secs):
        v = self.v
        if v is not self.sh.t.bar:
            v.step(self.sh.t.t, (False, False))
        total = sum(r[1] for r in self.rows)
        for r in self.rows:
            r[1] = max(.05, r[1] * R.lognormvariate(0, .3))
            for side, rate in ((r[2], v.up), (r[3], v.down)):
                now = rate * 8 * r[1] / total * R.uniform(.5, 1.5)
                for i, k in enumerate((.9, .25, .07)):
                    side[i] += (now - side[i]) * k
        for i, side in enumerate((2, 3)):
            now = sum(r[side][0] for r in self.rows)
            self.sum[i] += now / 8 * secs
            self.peak[i] = max(self.peak[i], now)

    def draw(self, s):
        W, H = s.cols, s.rows
        bits = lambda b: f"{b:.0f}b" if b < 1000 else f"{b / 1e3:.{0 if b > 1e5 else 1 if b > 1e4 else 2}f}Kb" if b < 1e6 else f"{b / 1e6:.{1 if b > 1e7 else 2}f}Mb"
        top = 1e6
        while top < max(max(r[2][0], r[3][0]) for r in self.rows):
            top *= 10
        step = W // 5
        for i in range(1, 6):
            t = bits(top * i / 5)
            s.put(0, i * step - len(t), t)
        s.put(1, 0, "└" + ("─" * (step - 1) + "┴") * 5)
        name = (W - 34) // 2
        for i, (h, _, tx, rx) in enumerate(sorted(self.rows, key=lambda r: -r[2][1] - r[3][1])[:(H - 7) // 2]):
            for j, (a, arrow, b, rate) in enumerate(((self.sh.conf.host, "=>", h, tx), ("", "<=", "", rx))):
                ln = f"{a[:name]:<{name}} {arrow} {b[:name]:<{name}}" + "".join(f"{bits(q):>9}" for q in rate)
                bar = int(W * min(1, rate[0] / top) ** .5)
                s.put(2 + i * 2 + j, 0, ln[:bar].ljust(bar), "7")
                s.put(2 + i * 2 + j, bar, ln[bar:])
        s.put(H - 4, 0, "─" * W)
        both = [sum(q) for q in zip(*[r[2] for r in self.rows])], [sum(q) for q in zip(*[r[3] for r in self.rows])]
        for y, n, cum, peak, rates in ((H - 3, "TX:", self.sum[0], self.peak[0], both[0]), (H - 2, "RX:", self.sum[1], self.peak[1], both[1]),
                                       (H - 1, "TOTAL:", sum(self.sum), sum(self.peak), [a + b for a, b in zip(*both)])):
            s.put(y, 0, f"{n:<9}cum: {human(cum, 'B').replace(' ', ''):>8}    peak: {bits(peak):>8}")
            s.put(y, W - 36, "rates:" + "".join(f"{bits(q):>10}" for q in rates))


def iftop(sh, w, secs=None):
    live(sh, f"sudo iftop -i {sh.conf.interface}", Iftop(sh, w), secs or R.uniform(20, 40), 2)


# -- a home directory ---------------------------------------------------------

class Node:
    def __init__(self, name, size=0, days=0, kids=None, run=False):
        self.name, self.size, self.kids, self.run = name, int(size), kids, run
        self.when = time.time() - (days or R.uniform(1, 200)) * 86400

    def du(self):
        return self.size + sum(k.du() for k in self.kids or ())

    def sorted(self):
        return sorted(self.kids, key=lambda k: (k.kids is None, k.name))

    def find(self, name):
        return next(k for k in self.kids if k.name == name)


def home(sh):
    """One home directory per run, so that mc, ncdu and ls agree."""
    if getattr(sh, "home", None):
        return sh.home
    MB, r = 2 ** 20, R.uniform
    fc = sh.conf.fedora_release
    projects = sh.conf.projects or ["ledgerd", "logsift", "paperboy", "tinyproxy-ng"]
    src = [Node(p, 0, r(1, 90), [
        Node(".git", r(2, 160) * MB, r(1, 9), []), Node("docs", r(9e3, 9e4), 0, []), Node("src", r(4e4, 9e5), 0, []), Node("tests", r(2e4, 4e5), 0, []),
        Node("build", r(5, 700) * MB, r(1, 30), []), Node(".gitignore", r(30, 300)), Node("LICENSE", 1067, 700), Node("Makefile", r(600, 4000)),
        Node("README.md", r(900, 6000)), Node("configure", r(2e3, 9e3), run=True), Node("CHANGELOG.md", r(2e3, 2e4))]) for p in projects]
    sh.home = Node("~", 0, 1, [
        Node(".cache", 0, 1, [Node("mozilla", r(300, 1900) * MB, 1, []), Node("pip", r(50, 900) * MB, 9, []), Node("tracker3", r(40, 200) * MB, 1, []), Node("thumbnails", r(9, 90) * MB, 3, [])]),
        Node(".config", r(3, 40) * MB, 2, []), Node(".local", 0, 3, [Node("share", r(2000, 24000) * MB, 1, []), Node("state", r(1, 30) * MB, 1, []), Node("bin", r(1, 90) * MB, 60, [])]),
        Node(".ssh", 9114, 40, []),
        Node("Documents", 0, 6, [Node("insurance", r(1, 9) * MB, 0, []), Node("taxes", r(2, 20) * MB, 0, []), Node("house-rules.odt", 18211), Node("router-settings.txt", 1204),
                                 Node("holiday-plan.ods", 23877), Node("passphrase-hint.txt", 38)]),
        Node("Downloads", 0, 1, [Node(f"Fedora-Workstation-Live-{fc}-1.6.x86_64.iso", 2.62 * GIB), Node(f"Fedora-Server-dvd-x86_64-{fc}-1.6.iso", 3.11 * GIB), Node("invoice (1).pdf", 88123),
                                 Node("invoice (2).pdf", 88123), Node("invoice.pdf", 88123), Node("manual-switch-48p.pdf", 14.2 * MB), Node("core-dump-hang.tar.zst", r(200, 800) * MB),
                                 Node("cat.jpg", 2.1 * MB), Node("cat-final.jpg", 2.3 * MB), Node("cat-final-really.jpg", 2.3 * MB), Node("wallpaper-4k.png", 11.8 * MB), Node("bios-update.cab", 21.4 * MB),
                                 Node("slides-tuesday.odp", 6.6 * MB), Node("pcap-from-office.pcapng", r(90, 700) * MB)]),
        Node("Music", r(4000, 19000) * MB, 90, []), Node("Pictures", r(3000, 22000) * MB, 4, []), Node("lab", r(900, 9000) * MB, 5, []), Node("shift", r(6e4, 3e5), 1, []), Node("src", 0, 1, src),
        Node(".bash_history", r(4e4, 9e4), 1), Node(".bashrc", 1822), Node(".gitconfig", 412), Node(".vimrc", 2210), Node("notes.md", r(3e3, 3e4), 1), Node("todo.md", r(200, 900), 1),
        Node("backup.sh", 1377, run=True)])
    return sh.home


def ls(sh):
    names = [k.name for k in home(sh).sorted() if k.name[0] != "."]
    sh.cmd("ls")
    sh.out("  ".join(f"\x1b[1;34m{n}\x1b[0m" if home(sh).find(n).kids is not None else f"\x1b[1;32m{n}\x1b[0m" if n.endswith(".sh") else n for n in names))


# -- mc -----------------------------------------------------------------------

BLUE, HEAD, DIRS, EXEC, TAG = "37;44", "1;33;44", "1;37;44", "1;32;44", "1;33;44"


class Panel:
    def __init__(self, root):
        self.path, self.sel, self.top, self.tags = [root], 0, 0, set()

    def items(self):
        return [None] + self.path[-1].sorted()          # None is ..

    def title(self):
        return "/".join(n.name for n in self.path)


class Mc:
    def __init__(self, sh):
        self.sh, root = sh, home(sh)
        self.left, self.right = Panel(root), Panel(root)
        self.now, self.box, self.text = self.left, None, None
        self.hint = R.choice(["Hint: Tab changes your current panel.", "Hint: Want your plain shell? Press C-o, and get back to MC with C-o again.",
                              "Hint: To look at a file without starting an editor, press F3.", "Hint: You can browse through archives, just press Enter on them."])

    def panel(self, s, p, x, w, h):
        here = p is self.now
        s.fill(1, x, h, w, BLUE)
        s.put(1, x, "┌" + "─" * (w - 2) + "┐", BLUE)
        s.put(1, x + 1, "<─", BLUE)
        s.put(1, x + 3, f" {p.title()} "[:w - 11], "30;47" if here else BLUE)
        s.put(1, x + w - 6, ".[^]>", BLUE)
        n = w - 23
        for y in range(2, h):
            s.put(y, x, "│", BLUE)
            s.put(y, x + w - 1, "│", BLUE)
            s.put(y, x + 1 + n, "│", BLUE)
            s.put(y, x + 9 + n, "│", BLUE)
        s.put(2, x + 1, ".n", HEAD)
        s.put(2, x + 1 + (n - 4) // 2, "Name", HEAD)
        s.put(2, x + 3 + n, "Size", HEAD)
        s.put(2, x + 10 + n, "Modify time", HEAD)
        items, room = p.items(), h - 5
        p.top = max(min(p.top, p.sel), p.sel - room + 1)
        for i, k in enumerate(items[p.top:p.top + room], p.top):
            if k is None:
                name, size, when, st = "/..", "UP--DIR", time.time() - 86400, DIRS
            else:
                mark = "/" if k.kids is not None else "*" if k.run else " "
                name, size, when = mark + k.name, "4096" if k.kids is not None else str(k.size) if k.size < 1e7 else f"{k.size // 1024}K", k.when
                st = TAG if k in p.tags else DIRS if mark == "/" else EXEC if k.run else BLUE
            if len(name) > n:
                name = name[:n // 2] + "~" + name[len(name) - (n - n // 2 - 1):]
            if i == p.sel and here:
                st = "1;33;46" if k in p.tags else "30;46"
            y = 3 + i - p.top
            s.put(y, x + 1, f"{name:<{n}}│{size:>7}│{time.strftime('%b %e %H:%M', time.localtime(when)):<12}", st)
        s.put(h - 2, x, "├" + "─" * (w - 2) + "┤", BLUE)
        k = items[p.sel]
        s.put(h - 1, x, "│" + ("UP--DIR" if k is None else ("/" if k.kids is not None else " ") + k.name)[:w - 2].ljust(w - 2) + "│", BLUE)
        if p.tags:
            t = f" {sum(q.du() for q in p.tags) // 1024}K in {len(p.tags)} file{'s' * (len(p.tags) > 1)} "
            s.put(h - 2, x + (w - len(t)) // 2, t, HEAD)
        free = " 178G / 475G (37%) "
        s.put(h, x, "└" + "─" * (w - 2) + "┘", BLUE)
        s.put(h, x + w - 2 - len(free), free, BLUE)

    def draw(self, s):
        W, H = s.cols, s.rows
        if self.text:
            name, lines = self.text
            s.fill(0, 0, H, W, BLUE)
            s.put(0, 0, f"{'~/' + name:<{W - 26}}{sum(len(x) + 1 for x in lines):>8}/{sum(len(x) + 1 for x in lines):<8}  100%".ljust(W), "30;46")
            for i, t in enumerate(lines[:H - 2], 1):
                s.put(i, 0, t, BLUE)
            fkeys(s, H - 1, ("Help", "UnWrap", "Quit", "Hex", "Goto", "", "Search", "Raw", "Format", "Quit"), max(3, W // 10 - 2), " ", "37;40")
            return
        s.fill(0, 0, 1, W, "30;46")
        s.put(0, 0, "  Left     File     Command     Options     Right", "30;46")
        a = W // 2
        self.panel(s, self.left, 0, a, H - 4)
        self.panel(s, self.right, a, W - a, H - 4)
        s.put(H - 3, 0, self.hint)
        s.put(H - 2, 0, f"{self.sh.user}@{self.sh.host}:{self.now.title()}$ ")
        fkeys(s, H - 1, ("Help", "Menu", "View", "Edit", "Copy", "RenMov", "Mkdir", "Delete", "PullDn", "Quit"), max(3, W // 10 - 2), " ", "37;40")
        if self.box:
            title, lines, st = self.box
            bw = min(W - 6, max(40, max(len(x) for x in lines) + 6))
            y, x = H // 2 - 4, (W - bw) // 2
            s.fill(y, x, len(lines) + 4, bw, st)
            s.put(y + 1, x + 1, "┌" + "─" * (bw - 4) + "┐", st)
            s.put(y + 1, x + (bw - len(title) - 2) // 2, f" {title} ", st)
            for i, t in enumerate(lines):
                s.put(y + 2 + i, x + 1, "│" + t.center(bw - 4) + "│", st)
            s.put(y + 2 + len(lines), x + 1, "└" + "─" * (bw - 4) + "┘", st)


def mc(sh, w=None, secs=None):
    sh.cmd("mc")
    sh.wait(.3, .8)
    m = Mc(sh)
    s = Screen(sh, m.draw)

    def go(name):
        p = m.now
        items = [None if k is None else k.name for k in p.items()]
        goal = items.index(name)
        while p.sel != goal:
            p.sel += 1 if goal > p.sel else -1
            s.key(.05, .2)
        s.wait(.3, 1)

    def enter(name):
        go(name)
        p = m.now
        p.path.append(p.path[-1].find(name))
        p.sel = p.top = 0
        s.key(.5, 1.6)

    def tab():
        m.now = m.right if m.now is m.left else m.left
        s.key(.3, .8)

    s.wait(1.5, 3)
    downloads = home(sh).find("Downloads")
    files = [k for k in downloads.sorted()]
    what = R.choice(["clean", "copy", "read"]) if len(files) > 6 else "read"
    if what == "clean":
        enter("Downloads")
        for k in R.sample(files, R.randint(2, 4)):
            go(k.name)
            m.now.tags.add(k)
            s.key(.3, .8)
        n = len(m.now.tags)
        m.box = ("Delete", ["", f"Delete {n} files?", "", "[< Yes >]   [ No ]", ""], "1;37;41")
        s.key(1, 3)
        m.box = None
        downloads.kids = [k for k in downloads.kids if k not in m.now.tags]
        m.now.tags, m.now.sel = set(), min(m.now.sel, len(downloads.kids))
        s.key(1.5, 4)
    elif what == "copy":
        enter("Downloads")
        tab()
        enter("Documents")
        tab()
        k = max(R.sample(files, 3), key=lambda q: q.size)
        go(k.name)
        m.box = ("Copy", ["", f'Copy file "{k.name}" to:', "~/Documents/", "", "[< OK >]  [ Background ]  [ Cancel ]", ""], "30;47")
        s.key(1, 2.5)
        steps = max(2, min(26, k.size // (130 * 2 ** 20)))
        for i in range(steps + 1):
            part = i / steps
            m.box = ("Copy", ["", k.name, "to ~/Documents/" + k.name, "", f"[{'█' * int(30 * part):<30}] {part * 100:>3.0f}%", "[ Skip ]  [ Suspend ]  [< Abort >]", ""], "30;47")
            s.show()
            s.wait(.3, .6)
        m.box = None
        docs = home(sh).find("Documents")
        if all(q.name != k.name for q in docs.kids):
            docs.kids.append(Node(k.name, k.size, .001))
        s.key(1.5, 3)
    else:
        enter("src")
        p = R.choice([k.name for k in m.now.path[-1].kids])
        enter(p)
        go("README.md")
        m.text = (f"src/{p}/README.md", [
            f"# {p}", "", "Small, boring and fast. That is the plan, at least.", "", "## Build", "", "    ./configure --prefix=$HOME/.local", "    make -j$(nproc)", "    make check", "",
            "## Status", "", "Works on my machine. Please report it when it does not work on yours,", "with the output of `make check` and the first error, not the last one.", "",
            "## Known problems", "", "- names with a line break in them. Do not do that.", "- the test `slow_disk` sometimes fails on a fast disk", "",
            "## Contributing", "", "Yes please. One change per patch, and a test that failed before it."])
        s.key(9, 18)
        m.text = None
        s.key(1, 3)
    s.wait(1, 3)
    s.close()


# -- ncdu ---------------------------------------------------------------------

def ncdu(sh, w=None, secs=None):
    path, sel, scan = [home(sh)], [0], [0]
    sizes = lambda: sorted(path[-1].kids, key=lambda k: -k.du())
    count = R.randint(90000, 400000)

    def draw(s):
        W, H = s.cols, s.rows
        s.put(0, 0, "ncdu 2.9.1 ~ Use the arrow keys to navigate, press ? for help".ljust(W), "7")
        if scan[0] is not None:
            bw, x, y = 60, (W - 60) // 2, H // 2 - 4
            box(s, y, x, 8, bw, "", corners="┌┐└┘")
            s.put(y, x + 3, "Scanning...", "1")
            s.put(y + 2, x + 2, f"Total items: {int(count * scan[0]):<9,} size: {human(path[0].du() * scan[0] + 4096)}")
            s.put(y + 3, x + 2, f"Current item: ~/{R.choice(['.cache/mozilla', '.local/share', 'Pictures', 'src', 'lab', 'Music'])}/{hx(12)}")
            s.put(y + 6, x + bw - 20, "Press q to abort", "")
            return
        s.put(1, 0, ("--- " + "/".join(n.name for n in path) + " ").ljust(W, "-"))
        rows = ([] if len(path) == 1 else [None]) + sizes()
        top = max(1, rows[-len(sizes())].du())
        for i, k in enumerate(rows[:H - 3]):
            if k is None:
                t = " " * 30 + "/.."
            else:
                size, unit = human(max(4096, k.du())).split()
                t = f"  {float(size):>5.1f} {unit} [{'#' * int(k.du() / top * 15):<15}] {'/' if k.kids is not None else ' '}{k.name}"
            s.put(2 + i, 0, t.ljust(W), "7" if i == sel[0] else "")
        s.put(H - 1, 0, f"*Total disk usage: {human(path[-1].du())}   Apparent size: {human(path[-1].du() * .985)}   Items: {count if len(path) == 1 else len(path[-1].kids)}".ljust(W), "7")

    sh.cmd("ncdu")
    sh.wait(.1, .3)
    s = Screen(sh, draw)
    for i in range(1, 13):
        scan[0] = i / 12
        s.show()
        s.wait(.15, .45)
    scan[0] = None
    s.key(2, 5)
    for name in R.sample([".cache", ".local", "Downloads", "src"], 2):
        goal = [k.name for k in sizes()].index(name)
        while sel[0] != goal:
            sel[0] += 1 if goal > sel[0] else -1
            s.key(.12, .4)
        s.wait(.5, 1.5)
        path.append(path[-1].find(name))
        sel[0] = 0
        s.key(1.5, 4)
        for _ in range(R.randint(1, len(path[-1].kids))):
            sel[0] += 1
            s.key(.2, .7)
        path.pop()
        sel[0] = goal
        s.key(1, 3)
    s.close()


# -- tig ----------------------------------------------------------------------

WORK = [("parser: reject lengths above the buffer", "src/parser.c", "    size_t len = get_u16(p);", "    if (len > end - p)", "        return ERR_LENGTH;"),
        ("log: say which file could not be opened", "src/log.c", "    if (fd < 0) {", '        warn("%s: %s", path, strerror(errno));', "        return -1;"),
        ("cache: do not keep empty answers", "src/cache.c", "    struct entry *e = lookup(c, key);", "    if (e && e->len == 0)", "        e = NULL;"),
        ("tests: wait for the server instead of sleeping", "tests/helper.py", "def start(server):", "    server.wait_ready(timeout=5)", "    return server.port"),
        ("config: accept a comment after a value", "src/config.c", "    char *v = strchr(line, '=');", "    v[strcspn(v, \"#\")] = '\\0';", "    trim(v);"),
        ("net: close the socket when the peer resets", "src/net.c", "    n = read(c->fd, buf, sizeof buf);", "    if (n < 0 && errno == ECONNRESET)", "        conn_close(c);"),
        ("docs: explain the retry setting", "docs/config.md", "retry = 3", "How often to try again before giving up.", "Zero means never."),
        ("build: warnings are errors in CI only", "Makefile", "CFLAGS ?= -O2 -g -Wall", "ifdef CI", "CFLAGS += -Werror")]
MORE = ["Fix a typo in the manual", "release: 1.8.2", "Update the list of authors", "tests: cover the empty file", "Merge branch 'timeouts'", "ci: use Fedora %d", "Remove code that nobody calls",
        "queue: count what we drop", "Speed up the start by reading the index later", "man: describe exit codes", "release: 1.8.1", "Do not follow links outside the root", "Use a real clock in the scheduler",
        "Revert \"Speed up the start\"", "tests: less noise", "log: one line per request", "Handle SIGTERM while a job runs", "Tidy up includes", "release: 1.8.0"]


def tig(sh, w=None, secs=None):
    src = home(sh).find("src")
    p = R.choice(src.kids).name
    who = [sh.conf.user] + [x[0].title() + " " + x[1].title() for x in (w.people[:3] if w else [])]
    work = R.sample(WORK, len(WORK))
    log, t = [], sh.t.t
    for i in range(27):
        t -= R.expovariate(1 / 90000) + 900
        item = work[i // 2] if i % 2 == 0 and i // 2 < len(work) else None
        log.append((hx(40), t, R.choice(who), item[0] if item else R.choice(MORE).replace("%d", str(sh.conf.fedora_release)), item))
    pos, opened = [0], [False]

    def draw(s):
        W, H = s.cols, s.rows
        rows = H * 4 // 10 if opened[0] else H - 1
        top = max(0, pos[0] - rows + 1)
        for i, (_, t, a, text, _) in enumerate(log[top:top + rows], top):
            when, y = time.strftime("%Y-%m-%d %H:%M", time.localtime(t)), i - top
            refs = "[main] {origin/main} " if i == 0 else ""
            if i == pos[0]:
                s.put(y, 0, f"{when} {a[:14]:<14} o {refs}{text}".ljust(W), "1;37;42")
                continue
            s.put(y, 0, when, "34")
            s.put(y, 17, a[:14], "32")
            s.put(y, 32, "o", "35")
            s.put(y, 34, refs, "1;36")
            s.put(y, 34 + len(refs), text)
        h, t, a, text, item = log[pos[0]]
        s.put(rows, 0, f"[main] {h} - commit {pos[0] + 1} of {len(log)}".ljust(W - 5) + f"{(pos[0] + 1) * 100 // len(log):>4}%", "1;37;44")
        if not opened[0]:
            return
        when = time.strftime("%a %b %e %H:%M:%S %Y", time.localtime(t))
        body = [("commit " + h, "32"), (f"Author:     {a}", "36"), (f"AuthorDate: {when}", "33"), ("", ""), ("    " + text, ""), ("", "")]
        if item:
            f, before, *new = item[1:]
            body[-1:] = [("---", "34"), (f" {f} | 3 ++-", ""),
                         (" 1 file changed, 2 insertions(+), 1 deletion(-)", ""), ("", ""), (f"diff --git a/{f} b/{f}", "33"), (f"index {h[8:15]}..{h[20:27]} 100644", "34"), (f"--- a/{f}", "33"), (f"+++ b/{f}", "33"),
                         (f"@@ -{len(text) * 3},4 +{len(text) * 3},5 @@", "35"), (" " + before, ""), ("-" + new[1][:len(new[1]) - len(new[1].lstrip())] + ("/* TODO */" if f.endswith(".c") else "# TODO"), "31"), *[("+" + x, "32") for x in new], (" ", "")]
        for i, (x, st) in enumerate(body[:H - rows - 2]):
            s.put(rows + 1 + i, 0, x, st)
        s.put(H - 1, 0, f"[diff] {h} - line 1 of {len(body)}".ljust(W - 5) + " 100%", "37;44")

    sh.cmd(f"tig -C ~/src/{p}")
    sh.wait(.1, .3)
    s = Screen(sh, draw)
    s.wait(2, 5)
    for _ in range(R.randint(2, 4)):
        while True:
            pos[0] += 1
            s.key(.15, .7)
            if log[pos[0]][4]:
                break
        opened[0] = True
        s.key(4, 9)
        if R.random() < .5:
            opened[0] = False
            s.key(.5, 1.5)
    s.close()


TOOLS = [btop, mc, htop, ncdu, tig]
MONITORS = [btop, htop, iftop]
