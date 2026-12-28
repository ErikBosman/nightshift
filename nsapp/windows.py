"""Extra terminal windows next to the main one, in which something else goes on.

Every extra window has its own shell in its own thread. Only one thread runs at a
time: a window hands over at each pause, and the main clock decides who is next.
"""
import os
import threading

from .engine import Quit, R, Shell, Term
from .fun import cmatrix
from .screen import Screen
from .tools import btop, home, htop, iftop
from .vt import BLANK, Vt, diff
from .watch import access, alerts, backup, build, journal, load, packets, sweep, tests
from .world import World

COLUMN = 44             # the narrowest window on the right, enough for a small btop
FULL = 80               # what the other programs need
BAR, OTHER = "7", "38;5;250;48;5;238"


class Closed(BaseException):
    """The window was closed while its program was still running."""


def layout(cols, rows, n):
    """(x, y, columns, rows) of the main window and up to n others, below their title bars."""
    if cols >= COLUMN + 66 and rows >= 22:
        w = max(FULL, cols * 42 // 100) if cols >= 2 * FULL else max(COLUMN, cols * 2 // 5)
        x = cols - w
        if n > 1 and rows >= 42:
            top = rows // 2
            return [(0, 1, x - 1, rows - 1), (x, 1, w, top - 1), (x, top + 1, w, rows - top - 1)]
        return [(0, 1, x - 1, rows - 1), (x, 1, w, rows - 1)][:n + 1]
    if cols >= FULL and rows >= 40:
        low = 21
        return [(0, 1, cols, rows - low - 2), (0, rows - low, cols, low)][:n + 1]
    return [(0, 1, cols, rows - 1)]


class SideTerm(Term):
    """The terminal of an extra window."""

    def __init__(self, main, job, secs):
        super().__init__(main.speed)
        self.main, self.job, self.secs = main, job, secs
        self.t = self.wake = main.t
        self.bar = main.bar             # the same computer, so the same load
        self.vt = Vt(FULL, 20)
        self.done, self.kill, self.error = False, False, None
        self.go, self.back = threading.Semaphore(0), threading.Semaphore(0)
        self.thread = threading.Thread(target=self.live, daemon=True)
        self.thread.start()

    def live(self):
        self.go.acquire()
        try:
            if not self.kill:
                sh = Shell(self, self.main.windows.conf)
                sh.home = home(self.main.windows.sh)     # the same files as in the main window
                self.sleep(R.uniform(.6, 1.6))
                self.job(sh, World(sh.conf), self.secs)
                sh.prompt()
                self.sleep(R.uniform(1.5, 5))
                sh.type("exit", typos=False)
                self.sleep(.4)
        except Closed:
            pass
        except BaseException as e:      # shown by the main thread
            self.error = e
        self.done = True
        self.back.release()

    def resume(self):
        """Let this window run until its next pause."""
        w = self.main.windows
        self.t, w.busy = self.main.t, True
        self.go.release()
        self.back.acquire()
        w.busy = False
        if w.stopped and not self.kill:     # a signal came in the meantime
            raise Quit
        if self.error:
            raise self.error

    def close(self):
        self.kill = True
        if not self.done:
            self.resume()
        self.thread.join()

    def sleep(self, d):
        self.wake = self.t + d
        self.back.release()
        self.go.acquire()
        if self.kill:
            raise Closed

    def size(self):
        return self.main.windows.sizes(self)

    def refresh(self, t=None):
        pass

    def emit(self, s):
        self.vt.feed(s)


def matrix(sh, w, secs):
    cmatrix(sh, min(secs, R.uniform(60, 150)))


def sensors(sh, w, secs):
    """watch -n 2 sensors, in line with the temperature elsewhere."""
    drive, fan = R.uniform(36, 44), R.randint(1900, 2600)

    def draw(s):
        t = sh.t.bar.temp if sh.t.bar else 46
        s.put(0, 0, "Every 2.0s: sensors")
        s.put(0, s.cols - 8, sh.t.fmt("%H:%M:%S"))
        rows = ["k10temp-pci-00c3", "Adapter: PCI adapter", f"Tctl:         +{t:.1f}°C", "", "nvme-pci-0300", "Adapter: PCI adapter",
                f"Composite:    +{drive:.1f}°C  (crit = +84.8°C)", "", "thinkpad-isa-0000", "Adapter: ISA adapter", f"fan1:        {fan + int((t - 46) * 40)} RPM",
                f"CPU:          +{t:.1f}°C", "", "iwlwifi_1-virtual-0", "Adapter: Virtual device", f"temp1:        +{t * .6 + 14:.1f}°C"]
        for y, text in enumerate(rows):
            s.put(2 + y, 0, text)

    sh.cmd("watch -n 2 sensors")
    s, end = Screen(sh, draw), sh.t.t + secs
    while sh.t.t < end:
        s.wait(2, 2)
        drive += R.uniform(-.2, .2)
        fan += R.randint(-15, 15)
        s.show()
    s.close()


def ping(sh, w, secs):
    host = R.choice(["dns", "web", "nas", "gw"]) + "." + w.dom
    ip, end, n, ms, times = f"{w.net}.{R.randint(2, 250)}", sh.t.t + secs, 0, R.uniform(3, 14), []
    sh.cmd(f"ping {host}")
    sh.out(f"PING {host} ({ip}) 56(84) bytes of data.")
    while sh.t.t < end:
        n += 1
        times.append(ms * R.lognormvariate(0, .08) + (R.uniform(20, 90) if R.random() < .02 else 0))
        sh.out(f"64 bytes from {ip}: icmp_seq={n} ttl=61 time={times[-1]:.1f} ms")
        sh.t.sleep(1)
    avg = sum(times) / n
    sh.out(f"^C\n--- {host} ping statistics ---\n{n} packets transmitted, {n} received, 0% packet loss, time {n * 1001}ms\n"
           f"rtt min/avg/max/mdev = {min(times):.3f}/{avg:.3f}/{max(times):.3f}/{(sum((t - avg) ** 2 for t in times) / n) ** .5:.3f} ms")


NARROW = [btop, sensors, ping, matrix]
WIDE = [btop, htop, iftop, journal, access, packets, build, tests, alerts, backup, load, sweep, matrix, sensors, ping]


class Windows:
    """Opens an extra window now and then, and puts all of them on the screen."""

    def __init__(self, term, sh, conf):
        self.term, self.sh, self.conf = term, sh, conf
        self.sides, self.vt, self.old, self.dim = [], None, None, None
        self.when = term.t + R.uniform(30, 70)
        self.busy = self.stopped = False        # another thread is running; a signal came
        self.deck = [btop]              # to begin with

    # -- opening and closing ---------------------------------------------
    def area(self):
        w = self.term.window()
        return w.columns, w.lines - self.term.has_bar(w)

    def room(self):
        """How many extra windows fit."""
        cols, rows = self.area()
        return max(len(layout(cols, rows, n)) for n in (1, 2)) - 1

    def tick(self):
        """Called at every pause of the main window, but not in a full-screen program."""
        gone = [s for s in self.sides if s.done]
        if gone or len(self.sides) > self.room():
            self.sides = [s for s in self.sides if not s.done]
            while len(self.sides) > self.room():
                self.sides.pop().close()
            self.arrange()
        if self.term.t < self.when:
            return
        if len(self.sides) < self.room():
            self.open()
            again = R.random() < .5     # a second one soon, if there is room
            self.when = self.term.t + (R.uniform(20, 90) if again and len(self.sides) < self.room() else R.uniform(420, 1000))
        else:
            self.when = self.term.t + 60

    def open(self, job=None, secs=None):
        cols, rows = self.area()
        wide = layout(cols, rows, 1)[1][2] >= FULL
        busy = [s.job for s in self.sides]
        while job is None:
            if not self.deck:
                self.deck = R.sample(WIDE if wide else NARROW, len(WIDE if wide else NARROW))
            job = self.deck.pop()
            if job in busy or not wide and job not in NARROW:
                job = None
                if not wide:
                    return
        side = SideTerm(self.term, job, secs or R.uniform(150, 480))
        side.title = f"{self.sh.user}@{self.sh.host}: ~"
        self.sides.append(side)
        self.arrange()

    def close(self):
        for s in self.sides:
            s.close()
        self.sides = []

    # -- the screen --------------------------------------------------------
    def places(self):
        return layout(*self.area(), len(self.sides))

    def sizes(self, term):
        i = 0 if term is self.term else self.sides.index(term) + 1 if term in self.sides else 1
        places = self.places()
        _, _, cols, rows = places[min(i, len(places) - 1)]
        return os.terminal_size((cols, rows))

    def arrange(self):
        """After a window opened, closed or changed size."""
        term = self.term
        self.dim = self.area()
        self.old = [[None] * self.dim[0]] * self.dim[1]     # draw every cell, instead of clearing first
        if not self.sides:
            self.vt = None
            term.real("\x1b[?25h")
            if not term.full:
                term.repaint()
            term.refresh()
            return
        cols, rows = self.sizes(term)
        if self.vt is None:
            self.vt = Vt(cols, rows)
        for t, vt in [(term, self.vt)] + [(s, s.vt) for s in self.sides]:
            size = self.sizes(t)
            if tuple(size) != (vt.cols, vt.rows) or t is term:
                vt.resize(*size)
                if not t.full:
                    t.repaint()
        term.refresh()

    def paint(self):
        """Put what changed in any window on the real screen."""
        if self.dim != self.area():
            if len(self.sides) > self.room() and self.term.full:
                return                  # wait until the main window is back at its prompt
            self.arrange()
            if not self.sides:
                return
        cols, rows = self.dim
        grid = [[BLANK] * cols for _ in range(rows)]
        places = self.places()
        for i, (t, vt, (x, y, w, h)) in enumerate(zip([self.term] + self.sides, [self.vt] + [s.vt for s in self.sides], places)):
            grid[y - 1][x:x + w] = [(c, OTHER if i else BAR) for c in f" {t.title}"[:w].ljust(w)]
            for r, row in enumerate(vt.cells[:h]):
                grid[y + r][x:x + w] = row[:w]
            if i and x:
                for r in range(y - 1, y + h):
                    grid[r][x - 1] = ("│", "38;5;242")
        out = diff(self.old, grid)
        self.old = grid
        x, y, w, h = places[0]
        out += f"\x1b[{y + min(self.vt.y, h - 1) + 1};{x + min(self.vt.x, w - 1) + 1}H"
        self.term.real(out + ("\x1b[?25h" if self.vt.cursor else "\x1b[?25l"))
