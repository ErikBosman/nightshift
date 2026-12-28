"""Planning a night: which storylines, in what order, and what happens between."""
import time

from .engine import R, DryTerm, Shell
from .watch import WATCH, small
from .world import World

LONGEST_GAP = 12 * 60


GROUPS = {"pentest": "testing", "firmware": "testing", "fuzzing": "testing", "cluster": "testing", "capture": "forensics",
          "memory": "forensics", "incident": "defense", "puzzles": "code"}      # of the storylines in classic.py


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
    def __init__(self, sh, conf, stories, about):
        self.sh, self.conf, self.stories, self.about = sh, conf, stories, about
        self.bag, self.last, self.jobs = [], None, []
        self.cost = {n: estimate(f, conf) for n, f in stories.items()}

    def pick(self, budget):
        """Tonight's storylines. Each plays once before any repeats."""
        plan, spent = [], 0
        while True:
            if not self.bag:
                if plan:
                    return plan
                self.bag = R.sample(list(self.stories), len(self.stories))
                if len(self.bag) > 1 and self.bag[-1] == self.last:
                    self.bag.reverse()
            if plan and spent + self.cost[self.bag[-1]] > budget:
                return plan
            self.last = self.bag.pop()
            spent += self.cost[self.last]
            plan.append(self.last)

    def begin(self, plan):
        sh = self.sh
        sh.cwd = "~"
        sh.t.task = "shift"
        self.todo = [f"[ ] {self.about[n]}" for n in plan] + [f"[ ] {t}" for t in self.conf.todo]
        f = f"shift/{sh.t.fmt('%Y-%m-%d')}.md"
        sh.cmd(f"cat {f}")
        sh.out(f"# shift {sh.t.fmt('%a %e %b')}, start {sh.t.fmt('%H:%M')}\n")
        sh.lines("\n".join(self.todo))
        self.file = f

    def finish(self):
        sh = self.sh
        sh.t.task = "handover"
        sh.cwd = "~"
        sh.cmd(f"sed -i 's/^\\[ \\]/[x]/' {self.file} && tail -5 {self.file}", (4, 9))
        sh.lines("\n".join(t.replace("[ ]", "[x]") for t in self.todo[-5:]))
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
        if R.random() < .45:
            small(sh)
        if self.conf.breaks:
            sh.prompt()
            sh.wait(*((20, 75) if secs > 120 else (8, 25)))
            sh.out()
        sh.clear()
        left = secs - (sh.t.t - t0) - 20
        if left > 60:
            if not self.jobs:
                self.jobs = R.sample(WATCH, len(WATCH))
            self.jobs.pop()(sh, World(self.conf), left)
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
