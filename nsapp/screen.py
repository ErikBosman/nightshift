"""A grid of characters for programs that fill the window. Only sends what changed."""
from .engine import R, ANSI  # noqa: F401  (ANSI for users of this module)

MIN = (80, 20)


def fits(sh):
    cols, rows = sh.t.size()
    return cols >= MIN[0] and rows >= MIN[1]


class Screen:
    """draw(screen) fills an empty grid; show() puts the differences on the terminal."""

    def __init__(self, sh, draw):
        self.T, self.draw, self.old, self.dim = sh.t, draw, None, None
        self.T.fullscreen(True)
        self.T.emit("\x1b[?25l")
        self.show()

    def put(self, y, x, text, style=""):
        if 0 <= y < self.rows:
            row = self.cells[y]
            for i, ch in enumerate(text, x):
                if 0 <= i < self.cols:
                    row[i] = (ch, style)

    def fill(self, y, x, h, w, style, ch=" "):
        for r in range(y, y + h):
            self.put(r, x, ch * w, style)

    def show(self):
        dim = self.T.size()
        if dim != self.dim:
            if self.dim is not None:
                self.T.emit("\x1b[0m\x1b[H\x1b[2J")
                self.T.refresh()
            self.dim, self.old = dim, None
        self.cols, self.rows = dim
        blank = (" ", "")
        self.cells = [[blank] * self.cols for _ in range(self.rows)]
        self.draw(self)
        out = []
        for y, row in enumerate(self.cells):
            was = self.old[y] if self.old else [blank] * self.cols
            x = 0
            while x < self.cols:
                if row[x] == was[x]:
                    x += 1
                    continue
                out.append(f"\x1b[{y + 1};{x + 1}H")
                style = None
                while x < self.cols and row[x] != was[x]:
                    if row[x][1] != style:
                        style = row[x][1]
                        out.append(f"\x1b[0;{style}m" if style else "\x1b[0m")
                    out.append(row[x][0])
                    x += 1
        self.old = self.cells
        if out:
            self.T.emit("".join(out) + "\x1b[0m")

    def wait(self, a, b=None):
        """Pause, and follow a window that changes size."""
        left = R.uniform(a, b if b is not None else a * 1.4)
        while left > 0:
            step = min(1, left)
            self.T.sleep(step)
            left -= step
            if self.T.size() != self.dim:
                self.show()

    def key(self, a=.12, b=.35):
        """The result of one key press."""
        self.show()
        self.wait(a, b)

    def close(self):
        self.T.emit("\x1b[0m\x1b[?25h")
        self.T.fullscreen(False)
