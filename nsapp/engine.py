"""Screen, clock and keyboard: everything that makes text look typed and lived in."""
import os
import random
import re
import select
import shutil
import sys
import time
from collections import deque

R = random.Random()
HEX = "0123456789abcdef"
ANSI = re.compile(r"\x1b\[[0-9;?]*[A-Za-z]")
NEAR = dict(zip("abcdefghijklmnopqrstuvwxyz",
                "s v x s w d f j o k l k n b i o w e d r y c e z t x".split()))


class Quit(Exception):
    pass


def c(code, s):
    return f"\x1b[{code}m{s}\x1b[0m"


def hx(n):
    return "".join(R.choice(HEX) for _ in range(n))


def os_write(s):
    sys.stdout.write(s)
    sys.stdout.flush()


def dur(s):
    return f"{int(s) // 3600}:{int(s) // 60 % 60:02d}:{int(s) % 60:02d}"


class Term:
    """Screen output plus a clock that advances exactly with the pauses."""

    def __init__(self, speed, lock=False):
        self.speed = speed
        self.lock = lock                # only Ctrl-C quits
        self.t = time.time()
        self.t0, self.m0 = self.t, time.monotonic()
        self.col = 0
        self.nl = 0                     # newlines since the last prompt
        self.hist = deque(maxlen=3000)  # to repaint after a full-screen program
        self.full = False
        self.bar = None                 # status line, see status.py
        self.seen = None                # window size the bar was made for
        self.tick = 0
        self.busy = (False, False)      # processor, network
        self.task = ""
        self.title = ""
        self.windows = None             # extra windows, see windows.py

    # -- window and status line -------------------------------------------
    def window(self):
        try:
            return os.get_terminal_size(sys.stdout.fileno())
        except OSError:
            return shutil.get_terminal_size()

    def has_bar(self, w):
        return self.bar is not None and w.lines >= 10 and w.columns >= 30

    def size(self):
        """The part of the window that the shell can use."""
        if self.split():
            return self.windows.sizes(self)
        w = self.window()
        return os.terminal_size((w.columns, w.lines - self.has_bar(w)))

    def split(self):
        return self.windows is not None and self.windows.vt is not None

    def refresh(self, t=None):
        """Draw the status line. It sits outside the part that scrolls."""
        if self.bar is None:
            return
        w = self.window()
        if w != self.seen:
            self.seen = w
            self.real(f"\x1b7\x1b[1;{w.lines - self.has_bar(w)}r\x1b8")
            if not self.full and not self.split():
                self.repaint()
        busy = [self.busy] + [s.busy for s in self.windows.sides] if self.windows else [self.busy]
        self.bar.step(self.t if t is None else t, tuple(map(any, zip(*busy))))
        if self.has_bar(w):
            self.real(f"\x1b7\x1b[{w.lines};1H{self.bar.line(w.columns, self.task)}\x1b[K\x1b8")

    def real(self, s):
        os_write(s)

    def emit(self, s):
        if self.split():
            self.windows.vt.feed(s)
        else:
            self.real(s)

    def write(self, s):
        self.emit(s)
        if not self.full:
            self.hist.append(s)
        self.nl += s.count("\n")
        for ch in ANSI.sub("", s):
            if ch in "\r\n":
                self.col = 0
            elif ch == "\b":
                self.col -= 1
            else:
                self.col += 1

    def clear(self):
        self.hist.clear()
        self.emit("\x1b[H\x1b[2J")
        self.col = self.nl = 0
        self.refresh()

    def repaint(self):
        rows = self.size().lines
        text = "".join(self.hist).split("\n")[-3 * rows:]
        self.emit("\x1b[0m\x1b[H\x1b[2J" + "\n".join(text))

    def fullscreen(self, on):
        """Like the alternate screen of vim or less: put the old text back after."""
        self.full = on
        if on:
            self.emit("\x1b[H\x1b[2J")
        else:
            self.repaint()
            self.col = 0
        self.refresh()

    def sleep(self, d):
        """Pause, while the other windows go on."""
        w = self.windows
        if w is None:
            return self.nap(d)
        goal = self.t + d
        while True:
            if not self.full:
                w.tick()
            side = min((s for s in w.sides if not s.done), key=lambda s: s.wake, default=None)
            if side is None or side.wake > goal:
                break
            self.nap(max(0, side.wake - self.t))
            side.resume()
        self.nap(max(0, goal - self.t))

    def nap(self, d):
        if self.split():
            self.windows.paint()
        self.t += d
        end = self.m0 + (self.t - self.t0) / self.speed     # from one fixed start, so that no delay adds up
        while True:
            now = time.monotonic()
            until = end if self.bar is None else min(end, self.tick)
            if select.select([sys.stdin], [], [], max(0, until - now))[0]:
                data = os.read(sys.stdin.fileno(), 1024)
                if not self.lock or not data or b"\x03" in data:
                    raise Quit
            now = time.monotonic()
            if self.bar is not None and now >= self.tick:
                t = self.t - max(0, end - now) * self.speed
                self.refresh(t)
                self.tick = now + (1.001 - t % 1 if self.speed == 1 else 1)
            if now >= end:
                break
        late = time.time() - self.t if self.speed == 1 else now - end
        if late > 5:                    # the computer slept, or we were paused
            self.t += late if self.speed == 1 else 0
            self.t0, self.m0 = self.t, now

    def fmt(self, f):
        return time.strftime(f, time.localtime(self.t))


class DryTerm(Term):
    """Plays a story in no time and without output, to learn how long it takes."""

    def __init__(self):
        super().__init__(1)
        self.start = self.t

    def size(self):
        return os.terminal_size((120, 40))

    def refresh(self, t=None):
        pass

    def emit(self, s):
        pass

    def sleep(self, d):
        self.t += d


def kind(text):
    from .status import kind as k       # status.py needs R from here
    return k(text)


class Shell:
    def __init__(self, term, conf):
        self.t = term
        self.conf = conf
        self.user, self.host = conf.user, conf.host
        self.cwd = "~"
        self.remote = None      # replaces the local prompt during ssh
        self.sudo_until = 0
        self.log = []

    # -- basics -----------------------------------------------------------
    def out(self, text="", delay=0.0, end="\n"):
        self.t.write(text + end)
        if delay:
            self.t.sleep(delay * R.uniform(.5, 1.6))

    def lines(self, text, delay=0.0):
        for ln in text.strip("\n").split("\n"):
            self.out(ln, delay)

    def wait(self, a, b=None):
        self.t.sleep(R.uniform(a, b if b is not None else a * 1.4))

    def prompt(self):
        style = self.conf.prompt
        if self.remote:
            p = self.remote
        elif style == "classic":
            p = f"[{self.user}@{self.host} {self.cwd.split('/')[-1]}]$ "
        elif style == "fedora":
            p = c("32", f"{self.user}@{self.host}") + ":" + c("32", self.cwd) + "$ "
        else:
            p = style
            for k, v in (("user", self.user), ("host", self.host), ("cwd", self.cwd), ("dir", self.cwd.split("/")[-1])):
                p = p.replace("{" + k + "}", v)
            p = p.rstrip() + " "
        read = min(15, self.t.nl * .24) * R.uniform(.45, 1.1)
        self.t.busy = (False, False)
        self.t.title = ANSI.sub("", p).strip("[]$#> ") if self.remote else f"{self.user}@{self.host}: {self.cwd}"
        self.t.write(p)
        self.t.nl = 0
        self.t.sleep(read)              # reading what just scrolled by

    # -- keyboard ---------------------------------------------------------
    def key_delay(self, prev, ch):
        d = R.lognormvariate(-2.35, .42)            # median ~95 ms
        if ch in "|&;'\"$(){}<>*!":
            d += R.uniform(.05, .22)
        if prev == " " and R.random() < .22:
            d += R.uniform(.12, .6)
        if prev == ch:
            d *= .7
        return min(d, 1.1)

    def type(self, text, typos=True):
        """Text between « » appears at once (tab, up arrow, paste)."""
        cols = self.t.size().columns
        prev, i = "", 0
        while i < len(text):
            ch = text[i]
            if ch == "«" and "»" in text[i:]:
                j = text.index("»", i)
                self.wait(.15, .5)
                self.t.write(text[i + 1:j])
                self.wait(.1, .35)
                i = j + 1
                continue
            safe = 4 < self.t.col % cols < cols - 6
            if typos and safe and ch in NEAR and R.random() < .016:
                extra = "" if R.random() < .5 else text[i + 1:i + 2]
                if extra in ("«", "»"):
                    extra = ""
                self.t.write(NEAR[ch])
                for e in extra:
                    self.wait(.07, .14)
                    self.t.write(e)
                self.wait(.2, .5)
                for _ in range(1 + len(extra)):
                    self.t.write("\b \b")
                    self.wait(.08, .15)
            self.t.sleep(self.key_delay(prev, ch))
            self.t.write(ch)
            prev = ch
            i += 1

    def cmd(self, text, think=(1.2, 4.5), abort=False):
        self.prompt()
        self.wait(*think)
        self.type(text)
        if abort:
            self.wait(.6, 1.8)
            self.out("^C")
            return
        self.wait(.12, .6)
        self.out()
        self.t.nl = 0
        self.t.title = text.replace("«", "").replace("»", "").split("\n")[0]
        if not self.remote and not text.startswith("ssh "):
            self.t.busy = kind(text)
        if text.lstrip("«").startswith("sudo ") and not self.remote and self.t.t > self.sudo_until:
            self.wait(.1, .2)
            self.secret(f"[sudo] password for {self.user}: ")
        if text.lstrip("«").startswith("sudo ") and not self.remote:
            self.sudo_until = self.t.t + 300

    def secret(self, label):
        self.t.write(label)
        self.wait(1.6, 3.4)
        self.out()
        self.wait(.25, .7)

    def cd(self, text, new):
        self.cmd(text)
        self.cwd = new

    def thought(self, text):
        self.cmd("# " + text, (4, 10))

    # -- notes ------------------------------------------------------------
    def start_notes(self, title):
        self.log = [title]

    def echo_note(self, text, path="notes.md"):
        self.cmd(f"echo '{text}' >> {path}", (3, 8))
        self.log.append(text)

    def notes(self, lines, path="notes.md"):
        self.cmd(f"cat >> {path}", (6, 14))
        for ln in lines:
            self.wait(.8, 3)
            self.type(ln)
            self.out()
            self.log.append(ln)
        self.wait(.5, 1)                # Ctrl-D

    def show_notes(self):
        self.cmd("cat notes.md", (4, 9))
        self.lines("\n".join(self.log))
        self.wait(6, 14)

    def clear(self):
        self.prompt()
        self.wait(1, 3)
        self.t.clear()                  # Ctrl-L

    # -- full-screen programs ---------------------------------------------
    def vim(self, path, lines):
        """Write a new file in vim. Falls back to cat in a small window."""
        cols, rows = self.t.size()
        if cols < 84 or rows < 14:
            self.cmd(f"cat > {path}", (4, 9))
            for ln in lines:
                self.wait(.4, 2)
                self.type(ln)
                self.out()
            self.wait(.5, 1)
            return
        self.cmd(f"vim {path}", (4, 9))
        T, body = self.t, rows - 1
        T.fullscreen(True)
        status = lambda s: T.emit(f"\x1b7\x1b[{rows};1H\x1b[K{s}\x1b8")
        T.emit("".join(f"\x1b[{r};1H{c('1;34', '~')}" for r in range(2, body + 1)) + "\x1b[1;1H")
        status(f'"{path}" [New]')
        self.wait(1, 2.5)
        status(c("1", "-- INSERT --"))
        top = 0
        for i, ln in enumerate(lines):
            if i - top >= body:
                top += 1
                shown = lines[top:i]
                T.emit("\x1b[H" + "".join(f"\x1b[{r + 1};1H\x1b[K{x}" for r, x in enumerate(shown)) + f"\x1b[{body};1H\x1b[K")
                status(c("1", "-- INSERT --"))
            T.emit(f"\x1b[{i - top + 1};1H\x1b[K")
            T.col = 0
            self.wait(.3, 2.2)
            self.type(ln)
        self.wait(1.5, 5)
        status("")
        self.wait(.6, 1.5)
        T.emit(f"\x1b[{rows};1H\x1b[K")
        T.col = 0
        self.type(":wq", typos=False)
        self.wait(.2, .5)
        T.fullscreen(False)
        n = sum(len(x.encode()) + 1 for x in lines)
        self.out(f'"{path}" [New] {len(lines)}L, {n}B written')

    def less(self, name, lines):
        """Page through a text, the way less does it."""
        cols, rows = self.t.size()
        page = rows - 1
        if len(lines) < page or cols < 60:
            self.lines("\n".join(lines))
            return
        T, top = self.t, 0
        T.fullscreen(True)
        while True:
            last = top + page >= len(lines)
            T.emit("\x1b[H" + "".join(f"\x1b[{r + 1};1H\x1b[K{x[:cols - 1]}" for r, x in enumerate(lines[top:top + page])))
            T.emit(f"\x1b[{rows};1H\x1b[K" + (c("7", "(END)") if last else (c("7", name) if top == 0 else ":")))
            self.wait(page * .3, page * .55)
            if last:
                break
            if R.random() < .4:         # a few lines down, then a page
                for _ in range(R.randint(2, 6)):
                    if top + page >= len(lines):
                        break
                    top += 1
                    T.emit(f"\x1b[{rows};1H\x1b[K{lines[top + page - 1][:cols - 1]}\n\x1b[{rows};1H\x1b[K:")
                    self.wait(.2, .7)
            top = min(top + page, len(lines) - page)
        T.fullscreen(False)
