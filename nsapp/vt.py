"""A small terminal in memory, so that several windows can share the real one."""
import re
import unicodedata

TOKEN = re.compile(r"\x1b\[([0-9;?]*)([A-Za-z])|\x1b([78])|([\r\n\b\t])|([^\x1b\r\n\b\t]+)|\x1b")
BLANK = (" ", "")


def width(ch):
    if ch < "\u0300":
        return 1
    if unicodedata.combining(ch):
        return 0
    return 2 if unicodedata.east_asian_width(ch) in "WF" else 1


def diff(old, new):
    """What to send to turn one grid of (character, style) into another."""
    out = []
    for y, row in enumerate(new):
        was = old[y] if old else [BLANK] * len(row)
        if row == was:
            continue
        x, n = 0, len(row)
        while x < n:
            if row[x] == was[x]:
                x += 1
                continue
            if x and row[x][0] == "":           # second half of a wide character
                x -= 1
            out.append(f"\x1b[{y + 1};{x + 1}H")
            style, first = None, True
            while x < n and (first or row[x] != was[x]):
                if row[x][1] != style:
                    style = row[x][1]
                    out.append(f"\x1b[0;{style}m" if style else "\x1b[0m")
                out.append(row[x][0])
                x += 1
                first = False
    return "".join(out) + "\x1b[0m" if out else ""


class Vt:
    """Understands exactly the escape sequences that nightshift uses."""

    def __init__(self, cols, rows):
        self.cols, self.rows = cols, rows
        self.cells = [[BLANK] * cols for _ in range(rows)]
        self.x = self.y = 0
        self.style, self.saved, self.cursor = "", (0, 0, ""), True

    def resize(self, cols, rows):
        cells = [(r + [BLANK] * cols)[:cols] for r in self.cells][:rows]
        self.cells = cells + [[BLANK] * cols for _ in range(rows - len(cells))]
        self.cols, self.rows = cols, rows
        self.x, self.y = min(self.x, cols - 1), min(self.y, rows - 1)

    def down(self):
        if self.y < self.rows - 1:
            self.y += 1
        else:
            del self.cells[0]
            self.cells.append([BLANK] * self.cols)

    def feed(self, s):
        for m in TOKEN.finditer(s):
            args, op, sr, ctl, text = m.groups()
            if text:
                for ch in text:
                    w = width(ch)
                    if not w:
                        if self.x:
                            c, st = self.cells[self.y][self.x - 1]
                            self.cells[self.y][self.x - 1] = (c + ch, st)
                        continue
                    if self.x + w > self.cols:
                        self.x = 0
                        self.down()
                    row = self.cells[self.y]
                    row[self.x] = (ch, self.style)
                    if w == 2 and self.x + 1 < self.cols:
                        row[self.x + 1] = ("", self.style)
                    self.x += w
            elif ctl == "\n":
                self.x = 0
                self.down()
            elif ctl == "\r":
                self.x = 0
            elif ctl == "\b":
                self.x = max(0, min(self.x, self.cols - 1) - 1)
            elif ctl == "\t":
                self.x = min(self.cols - 1, self.x // 8 * 8 + 8)
            elif sr == "7":
                self.saved = (self.x, self.y, self.style)
            elif sr == "8":
                self.x, self.y, self.style = self.saved
                self.x, self.y = min(self.x, self.cols - 1), min(self.y, self.rows - 1)
            elif op == "m":
                if args in ("", "0"):
                    self.style = ""
                elif args.startswith("0;"):
                    self.style = args[2:]
                else:
                    self.style = f"{self.style};{args}" if self.style else args
            elif op == "H":
                y, _, x = args.partition(";")
                self.y = max(0, min(self.rows, int(y or 1)) - 1)
                self.x = max(0, min(self.cols, int(x or 1)) - 1)
            elif op == "J":
                self.cells = [[BLANK] * self.cols for _ in range(self.rows)]
            elif op == "K":
                a, b = (0, self.cols) if args == "2" else (min(self.x, self.cols), self.cols)
                self.cells[self.y][a:b] = [BLANK] * (b - a)
            elif args == "?25":
                self.cursor = op == "h"
