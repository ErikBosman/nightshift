"""Planning a night: which storylines, in what order, and what happens between."""
import time

from .config import SPECIAL
from .engine import R, DryTerm, Shell
from .fun import FUN
from .screen import fits
from .tools import MONITORS, TOOLS
from .watch import WATCH, small
from .world import World

LONGEST_GAP = 12 * 60


GROUPS = {"pentest": "testing", "firmware": "testing", "fuzzing": "testing", "cluster": "testing", "capture": "forensics",
          "memory": "forensics", "incident": "defense", "puzzles": "code"}      # of the storylines in classic.py


def wanted(group, conf, expand):
    """The storylines that these settings ask for, in no particular order."""
    only = [g for g in SPECIAL if getattr(conf, g) == "only"]
    if only:
        names = [n for n in group if group[n] in only]
    elif conf.stories:                  # named, so no other setting matters
        names = expand(conf.stories)
    else:
        names = [n for n in group if getattr(conf, group[n], "yes") != "no" or group[n] not in SPECIAL]
    skip = expand(conf.skip)
    return [n for n in names if n not in skip]


def estimate(story, conf):
    """How long a storyline takes, by playing it silently at full speed."""
    state = R.getstate()
    term = DryTerm()
    try:
        story(Shell(term, conf), World(conf))
    finally:
        R.setstate(state)
    return term.t - term.start


class Night:
    def __init__(self, sh, conf, stories, about, order=None):
        self.sh, self.conf, self.stories, self.about = sh, conf, stories, about
        self.order = order              # lists of names to play in this order, or None for any order
        self.bag, self.last, self.decks = [], None, {}
        self.cost = {n: estimate(f, conf) for n, f in stories.items()}

    def pick(self, budget):
        """Tonight's storylines. Each plays once before any repeats."""
        plan, spent = [], 0
        while True:
            if not self.bag:
                if plan:
                    return plan
                self.bag = self.shuffle()
                if not self.order and len(self.bag) > 1 and self.bag[-1] == self.last:
                    self.bag.reverse()
            if plan and spent + self.cost[self.bag[-1]] > budget:
                return plan
            self.last = self.bag.pop()
            spent += self.cost[self.last]
            plan.append(self.last)

    def shuffle(self):
        """All storylines, the next one last."""
        if not self.order:
            return R.sample(list(self.stories), len(self.stories))
        names = [n for some in self.order for n in R.sample(some, len(some))]
        return [n for n in dict.fromkeys(names) if n in self.stories][::-1]

    def deal(self, name, cards):
        """One of the cards; all of them come by before any returns."""
        if not self.decks.get(name):
            self.decks[name] = R.sample(cards, len(cards))
        return self.decks[name].pop()

    def begin(self, plan):
        sh = self.sh
        sh.cwd = "~"
        sh.t.task = "shift"
        self.done = [f"[x] {self.about[n]}" for n in plan]
        self.file = f"shift/{sh.t.fmt('%Y-%m-%d')}.md"
        if self.conf.todo:              # only what the user filled in, not what is coming
            sh.cmd("cat todo.md")
            sh.lines("\n".join(f"[ ] {t}" for t in self.conf.todo))
        if fits(sh):
            self.deal("start", TOOLS[:3])(sh, World(self.conf))
        else:
            small(sh)

    def finish(self):
        sh = self.sh
        sh.t.task = "handover"
        sh.cwd = "~"
        sh.cmd(f"tail -5 {self.file}", (4, 9))
        sh.lines("\n".join(self.done[-5:]))
        sh.cmd("git -C shift commit -qam 'handover' && git -C shift push -q", (4, 9))
        sh.wait(1.5, 4)
        sh.thought("done. coffee")
        sh.prompt()
        sh.wait(60, 120)
        sh.out()
        sh.clear()

    def between(self, secs):
        sh = self.sh
        t0 = sh.t.t
        sh.cwd, sh.remote = "~", None
        sh.cmd("cd")
        if self.conf.thoughts and R.random() < .5:
            sh.thought(R.choice(self.conf.thoughts))
        what = R.random()
        if what < .25:
            small(sh)
        elif what < .6 and secs > 90 and fits(sh):
            self.deal("tools", TOOLS)(sh, World(self.conf))
        elif what < .75 and secs > 60:
            self.deal("fun", FUN)(sh)
        if self.conf.breaks:
            sh.prompt()
            sh.wait(*((20, 75) if secs > 120 else (8, 25)))
            sh.out()
        sh.clear()
        left = secs - (sh.t.t - t0) - 20
        if left > 60:
            self.deal("jobs", WATCH + MONITORS if fits(sh) else WATCH)(sh, World(self.conf), left)
            sh.wait(3, 9)
            sh.clear()

    def run(self):
        sh = self.sh
        while True:
            goal = self.conf.hours * 3600
            plan = self.pick(goal * .8)
            t0 = sh.t.t
            self.begin(plan)
            for i, name in enumerate(plan):
                sh.t.task = f"{name} {i + 1}/{len(plan)}"
                self.stories[name](sh, World(self.conf))
                sh.t.task = f"{i + 1}/{len(plan)}"
                rest = plan[i + 1:]
                spare = goal - (sh.t.t - t0) - sum(self.cost[n] for n in rest)
                gap = spare / (len(rest) + 1)
                self.between(max(30, min(LONGEST_GAP, gap * R.uniform(.7, 1.3) if rest else gap)))
            self.finish()
