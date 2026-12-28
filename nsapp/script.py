"""Storylines in plain text files (.story). GUIDE.md describes the format."""
import ast
import operator
import re
import time
import uuid

from .engine import R, c, hx
from .config import slug

TAG = re.compile(r"@\{([^{}]*)\}")
SPEC = re.compile(r"\|([<>^]?\d*(?:\.\d+)?d?)$")
COLORS = {"red": "31", "green": "32", "yellow": "33", "blue": "34", "mag": "35", "cyan": "36", "bold": "1", "dim": "2",
          "bred": "1;31", "bgreen": "1;32", "byellow": "1;33", "bblue": "1;34", "bcyan": "1;36", "inv": "7"}
UNIT = {"d": 86400, "h": 3600, "m": 60, "s": 1}
OPS = {ast.Add: operator.add, ast.Sub: operator.sub, ast.Mult: operator.mul, ast.Div: operator.truediv,
       ast.FloorDiv: operator.floordiv, ast.Mod: operator.mod}
BLOCKS = ("notes", "vim", "less", "maybe")
PLAIN = ("cd", "prompt", "secret", "wait", "pace", "rep", "bar", "think", "thought", "log", "shownotes", "abort", "let",
         "clear", "title", "about", "group", "+")


class StoryError(Exception):
    pass


def span(s):
    if not re.fullmatch(r"(\d+[dhms])+", s):
        raise ValueError(f"'{s}' is not a time span such as 3d4h")
    return sum(int(n) * UNIT[u] for n, u in re.findall(r"(\d+)([dhms])", s))


class Script:
    def __init__(self, path):
        self.path, self.title, self.about, self.group = path, "", "", "own"
        with open(path, encoding="utf-8") as f:
            rows = [(i, ln.rstrip("\n")) for i, ln in enumerate(f, 1)]
        self.ops, end = self.parse(rows, 0, False)
        for op, arg, _, _ in self.ops:
            if op in ("title", "about", "group"):
                setattr(self, op, arg)
        if not self.about:
            raise StoryError(f"{path}: missing %about line")

    def parse(self, rows, i, nested):
        ops, start = [], i
        while i < len(rows):
            no, ln = rows[i]
            i += 1
            if ln.startswith("%%"):
                continue
            if ln.startswith("$ "):
                ops.append(("$", ln[2:], no, None))
            elif ln.startswith("%"):
                word, _, arg = ln[1:].partition(" ")
                if word == "end" and nested:
                    return ops, i
                if word == "maybe":
                    body, i = self.parse(rows, i, True)
                    ops.append((word, arg, no, body))
                elif word in BLOCKS:
                    body = []
                    while i < len(rows) and rows[i][1] != "%end":
                        body.append(rows[i][1])
                        i += 1
                    if i >= len(rows):
                        raise StoryError(f"{self.path}:{no}: %{word} has no %end")
                    i += 1
                    ops.append((word, arg, no, body))
                elif word in PLAIN:
                    ops.append((word, arg, no, None))
                else:
                    raise StoryError(f"{self.path}:{no}: unknown instruction %{word}")
            else:
                ops.append(("out", ln[1:] if ln.startswith("\\") else ln, no, None))
        if nested:
            raise StoryError(f"{self.path}:{rows[start - 1][0]}: %maybe has no %end")
        return ops, i

    def __call__(self, sh, w):
        Player(self, sh, w).run(self.ops)


class Player:
    def __init__(self, script, sh, w):
        self.s, self.sh, self.w = script, sh, w
        self.think, self.abort, self.pace = (2, 7), False, 0
        self.dir = None
        v = self.v = dict(w.conf.variables)
        v.update(org=w.org, Org=w.Org, dom=w.dom, net=w.net, me=sh.user, host=sh.host, home=f"/home/{sh.user}", vpnip=w.me, lanip=w.lan,
                 nic=w.conf.interface, cpu=w.conf.cpu, fc=w.conf.fedora_release, c2=w.c2, evil=w.evil, badname=w.badname, dc=w.dc, da=w.da,
                 dbpw=w.db_pw, project=R.choice(w.projects), server=R.choice(w.servers), NB=w.org.split("-")[0].upper())
        for i in range(9):
            v[f"u{i + 1}"], v[f"p{i + 1}"] = w.users[i], w.person(i)
            v[f"first{i + 1}"] = w.person(i).split()[0]

    # -- @{...} -----------------------------------------------------------
    def calc(self, node):
        if isinstance(node, ast.Expression):
            return self.calc(node.body)
        if isinstance(node, ast.Constant) and isinstance(node.value, (int, float)):
            return node.value
        if isinstance(node, ast.Name):
            return float(self.v[node.id]) if "." in str(self.v[node.id]) else int(self.v[node.id])
        if isinstance(node, ast.BinOp) and type(node.op) in OPS:
            return OPS[type(node.op)](self.calc(node.left), self.calc(node.right))
        raise ValueError("only + - * / // % and names")

    def tag(self, m):
        body, spec = m.group(1), ""
        fm = SPEC.search(body)
        if fm:
            body, spec = body[:fm.start()], fm.group(1)
        f, _, arg = body.partition(" ")
        a, sh = arg.split(), self.sh
        if not arg and f in self.v:
            r = self.v[f]
        elif f == "int":
            r = R.randint(int(a[0]), int(a[1]))
        elif f == "float":
            r = f"{R.uniform(float(a[0]), float(a[1])):.{int(a[2]) if a[2:] else 2}f}"
        elif f == "hex":
            r = hx(int(a[0]))
        elif f == "HEX":
            r = hx(int(a[0])).upper()
        elif f == "b64":
            r = "".join(R.choice("ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz0123456789") for _ in range(int(a[0])))
        elif f == "pick":
            r = R.choice(arg.split(";"))
        elif f == "ip":
            r = f"{self.w.net}.{R.randint(20, 250)}"
        elif f == "ext":
            r = R.choice(["203.0.113.", "198.51.100.", "192.0.2."]) + str(R.randint(4, 250))
        elif f == "mac":
            r = ":".join([R.choice(["52:54:00", "3c:97:0e", "a4:bb:6d", "00:1b:21"])] + [hx(2) for _ in range(3)])
        elif f == "uuid":
            r = str(uuid.UUID(int=R.getrandbits(128), version=4))
        elif f == "user":
            r = R.choice(self.w.users)
        elif f == "now":
            r = sh.t.fmt(arg)
        elif f == "utc":
            r = time.strftime(arg, time.gmtime(sh.t.t))
        elif f == "epoch":              # a moment, for use with 'at'
            r = int(sh.t.t - span(a[0]))
        elif f in ("ago", "at"):
            when, _, fmt = arg.partition(" ")
            if f == "ago":              # odd minutes, but the same ones each time
                t = sh.t.t - span(when) - sum(map(ord, when)) * 977 % 3400
            else:
                off, _, fmt = fmt.partition(" ")
                t = float(self.v.get(when, when)) + float(self.v.get(off, off))
            r = time.strftime(fmt, time.localtime(t))
        elif f == "calc":
            r = self.calc(ast.parse(arg, mode="eval"))
            r = int(r) if r == int(r) else round(r, 2)
        elif f == "slug":
            r = slug(arg)
        elif f == "up":
            r = arg.upper()
        elif f in ("fnv", "fnvraw"):    # the key of the crackme storyline, for real
            h = 0x811C9DC5
            for b in arg.encode():
                h = ((h ^ b) * 0x1000193) & 0xFFFFFFFF
                h = (h << 5 | h >> 27) & 0xFFFFFFFF
            r = f"{h ^ 0x4E534846:08X}"
            r = r if f == "fnvraw" else f"{r[:4]}-{r[4:]}"
        elif f == "len":
            r = len(arg)
        elif f in COLORS:               # without text: until @{off}
            r = c(COLORS[f], arg) if arg else f"\x1b[{COLORS[f]}m"
        elif f == "off":
            r = "\x1b[0m"
        else:
            raise ValueError(f"unknown name '{f}'")
        if spec:
            r = format(int(r) if spec[-1] == "d" else str(r), spec)
        return str(r)

    def x(self, s):
        for _ in range(9):
            n = TAG.sub(self.tag, s)
            if n == s:
                break
            s = n
        return s

    # -- playing ----------------------------------------------------------
    def run(self, ops):
        for i, (op, arg, no, body) in enumerate(ops):
            after = ops[i + 1:i + 2]
            try:
                if op == "cd" and after and after[0][0] == "$" and re.search(r"\bcd ", after[0][1]):
                    self.dir = self.x(arg)      # takes effect once that command has run
                    continue
                self.step(op, arg, body)
            except (ValueError, KeyError, IndexError, SyntaxError, ZeroDivisionError) as e:
                raise StoryError(f"{self.s.path}:{no}: {e}") from None

    def step(self, op, arg, body):
        sh = self.sh
        if op == "out":
            sh.out(self.x(arg), self.pace)
        elif op == "$":
            sh.cmd(self.x(arg), self.think, abort=self.abort)
            self.think, self.abort, self.pace = (2, 7), False, 0
            if self.dir:
                sh.cwd, self.dir = self.dir, None
            sh.wait(.05, .4)
        elif op == "let":
            k, eq, val = arg.partition(" = ")
            if not eq:
                raise ValueError("use: %let name = value")
            val = self.x(val)
            first = val.split(" ")[0]
            known = {"int", "float", "hex", "HEX", "b64", "pick", "ip", "ext", "mac", "uuid", "user", "now", "utc", "epoch", "ago", "at", "calc", "slug", "up", "fnv"}
            self.v[k.strip()] = self.x("@{" + val + "}") if first in known else val
        elif op == "cd":
            sh.cwd = self.x(arg)
        elif op == "prompt":
            sh.remote = self.x(arg).rstrip() + " " if arg else None
        elif op == "secret":
            own = arg.startswith("[sudo]") and not sh.remote
            if not (own and sh.t.t < sh.sudo_until):    # already asked by sh.cmd
                sh.secret(self.x(arg).rstrip() + " ")
            if own:
                sh.sudo_until = sh.t.t + 300
        elif op in ("wait", "think"):
            a, b = map(float, self.x(arg).split())
            if op == "wait":
                sh.wait(a, b)
            else:
                self.think = (a, b)
        elif op == "pace":
            self.pace = float(arg)
        elif op == "abort":
            self.abort = True
        elif op == "+":
            sh.wait(.3, 1.6)
            sh.type(self.x(arg))
            sh.out()
        elif op == "rep":
            n, d, tpl = arg.split(" ", 2)
            for i in range(int(self.x(n))):
                self.v["i"] = i + 1
                sh.out(self.x(tpl), float(d))
        elif op == "bar":
            secs, tpl = arg.split(" ", 1)
            secs, p = float(secs), 0.0
            cols = sh.t.size().columns
            while True:
                self.v["pct"], self.v["blocks"] = int(p), "#" * int(p * .4) + "-" * (40 - int(p * .4))
                sh.out("\r" + self.x(tpl)[:cols - 1], end="")
                if p >= 100:
                    break
                step = R.uniform(.5, 4)
                sh.wait(step * secs / 100, step * secs / 100)
                p = min(100, p + step)
            sh.out()
        elif op == "thought":
            sh.thought(self.x(arg))
        elif op == "log":
            sh.start_notes("# " + self.x(arg))
        elif op == "notes":
            sh.notes([self.x(ln) for ln in body])
        elif op == "shownotes":
            sh.show_notes()
        elif op == "vim":
            sh.vim(self.x(arg), [self.x(ln) for ln in body])
        elif op == "less":
            sh.less(self.x(arg), [self.x(ln) for ln in body])
        elif op == "maybe":
            if R.random() < float(arg):
                self.run(body)
        elif op == "clear":
            sh.clear()
