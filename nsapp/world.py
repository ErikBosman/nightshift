"""The made-up client of one storyline: names, addresses and passwords."""
from .config import slug
from .engine import R, hx

FIRST = ["anna", "ben", "clara", "daniel", "emma", "felix", "grace", "henry", "ivy", "jack", "karen", "leo",
         "mia", "nathan", "olivia", "paul", "ruth", "simon", "tara", "victor"]
LAST = ["turner", "baker", "smith", "miller", "woods", "fox", "peters", "carter", "brewer", "hughes", "cook",
        "jacobs", "prince", "bloom", "porter", "lawson", "reeves", "marsh", "doyle", "quinn"]
ORGS = ["Brightwell", "Halvorsen", "Meridia", "Stonebridge", "Northgate", "Kestrel", "Lindqvist", "Varden",
        "Aldermoor", "Norrby", "Castellan", "Orwick", "Pellworth", "Ravensholt", "Tamarind", "Westerby"]


class World:
    def __init__(self, conf):
        self.conf = conf
        self.Org = R.choice(conf.organizations or ORGS)
        self.org = slug(self.Org)
        self.dom = self.org + (conf.domain_suffix or R.choice([".internal", ".lan", ".local"]))
        self.net = R.choice(conf.networks) if conf.networks else f"10.{R.randint(12, 240)}.{R.randint(1, 60)}"
        octs = sorted(R.sample(range(20, 240), 6))
        self.dc = f"{self.net}.{R.choice([5, 10, 11])}"
        names = ["fs01", "sql01", "portal", "print01", "wsus01", "mon01"]
        R.shuffle(names)
        self.ip = {n: f"{self.net}.{o}" for n, o in zip(names, octs)}
        self.ip["dc01"] = self.dc
        self.me = conf.vpn_ip or f"10.8.{R.randint(0, 9)}.{R.randint(2, 250)}"
        self.lan = conf.lan_ip or f"192.168.1.{R.randint(20, 200)}"
        own = R.sample(conf.names, len(conf.names))[:9]
        rest = list(zip(R.sample(FIRST, 20), R.sample(LAST, 20)))
        self.people, self.users = [], []
        for f, l in own + rest:         # own names first, topped up to nine
            u = f"{slug(f)[0]}.{slug(l)}"
            if u not in self.users and len(self.people) < 9:
                self.people.append((f, l))
                self.users.append(u)
        self.da = "adm_" + slug(self.people[0][1])
        self.db_pw = R.choice(["Harbor", "Mill", "Bridge", "Anchor"]) + str(R.randint(100, 999)) + "db"
        self.ldap_pw = f"{self.org[:3].title()}-portal!{R.randint(1000, 9999)}"
        self.sql_pw = R.choice(["Butterfly", "Liverpool", "Sunshine", "Chocolate"]) + str(R.randint(10, 99)) + "!"
        self.da_pw = R.choice(["Winter", "Autumn", "Spring"]) + "-" + str(R.randint(100, 999)) + "-" + R.choice(["Bicycle", "Lantern", "Tulip"])
        self.c2 = R.choice(["203.0.113.", "198.51.100."]) + str(R.randint(4, 250))
        self.evil = f"192.0.2.{R.randint(4, 250)}"
        self.badname = R.choice(["cdn-telemetry", "sync-metrics", "static-assets", "update-relay", "edge-cache"]) + ".example"
        self.projects = conf.projects or ["ledgerd", "tinyproxy-ng", "logsift", "paperboy"]
        self.servers = conf.servers or [f"{n}.{self.dom}" for n in ("web01", "web02", "web03", "db01", "db02", "cache01", "queue01", "mail01")]

    def person(self, i):
        f, l = self.people[i % 9]
        cap = lambda s: s if s != s.lower() else s.title()
        return f"{cap(f)} {cap(l)}"

    def fqdn(self, n):
        return f"{n}.{self.dom}"
