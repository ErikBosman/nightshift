"""What people run when nobody is looking: sl, cowsay, fortune, figlet, lolcat, cmatrix."""
import math
import textwrap

from .engine import R
from .screen import Screen, fits
from .tools import ls

FORTUNES = [
    "Have you tried turning it off and on again?", "It is not DNS. There is no way it is DNS. It was DNS.", "There is no cloud. It is just somebody else's computer.",
    "A backup that was never restored is only a hope.", "Nothing is as permanent as a temporary fix.", "The S in IoT stands for security.",
    "Works on my machine. Then we will ship your machine.", "In theory there is no difference between theory and practice. In practice there is.",
    "You have new mail. It is from cron. It is always from cron.", "Never deploy on Friday. Or do, and get to know your colleagues.",
    "The log file you need was rotated this morning.", "Today is a good day to read the manual.", "Two hard things: naming, caches, and counting from zero.",
    "Your password must contain a plot twist.", "Someone, somewhere, still runs this on a machine under a desk.", "If it is quiet, check whether the monitoring is on.",
    "The fastest code is the code that does not run. Tonight you wrote very fast code."]
COW = r"""
        \   ^__^
         \  (oo)\_______
            (__)\       )\/\
                ||----w |
                ||     ||"""
TUX = r"""
   \
    \
        .--.
       |o_o |
       |:_/ |
      //   \ \
     (|     | )
    /'\_   _/`\
    \___)=(___/"""
WORDS = {
    "it works": r"""
 _ _                        _
(_) |_  __      _____  _ __| | _____
| | __| \ \ /\ / / _ \| '__| |/ / __|
| | |_   \ V  V / (_) | |  |   <\__ \
|_|\__|   \_/\_/ \___/|_|  |_|\_\___/
""",
    "coffee": r"""
            __  __
  ___ ___  / _|/ _| ___  ___
 / __/ _ \| |_| |_ / _ \/ _ \
| (_| (_) |  _|  _|  __/  __/
 \___\___/|_| |_|  \___|\___|
""",
    "42": r"""
 _  _  ____
| || ||___ \
| || |_ __) |
|__   _/ __/
   |_||_____|
"""}
# The locomotive is that of sl. Copyright 1993,1998 Toyoda Masashi (toyoda@is.titech.ac.jp)
TRAIN = r"""
      ====        ________                ___________ 
  _D _|  |_______/        \__I_I_____===__|_________| 
   |(_)---  |   H\________/ |   |        =|___ ___|   
   /     |  |   H  |  |     |   |         ||_| |_||   
  |      |  |   H  |__--------------------| [___] |   
  | ________|___H__/__|_____/[][]~\_______|       |   
  |/ |   |-----------I_____I [][] []  D   |=======|__ """[1:].split("\n")
WHEELS = [[r"__/ =| o |=-~~\  /~~\  /~~\  /~~\ ____Y___________|__ ", r" |/-=|___|=   O=====O=====O=====O|_____/~\___/        ", r"  \_/      \__/  \__/  \__/  \__/      \_/            "],
          [r"__/ =| o |=-~~\  /~~\  /~~\  /~~\ ____Y___________|__ ", r" |/-=|___|=O=====O=====O=====O   |_____/~\___/        ", r"  \_/      \__/  \__/  \__/  \__/      \_/            "],
          [r"__/ =| o |=-O=====O=====O=====O \ ____Y___________|__ ", r" |/-=|___|=    ||    ||    ||    |_____/~\___/        ", r"  \_/      \__/  \__/  \__/  \__/      \_/            "],
          [r"__/ =| o |=-~O=====O=====O=====O\ ____Y___________|__ ", r" |/-=|___|=    ||    ||    ||    |_____/~\___/        ", r"  \_/      \__/  \__/  \__/  \__/      \_/            "]]
COAL = r"""
                              
                              
    _________________         
   _|                \_____A  
 =|                        |  
 -|                        |  
__|________________________|_ 
|__________________________|_ 
   |_D__D__D_|  |_D__D__D_|   
    \_/   \_/    \_/   \_/    """[1:].split("\n")
SMOKE = [["(@@@)", "(  )", "(@)", "( )", "@", "O", "."], ["(   )", "(@@)", "( )", "(@)", "O", "@", "."]]


def bubble(text):
    rows = textwrap.wrap(text, 38)
    w = max(map(len, rows))
    edge = [("<", ">")] if len(rows) == 1 else [("/", "\\")] + [("|", "|")] * (len(rows) - 2) + [("\\", "/")]
    return "\n".join([" " + "_" * (w + 2)] + [f"{a} {t:<{w}} {b}" for t, (a, b) in zip(rows, edge)] + [" " + "-" * (w + 2)])


def rainbow(text):
    """lolcat"""
    seed, out = R.uniform(0, 60), []
    for y, ln in enumerate(text.split("\n")):
        s = ""
        for x, ch in enumerate(ln):
            a = .1 * (seed + y * 3 + x / 1.5)
            r, g, b = (int(math.sin(a + k * 2.094) * 127 + 128) for k in range(3))
            s += ch if ch == " " else f"\x1b[38;5;{16 + 36 * (r * 6 // 256) + 6 * (g * 6 // 256) + b * 6 // 256}m{ch}"
        out.append(s + "\x1b[0m")
    return "\n".join(out)


def cowsay(sh):
    tux, lol = R.random() < .3, R.random() < .35
    text = bubble(R.choice(FORTUNES)) + (TUX if tux else COW)
    sh.cmd("fortune | cowsay" + (" -f tux" if tux else "") + (" | lolcat" if lol else ""))
    sh.wait(.05, .2)
    sh.out(rainbow(text) if lol else text)
    sh.wait(3, 8)


def fortune(sh):
    for _ in range(R.randint(1, 3)):
        sh.cmd("fortune", (3, 7))
        sh.out(R.choice(FORTUNES))
    sh.wait(2, 5)


def figlet(sh):
    word = R.choice(list(WORDS))
    lol = R.random() < .6
    sh.cmd(f"figlet {word}" + (" | lolcat" if lol else ""))
    sh.out(rainbow(WORDS[word].strip("\n")) if lol else WORDS[word].strip("\n"))
    sh.wait(3, 8)


def sl(sh):
    """Typed instead of ls, of course."""
    if not fits(sh):
        return fortune(sh)
    sh.cmd("sl", (.8, 2))
    x, puffs = [sh.t.size().columns], []

    def draw(s):
        top = s.rows // 2 - 2
        for y, body in enumerate(TRAIN + WHEELS[x[0] // 2 % 4]):
            s.put(top + y, x[0], body + COAL[y])
        for px, age, kind in puffs:
            step = min(6, age // 5)
            s.put(top - 1 - min(6, age // 6), px + age // 3, SMOKE[kind][step])

    s = Screen(sh, draw)
    while x[0] > -86:
        x[0] -= 1
        if x[0] % 4 == 0:
            puffs.append([x[0] + 7, 0, x[0] // 4 % 2])
        for p in puffs:
            p[1] += 1
        puffs[:] = [p for p in puffs if p[1] < 44]
        s.show()
        sh.t.sleep(.04)
    s.close()
    if R.random() < .5:
        sh.thought(R.choice(["ls. i meant ls", "every single time", "choo choo"]))
    ls(sh)


def cmatrix(sh, secs=None):
    if not secs and not fits(sh):
        return figlet(sh)
    chars = "".join(chr(i) for i in range(33, 123))
    drops, grid = {}, {}

    def draw(s):
        for (y, x), (ch, st) in grid.items():
            s.put(y, x, ch, st)

    sh.cmd("cmatrix")
    s, end = Screen(sh, draw), sh.t.t + (secs or R.uniform(12, 25))
    while sh.t.t < end:
        for x in range(0, s.cols, 2):
            if x not in drops and R.random() < .04:
                drops[x] = [0, R.randint(5, max(6, s.rows - 3))]
            if x in drops:
                y, n = drops[x]
                if y:
                    grid[y - 1, x] = (grid.get((y - 1, x), "x")[0], R.choice(["32", "32", "1;32"]))
                grid[y, x] = (R.choice(chars), "1;37")
                grid.pop((y - n, x), None)
                drops[x][0] += 1
                if y - n > s.rows:
                    del drops[x]
        s.show()
        sh.t.sleep(.06)
    s.close()


FUN = [sl, cowsay, figlet, cmatrix, fortune]
