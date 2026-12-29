"""The menu: choose storylines and settings, try them, and save them."""
import curses
import locale

from . import __version__, config
from .shift import estimate, wanted
from .status import COLORS, ITEMS

YES = ("yes", "no")
GROUP = ("no", "yes", "only")
# section, key, label, kind, help. A kind is a tuple of choices, "text", "list" (commas) or "lines" (;).
PAGES = [
    ("Shift", [
        ("shift", "hours", "Hours", "text", "length of one shift, 0.5 to 24"),
        ("shift", "speed", "Speed", "text", "1 is normal, 2 is twice as fast"),
        ("shift", "funny", "Funny stories", GROUP, "no, yes, or only those"),
        ("shift", "ai", "AI stories", GROUP, "no, yes, or only those"),
        ("shift", "breaks", "Breaks", YES, "quiet moments between the storylines"),
        ("shift", "windows", "Extra windows", YES, "now and then a second terminal, when there is room"),
        ("shift", "lock", "Lock", YES, "only Ctrl-C stops it; this is not a security lock"),
    ]),
    ("Status line", [
        ("status", "show", "Show", YES, "the line at the bottom with clock and load"),
        ("status", "color", "Colour", tuple(COLORS), ""),
        ("status", "items", "Items", "checks", "what is on it, in this order"),
    ]),
    ("You", [
        ("operator", "user", "User name", "text", ""),
        ("operator", "host", "Computer name", "text", ""),
        ("operator", "prompt", "Prompt", "text", "fedora, classic, or your own with {user} {host} {cwd} {dir}"),
        ("operator", "cpu", "Processor", "text", ""),
        ("operator", "interface", "Network card", "text", "for example wlp0s20f3"),
        ("operator", "lan_ip", "Local address", "text", "empty: made up"),
        ("operator", "vpn_ip", "VPN address", "text", "empty: made up"),
        ("operator", "fedora_release", "Fedora release", "text", ""),
    ]),
    ("Work", [
        ("client", "organizations", "Companies", "list", "separate with commas; empty: made up"),
        ("client", "domain_suffix", "Domain ending", "text", "for example .internal"),
        ("client", "networks", "Networks", "list", "for example 10.20.30.0/24"),
        ("people", "names", "People", "list", "first and last names, separate with commas"),
        ("personal", "projects", "Your projects", "list", "separate with commas"),
        ("personal", "servers", "Your servers", "list", "separate with commas"),
        ("personal", "todo", "To-do list", "lines", "separate with ;"),
        ("personal", "thoughts", "Thoughts", "lines", "things you would mutter, separate with ;"),
    ]),
]
DEFAULTS = {("shift", "hours"): "8", ("shift", "speed"): "1", ("shift", "breaks"): "yes", ("shift", "windows"): "yes", ("shift", "lock"): "no",
            ("status", "show"): "yes", ("status", "color"): "plain", ("operator", "prompt"): "fedora"}
UP, DOWN, LEFT, RIGHT = curses.KEY_UP, curses.KEY_DOWN, curses.KEY_LEFT, curses.KEY_RIGHT
ENTER, ESC, BACK = ("\n", "\r", curses.KEY_ENTER), "\x1b", ("\b", "\x7f", curses.KEY_BACKSPACE)
KEYS = {"k": UP, "j": DOWN, "h": LEFT, "l": RIGHT}


def number(x):
    return f"{x:g}"


class Menu:
    def __init__(self, cp, path, example, play, about, group, expand):
        self.cp, self.path, self.example = cp, path, example
        self.play, self.about, self.group = play, about, group
        self.conf = config.check(cp, path or config.PATH)
        self.on = set(wanted(group, self.conf, expand))
        self.before = {n for n in play if config.SPECIAL.get(group[n]) != "no"}      # what comes back after "only"
        self.changes, self.msg = {}, ""
        self.mins = {n: estimate(f, self.conf) / 60 for n, f in play.items()}
        self.names = sorted(play, key=lambda n: (group[n] == "own", group[n], n))

    # -- settings ---------------------------------------------------------
    def get(self, sec, key):
        return self.cp.get(sec, key, fallback="").strip()

    def set(self, sec, key, val):
        """Change a setting, unless it is not valid. Then say why."""
        old = self.get(sec, key)
        if val == old:
            return True
        if not self.cp.has_section(sec):
            self.cp.add_section(sec)
        self.cp.set(sec, key, val)
        try:
            self.conf = config.check(self.cp, "")
        except config.ConfigError as e:
            self.cp.set(sec, key, old)
            self.msg = str(e).split(": ", 2)[-1]
            return False
        self.changes[sec, key] = val or None
        return True

    def sync(self):
        """Turn the ticked storylines into the shortest setting."""
        on = [n for n in self.names if n in self.on]
        got = {self.group[n] for n in on}
        only = got and got <= set(config.SPECIAL) and all(n in self.on for n in self.names if self.group[n] in got)
        for g, usual in config.SPECIAL.items():
            now = "no" if g not in got else "only" if only else "yes"
            self.set("shift", g, "" if now == usual else now)
        off = [n for n in self.names if n not in self.on and (self.group[n] not in config.SPECIAL or self.group[n] in got)]
        if only:
            on = off = []
        self.set("shift", "stories", ", ".join(on) if len(on) < len(off) else "")
        self.set("shift", "skip", ", ".join(off) if len(on) >= len(off) else "")

    def turn(self, g, how):
        """The funny or the AI storylines: no, yes or only."""
        mine = {n for n in self.names if self.group[n] == g}
        if how == "only":
            if self.on - mine:
                self.before = self.on - mine
            self.on = mine
        else:
            self.on = (self.on - mine or self.before - mine) | (mine if how == "yes" else set())
        self.sync()

    def save(self):
        if not self.on:
            self.msg = "Choose at least one storyline first."
            return False
        try:
            where = config.save(self.changes, self.path, self.example)
        except config.ConfigError as e:
            self.msg = str(e)
            return False
        self.changes = {}
        self.msg = f"Saved in {where}"
        return True

    # -- screen -----------------------------------------------------------
    def put(self, y, x, s, attr=0):
        h, w = self.scr.getmaxyx()
        if 0 <= y < h and x < w - 1:
            self.scr.addnstr(y, x, s, w - 1 - x, attr)

    def frame(self, title, keys):
        h, _ = self.scr.getmaxyx()
        self.scr.erase()
        self.put(0, 2, "nightshift " + __version__, curses.A_BOLD)
        self.put(0, 20, title + ("  (not saved)" if self.changes else ""))
        self.put(h - 1, 2, keys, curses.A_DIM)
        if self.msg:
            self.put(h - 2, 2, self.msg, curses.A_BOLD)

    def key(self):
        try:
            k = self.scr.get_wch()
        except curses.error:            # a resize without a key
            return None
        if k != curses.KEY_RESIZE:
            self.msg = ""
        return k

    def rows(self, count, cur):
        """First row to show, so that the current one is in view."""
        room = max(1, self.scr.getmaxyx()[0] - 4)
        return max(0, min(cur - room // 2, count - room)), room

    def shown(self, sec, key, kind):
        v = self.get(sec, key)
        if sec == "status" and key == "items":
            return ", ".join(self.conf.status_items)
        if kind == YES:
            real = self.conf.status if key == "show" else getattr(self.conf, key)
            return "yes" if real else "no"
        if kind == GROUP:
            return getattr(self.conf, key)
        if not v:
            return DEFAULTS.get((sec, key)) or (str(getattr(self.conf, key, None) or "") if sec == "operator" else "") or "(made up)"
        return "; ".join(config.items(v, False)) if kind == "lines" else ", ".join(config.items(v)) if kind == "list" else v

    # -- input ------------------------------------------------------------
    def ask(self, y, x, text):
        """Edit one line. Returns the text, or None after Escape."""
        pos = len(text)
        curses.curs_set(1)
        try:
            while True:
                h, w = self.scr.getmaxyx()
                room = max(8, w - x - 2)
                first = max(0, pos - room + 1)
                if y < h:
                    self.scr.move(y, min(x, w - 1))
                    self.scr.clrtoeol()
                    self.put(y, x, text[first:first + room], curses.A_UNDERLINE)
                    self.scr.move(y, min(w - 1, x + pos - first))
                k = self.key()
                if k in ENTER:
                    return text.strip()
                if k == ESC:
                    return None
                if k in BACK:
                    text, pos = text[:max(0, pos - 1)] + text[pos:], max(0, pos - 1)
                elif k == curses.KEY_DC:
                    text = text[:pos] + text[pos + 1:]
                elif k == LEFT:
                    pos = max(0, pos - 1)
                elif k == RIGHT:
                    pos = min(len(text), pos + 1)
                elif k in (curses.KEY_HOME, "\x01"):
                    pos = 0
                elif k in (curses.KEY_END, "\x05"):
                    pos = len(text)
                elif k == "\x15":       # Ctrl-U
                    text, pos = text[pos:], 0
                elif isinstance(k, str) and k.isprintable():
                    text, pos = text[:pos] + k + text[pos:], pos + 1
        finally:
            curses.curs_set(0)

    # -- pages ------------------------------------------------------------
    def settings(self, title, rows):
        cur = 0
        while True:
            self.frame(title, "Up/Down  move    Enter  change    Esc  back")
            top, room = self.rows(len(rows), cur)
            for i, (sec, key, label, kind, _) in enumerate(rows[top:top + room], top):
                a = curses.A_REVERSE if i == cur else 0
                self.put(2 + i - top, 2, f" {label:<16}", a)
                self.put(2 + i - top, 20, self.shown(sec, key, kind))
            sec, key, label, kind, note = rows[cur]
            y = 2 + cur - top
            if not self.msg and note:
                self.put(self.scr.getmaxyx()[0] - 2, 2, note)
            k = self.key()
            k = KEYS.get(k, k)
            if k in (UP, DOWN):
                cur = (cur + (1 if k == DOWN else -1)) % len(rows)
            elif k in (ESC, "q", LEFT) and not (k == LEFT and isinstance(kind, tuple)):
                return
            elif k in ENTER or k in (" ", RIGHT, LEFT):
                if isinstance(kind, tuple):
                    now = kind.index(self.shown(sec, key, kind))
                    new = kind[(now + (-1 if k == LEFT else 1)) % len(kind)]
                    if kind == GROUP:
                        self.turn(key, new)
                    else:
                        self.set(sec, key, new)
                elif kind == "checks":
                    self.checks()
                else:
                    v = self.get(sec, key)
                    v = self.shown(sec, key, kind) if v or (sec, key) in DEFAULTS or sec == "operator" else ""
                    v = self.ask(y, 20, "" if v == "(made up)" else v)
                    if v is not None:
                        if kind == "list":
                            v = config.items(v)
                            v = ("\n" if len(", ".join(v)) > 60 else ", ").join(v)
                        elif kind == "lines":
                            v = "\n".join(config.items(v.replace(";", "\n"), False))
                        self.set(sec, key, v)

    def checks(self):
        """What is on the status line."""
        cur, order = 0, list(ITEMS)
        while True:
            self.frame("Status line, items", "Space  on or off    Esc  back")
            for i, n in enumerate(order):
                mark = "x" if n in self.conf.status_items else " "
                self.put(2 + i, 2, f" [{mark}] {n:<10}", curses.A_REVERSE if i == cur else 0)
            k = self.key()
            k = KEYS.get(k, k)
            if k in (UP, DOWN):
                cur = (cur + (1 if k == DOWN else -1)) % len(order)
            elif k in (ESC, "q", LEFT):
                return
            elif k == " " or k in ENTER:
                have = [n for n in ITEMS if (n in self.conf.status_items) != (n == order[cur])]
                if have:
                    self.set("status", "items", ", ".join(have))
                else:
                    self.msg = "Keep at least one. Turn the line off under 'Show'."

    def stories(self):
        rows = []
        for n in self.names:
            if not rows or self.group[rows[-1][1]] != self.group[n]:
                rows.append(("group", n))
            rows.append(("story", n))
        cur = 1
        while True:
            hours = sum(self.mins[n] for n in self.on) / 60
            self.frame(f"Storylines: {len(self.on)} of {len(self.names)}, {hours:.1f} hours",
                       "Space  on or off    a  all    n  none    p  play now    Esc  back")
            top, room = self.rows(len(rows), cur)
            for i, (what, n) in enumerate(rows[top:top + room], top):
                a = curses.A_REVERSE if i == cur else 0
                if what == "group":
                    all_ = [m for m in self.names if self.group[m] == self.group[n]]
                    got = len(self.on.intersection(all_))
                    self.put(2 + i - top, 2, f" {self.group[n].upper()}  {got}/{len(all_)} ", a | curses.A_BOLD)
                else:
                    self.put(2 + i - top, 2, f"   [{'x' if n in self.on else ' '}] {n:<13}{self.mins[n]:>3.0f} min ", a)
                    self.put(2 + i - top, 32, self.about[n])
            k = self.key()
            k = KEYS.get(k, k)
            what, n = rows[cur]
            if k in (UP, DOWN):
                cur = (cur + (1 if k == DOWN else -1)) % len(rows)
            elif k in (curses.KEY_NPAGE, curses.KEY_PPAGE):
                cur = max(0, min(len(rows) - 1, cur + (room if k == curses.KEY_NPAGE else -room)))
            elif k in (curses.KEY_HOME, curses.KEY_END):
                cur = 0 if k == curses.KEY_HOME else len(rows) - 1
            elif k in (ESC, "q", LEFT):
                return None
            elif k == "p" and what == "story":
                return n
            elif k in ("a", "n", " ") or k in ENTER:
                if k == "a":
                    self.on = set(self.names)
                elif k == "n":
                    self.on = set()
                elif what == "story":
                    self.on ^= {n}
                else:                   # a whole group: all on, or all off
                    g = {m for m in self.names if self.group[m] == self.group[n]}
                    self.on = self.on - g if g <= self.on else self.on | g
                self.sync()

    def leave(self):
        """Ask about unsaved changes. True if it is fine to quit."""
        if not self.changes:
            return True
        self.msg = "Save the changes?  y  yes    n  no    Esc  stay here"
        while True:
            self.main_page()
            k = self.key()
            if k in ("y", "Y"):
                return self.save()
            if k in ("n", "N"):
                return True
            if k == ESC:
                return False
            self.msg = "Save the changes?  y  yes    n  no    Esc  stay here"

    def main_page(self):
        cf = self.conf
        made = len([1 for s, k, *_ in PAGES[3][1] if self.get(s, k)])
        info = {
            "Storylines": f"{len(self.on)} of {len(self.names)}",
            "Shift": f"{number(cf.hours)} hours, speed {number(cf.speed)}, breaks {'on' if cf.breaks else 'off'}, windows {'on' if cf.windows else 'off'}, lock {'on' if cf.lock else 'off'}",
            "Status line": ", ".join(cf.status_items) if cf.status else "off",
            "You": f"{cf.user}@{cf.host}",
            "Work": f"{made} of {len(PAGES[3][1])} filled in, the rest is made up",
        }
        self.frame("", "Up/Down  move    Enter  choose    s  save    q  quit")
        roomy = self.scr.getmaxyx()[0] >= 15
        top, room = (0, 99) if roomy else self.rows(len(self.entries), self.cur)
        for i, n in enumerate(self.entries[top:top + room], top):
            y = 2 + i - top + (roomy and (i > 0) + (i > 5))
            self.put(y, 2, f" {n:<16}", curses.A_REVERSE if i == self.cur else 0)
            self.put(y, 20, info.get(n, ""))

    def run(self, scr):
        """Returns None to quit, "" to start the shift, or the storyline to play."""
        self.scr, self.cur = scr, 0
        self.entries = ["Start", "Storylines"] + [t for t, _ in PAGES] + ["Save", "Quit"]
        curses.curs_set(0)
        curses.use_default_colors()
        while True:
            self.main_page()
            k = self.key()
            k = KEYS.get(k, k)
            n = self.entries[self.cur]
            if k in (UP, DOWN):
                self.cur = (self.cur + (1 if k == DOWN else -1)) % len(self.entries)
            elif k == "s" or k in ENTER and n == "Save":
                self.save()
            elif k in ("q", ESC) or k in ENTER and n == "Quit":
                if self.leave():
                    return None
            elif k in ENTER or k in (" ", RIGHT):
                if n == "Start":
                    if self.on:
                        return ""
                    self.msg = "Choose at least one storyline first."
                elif n == "Storylines":
                    one = self.stories()
                    if one:
                        return one
                else:
                    self.settings(n, dict(PAGES)[n])


def show(menu):
    locale.setlocale(locale.LC_ALL, "")
    if hasattr(curses, "set_escdelay"):
        curses.set_escdelay(50)
    try:
        return curses.wrapper(menu.run)
    except KeyboardInterrupt:
        return None
    except curses.error as e:
        raise config.ConfigError(f"the menu cannot be shown in this terminal: {e}") from None
