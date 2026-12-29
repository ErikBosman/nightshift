"""The user's configuration file: read, check, and write a first version."""
import configparser
import difflib
import getpass
import ipaddress
import os
import re
import socket
import tempfile
import unicodedata

from .status import COLORS, DEFAULT, ITEMS

DIR = os.path.join(os.environ.get("XDG_CONFIG_HOME") or os.path.expanduser("~/.config"), "nightshift")
PATH = os.path.join(DIR, "nightshift.conf")
STORY_DIR = os.path.join(DIR, "stories")

SPECIAL = {"funny": "no", "ai": "yes"}     # groups with their own setting: no, yes or only

KNOWN = {
    "operator": ["user", "host", "prompt", "cpu", "interface", "lan_ip", "vpn_ip", "fedora_release"],
    "client": ["organizations", "domain_suffix", "networks"],
    "people": ["names"],
    "personal": ["projects", "servers", "todo", "thoughts"],
    "shift": ["hours", "speed", "stories", "skip", "breaks", "windows", "lock", "funny", "ai"],
    "status": ["show", "items", "color"],
    "variables": None,
}


class ConfigError(Exception):
    pass


def slug(s):
    s = unicodedata.normalize("NFKD", s).encode("ascii", "ignore").decode().lower()
    return re.sub(r"[^a-z0-9]+", "-", s).strip("-")


def clean(s):
    """Only plain text reaches the screen: no control codes, no template marks."""
    s = "".join(ch for ch in s if ch.isprintable())
    return s.replace("«", "").replace("»", "").replace("@{", "").strip()


def items(s, commas=True):
    parts = re.split(r"[\n,]" if commas else r"\n", s)
    return [x for x in (clean(p) for p in parts) if x]


class Config:
    def __init__(self):
        self.user = clean(getpass.getuser())
        self.host = clean(socket.gethostname().split(".")[0]) or "fedora"
        self.prompt = "fedora"
        self.cpu = "AMD Ryzen 7 PRO 6850U with Radeon Graphics"
        self.interface = "wlp0s20f3"
        self.lan_ip = self.vpn_ip = None
        self.fedora_release = 43
        self.organizations, self.networks, self.names = [], [], []
        self.domain_suffix = None
        self.projects, self.servers, self.todo, self.thoughts = [], [], [], []
        self.hours, self.speed, self.breaks = 8.0, 1.0, True
        self.windows, self.lock = True, False
        self.stories, self.skip = [], []
        self.funny, self.ai = SPECIAL["funny"], SPECIAL["ai"]
        self.status, self.status_items, self.status_color = True, list(DEFAULT), "plain"
        self.variables = {}


def read(path=None):
    """The raw file at `path`, or at the default place if there is one."""
    cp = configparser.ConfigParser(interpolation=None)
    if path is None:
        if not os.path.exists(PATH):
            return cp
        path = PATH
    try:
        with open(path, encoding="utf-8") as f:
            cp.read_file(f)
    except (OSError, UnicodeDecodeError, configparser.Error) as e:
        raise ConfigError(f"cannot read {path}: {e}")
    return cp


def load(path=None):
    return check(read(path), path or PATH)


def check(cp, path):
    """The settings in a file that was read, or a ConfigError that says what is wrong."""
    cf = Config()

    def bad(sec, key, why):
        raise ConfigError(f"{path}: [{sec}] {key}: {why}")

    for sec in cp.sections():
        if sec not in KNOWN:
            hint = difflib.get_close_matches(sec, KNOWN, 1)
            raise ConfigError(f"{path}: unknown section [{sec}]" + (f", did you mean [{hint[0]}]?" if hint else ""))
        for key in cp[sec]:
            if KNOWN[sec] is not None and key not in KNOWN[sec]:
                hint = difflib.get_close_matches(key, KNOWN[sec], 1)
                bad(sec, key, "unknown setting" + (f", did you mean '{hint[0]}'?" if hint else ""))

    get = lambda sec, key: cp.get(sec, key, fallback="").strip()

    for key in ("user", "host", "prompt", "cpu", "interface"):
        v = clean(get("operator", key))
        if v:
            setattr(cf, key, v)
    for key in ("user", "host"):
        if " " in getattr(cf, key):
            bad("operator", key, "cannot contain spaces")
    for key in ("lan_ip", "vpn_ip"):
        v = get("operator", key)
        if v:
            try:
                setattr(cf, key, str(ipaddress.IPv4Address(v)))
            except ValueError:
                bad("operator", key, f"'{v}' is not an IPv4 address")
    v = get("operator", "fedora_release")
    if v:
        if not v.isdigit():
            bad("operator", "fedora_release", f"'{v}' is not a number")
        cf.fedora_release = int(v)

    cf.organizations = items(get("client", "organizations"))
    for o in cf.organizations:
        if len(slug(o)) < 3:
            bad("client", "organizations", f"'{o}' needs at least three letters or digits")
    v = clean(get("client", "domain_suffix")).lower()
    if v:
        v = "." + v.strip(".")
        if not re.fullmatch(r"(\.[a-z0-9-]+)+", v):
            bad("client", "domain_suffix", f"'{v}' is not a domain ending such as .internal")
        cf.domain_suffix = v
    for n in items(get("client", "networks")):
        try:
            net = ipaddress.IPv4Network(n, strict=False)
        except ValueError:
            bad("client", "networks", f"'{n}' is not a network such as 10.20.30.0/24")
        if net.prefixlen != 24:
            bad("client", "networks", f"'{n}' must be a /24")
        cf.networks.append(str(net.network_address).rsplit(".", 1)[0])

    for n in items(get("people", "names")):
        p = n.split()
        if len(p) < 2 or not slug(p[0]) or not slug(p[-1]):
            bad("people", "names", f"'{n}' needs a first and a last name")
        cf.names.append((p[0], " ".join(p[1:])))

    cf.projects = [x for x in map(slug, items(get("personal", "projects"))) if x]
    cf.servers = [x.lower() for x in items(get("personal", "servers"))]
    for s in cf.servers:
        if not re.fullmatch(r"[a-z0-9.-]+", s):
            bad("personal", "servers", f"'{s}' is not a host name")
    cf.todo = items(get("personal", "todo"), commas=False)
    cf.thoughts = items(get("personal", "thoughts"), commas=False)

    for key, lo, hi in (("hours", .5, 24), ("speed", .05, 100)):
        v = get("shift", key)
        if v:
            try:
                x = float(v.replace(",", "."))
            except ValueError:
                bad("shift", key, f"'{v}' is not a number")
            if not lo <= x <= hi:
                bad("shift", key, f"must be between {lo} and {hi}")
            setattr(cf, key, x)
    for key in ("breaks", "windows", "lock"):
        v = get("shift", key).lower()
        if v:
            if v not in configparser.ConfigParser.BOOLEAN_STATES:
                bad("shift", key, "must be yes or no")
            setattr(cf, key, configparser.ConfigParser.BOOLEAN_STATES[v])
    for key in SPECIAL:
        v = get("shift", key).lower()
        if v and v != "only":
            if v not in configparser.ConfigParser.BOOLEAN_STATES:
                bad("shift", key, "must be yes, no or only")
            v = "yes" if configparser.ConfigParser.BOOLEAN_STATES[v] else "no"
        setattr(cf, key, v or SPECIAL[key])
    v = get("status", "show").lower()
    if v:
        if v not in configparser.ConfigParser.BOOLEAN_STATES:
            bad("status", "show", "must be yes or no")
        cf.status = configparser.ConfigParser.BOOLEAN_STATES[v]
    v = [x.lower() for x in items(get("status", "items"))]
    for x in v:
        if x not in ITEMS:
            bad("status", "items", f"unknown item '{x}', choose from: {', '.join(ITEMS)}")
    cf.status_items = v or cf.status_items
    v = get("status", "color").lower()
    if v:
        if v not in COLORS:
            bad("status", "color", f"must be one of: {', '.join(COLORS)}")
        cf.status_color = v
    cf.stories, cf.skip = items(get("shift", "stories")), items(get("shift", "skip"))
    if cp.has_section("variables"):
        for k, v in cp["variables"].items():
            if not re.fullmatch(r"[a-z_][a-z0-9_]*", k):
                bad("variables", k, "names may only have letters, digits and _")
            cf.variables[k] = clean(v)
    return cf


def detect():
    """What this computer looks like, to pre-fill a new configuration file."""
    d = {"user": getpass.getuser(), "host": socket.gethostname().split(".")[0], "cpu": "", "interface": "", "release": ""}
    try:
        with open("/proc/cpuinfo") as f:
            d["cpu"] = next((x.split(":", 1)[1].strip() for x in f if x.startswith("model name")), "")
    except OSError:
        pass
    try:
        with open("/proc/net/route") as f:
            d["interface"] = next((x.split()[0] for x in f if x.split()[1:2] == ["00000000"]), "")
    except OSError:
        pass
    try:
        with open("/etc/os-release") as f:
            osr = dict(x.strip().split("=", 1) for x in f if "=" in x)
        if osr.get("ID") == "fedora":
            d["release"] = osr.get("VERSION_ID", "").strip('"')
    except OSError:
        pass
    return d


def init(example):
    """Write the example to the default place, with this computer's own details."""
    if os.path.exists(PATH):
        raise ConfigError(f"{PATH} already exists, not touching it")
    with open(example, encoding="utf-8") as f:
        text = f.read()
    d = detect()
    for key, val in (("user", d["user"]), ("host", d["host"]), ("cpu", d["cpu"]), ("interface", d["interface"]), ("fedora_release", d["release"])):
        if val:
            text = re.sub(rf"(?m)^#{key} = .*$", lambda m: f"{key} = {val}", text, count=1)
    os.makedirs(STORY_DIR, exist_ok=True)
    fd = os.open(PATH, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        f.write(text)
    return PATH


def edit(text, changes):
    """Put new values in the text of a configuration file, and leave the rest as it is.

    `changes` maps (section, key) to a value, or to None for the default.
    """
    lines = text.split("\n")
    while lines and not lines[-1].strip():
        lines.pop()
    head = re.compile(r"\s*\[([^]]+)\]")
    for (sec, key), val in changes.items():
        new = []
        if val is not None:
            new = [f"{key} = {val}"] if "\n" not in val else [f"{key} ="] + ["    " + x for x in val.split("\n")]
        start = next((i for i, ln in enumerate(lines) if (m := head.match(ln)) and m.group(1) == sec), None)
        if start is None:
            if new:
                lines += ["", f"[{sec}]"] + new
            continue
        end = next((i for i in range(start + 1, len(lines)) if head.match(lines[i])), len(lines))
        have = next((i for i in range(start + 1, end) if re.match(rf"{re.escape(key)}\s*[=:]", lines[i], re.I)), None)
        if have is not None:
            stop = have + 1             # indented lines belong to the value
            while stop < end and lines[stop][:1] in (" ", "\t") and lines[stop].strip():
                stop += 1
            lines[have:stop] = new
            continue
        note = next((i for i in range(start + 1, end) if re.match(rf"#\s?{re.escape(key)}\s*=", lines[i])), None)
        if note is not None:            # after the example, which can be a list
            at = note + 1
            while at < end and re.match(r"#\s{2,}\S", lines[at]):
                at += 1
        else:
            at = end
            while not lines[at - 1].strip():
                at -= 1
        lines[at:at] = new
    return "\n".join(lines) + "\n"


def save(changes, path, example):
    """Write changed settings to `path`. The old file stays if anything is wrong."""
    if path is None:
        path = PATH
        if not os.path.exists(path):
            init(example)
    path = os.path.realpath(path)
    try:
        with open(path, encoding="utf-8") as f:
            text = f.read()
        mode = os.stat(path).st_mode & 0o777
        fd, tmp = tempfile.mkstemp(dir=os.path.dirname(path), prefix=".nightshift")
        try:
            with os.fdopen(fd, "w", encoding="utf-8") as f:
                f.write(edit(text, changes))
            check(read(tmp), path)
            os.chmod(tmp, mode)
            os.replace(tmp, path)
        except BaseException:
            os.unlink(tmp)
            raise
    except OSError as e:
        raise ConfigError(f"cannot save: {e}") from None
    return path
