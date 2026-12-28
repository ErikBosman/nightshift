"""The status line at the bottom: a clock, and made-up load that fits the work."""
import math
import re
import time

from .engine import R

ITEMS = ("host", "task", "cpu", "temp", "memory", "load", "network", "uptime", "date", "time")
DEFAULT = ("host", "task", "cpu", "memory", "load", "network", "date", "time")
DROP = ("uptime", "temp", "memory", "load", "host", "task", "network", "cpu", "date", "time")     # first to go in a narrow window
COLORS = {"plain": "2", "inverse": "7", "green": "30;42", "blue": "97;44"}

HEAVY = re.compile(r"hashcat|\bmake\b|ninja|cmake|cargo|\bgcc|clang|pytest|fuzz|\bafl|jadx|podman build|qemu|ffmpeg|bisect|heaptrack"
                   r"|valgrind|hayabusa|evtx_dump|tshark|zeek|mactime|\bfls\b|ewfverify|sha256sum|\bvol\b|volatility|sox|dracut")
TRAFFIC = re.compile(r"rsync|\bscp\b|\bcurl\b|wget|git (clone|fetch|pull)|\bdnf\b|skopeo|podman pull|npm |npx |nmap|restic|\baws\b|gsutil|image pull")


def kind(cmd):
    """What a command does to this computer: (processor, network)."""
    return bool(HEAVY.search(cmd)), bool(TRAFFIC.search(cmd))


def rate(b):
    if b < 1000:
        return f"{b:>3.0f}  B/s"
    if b < 999500:
        return f"{b / 1e3:>3.0f} kB/s"
    return f"{b / 1e6:>3.0f} MB/s" if b >= 9.95e6 else f"{b / 1e6:>3.1f} MB/s"


class Status:
    def __init__(self, conf, start):
        self.host, self.items, self.color = conf.host, conf.status_items, COLORS[conf.status_color]
        self.t = start
        self.boot = start - R.randint(2, 40) * 86400 - R.randint(0, 86000)
        self.cpu, self.mem, self.temp = 4.0, R.uniform(28, 46), 44.0
        self.load = [R.uniform(.2, .6) for _ in range(3)]
        self.down, self.up = 4e3, 2e3

    def step(self, t, busy):
        """Move all values towards what fits the work, a little at random."""
        dt, self.t = max(0.0, min(t - self.t, 60)), t
        if not dt:
            return
        heavy, traffic = busy
        near = lambda v, goal, secs: v + (goal - v) * (1 - math.exp(-dt / secs))
        self.cpu = near(self.cpu, R.uniform(68, 97) if heavy else R.uniform(8, 22) if traffic else R.uniform(1, 9), 2)
        self.temp = near(self.temp, 44 + self.cpu * .42, 25)
        self.mem = min(88, max(20, near(self.mem, 52 if heavy else 36, 240) + R.uniform(-.15, .15)))
        for i, secs in enumerate((60, 300, 900)):
            self.load[i] = near(self.load[i], self.cpu / 100 * 8, secs)
        self.down = near(self.down, R.uniform(3e6, 3.4e7) if traffic else R.expovariate(1 / 7e3), 2)
        self.up = near(self.up, R.uniform(4e4, 9e5) if traffic else R.expovariate(1 / 4e3), 2)

    def part(self, name, task):
        up = int(self.t - self.boot)
        return {
            "host": self.host, "task": task,
            "cpu": f"cpu {self.cpu:>3.0f}%", "temp": f"{self.temp:.0f}°C", "memory": f"mem {self.mem:>2.0f}%",
            "load": "load " + " ".join(f"{x:.2f}" for x in self.load),
            "network": f"net ↓{rate(self.down)} ↑{rate(self.up)}",
            "uptime": f"up {up // 86400}d {up // 3600 % 24:02d}:{up // 60 % 60:02d}",
            "date": time.strftime("%a %d %b %Y", time.localtime(self.t)),
            "time": time.strftime("%H:%M:%S", time.localtime(self.t)),
        }[name]

    def line(self, cols, task):
        """Name and task on the left, the rest on the right, no wider than the window."""
        parts = {n: p for n, p in ((n, self.part(n, task)) for n in self.items) if p}
        for n in DROP:
            if sum(len(p) + 2 for p in parts.values()) + 2 <= cols:
                break
            parts.pop(n, None)
        left = "  ".join(p for n, p in parts.items() if n in ("host", "task"))
        right = "  ".join(p for n, p in parts.items() if n not in ("host", "task"))
        return f"\x1b[{self.color}m {left}{right.rjust(max(0, cols - 2 - len(left)))} \x1b[0m"
