"""Long-running jobs between the storylines: logs, builds, backups, scans.

Every function runs for roughly the number of seconds it is given.
"""
import time

from .engine import R, c, dur, hx
from .classic import fuzz_run

WATCH = []


def watch(f):
    WATCH.append(f)
    return f


def loop(sh, secs, lo, hi, f):
    """Call f(elapsed) at irregular moments, with quiet spells and bursts."""
    t0, burst = sh.t.t, 0
    while sh.t.t - t0 < secs:
        if burst:
            burst -= 1
            sh.wait(lo * .1, lo * .5)
        else:
            sh.wait(lo, hi)
            if R.random() < .12:
                burst = R.randint(3, 14)
            elif R.random() < .06:
                sh.wait(hi, hi * 4)
        f(sh.t.t - t0)


def stop(sh):
    sh.wait(1, 3)
    sh.out("^C")


def ext():
    return R.choice(["203.0.113.", "198.51.100.", "192.0.2."]) + str(R.randint(4, 250))


@watch
def journal(sh, w, secs):
    srv = [s.split(".")[0] for s in w.servers]
    sh.cmd(f"ssh log.{w.dom} journalctl -f -n 5 --merge -p info", (3, 8))
    sh.wait(.6, 1.5)
    bad = ext()

    def line(_):
        h, pid = R.choice(srv), R.randint(900, 99000)
        u, ip = R.choice(w.users), f"{w.net}.{R.randint(20, 250)}"
        m = R.choice([
            lambda: f"sshd-session[{pid}]: Accepted publickey for {u} from {ip} port {R.randint(33000, 60999)} ssh2: ED25519 SHA256:{hx(20)}",
            lambda: f"sshd-session[{pid}]: Invalid user {R.choice(['admin', 'test', 'oracle', 'ubuntu', 'git', 'pi'])} from {bad} port {R.randint(33000, 60999)}",
            lambda: f"sshd-session[{pid}]: Connection closed by invalid user admin {bad} port {R.randint(33000, 60999)} [preauth]",
            lambda: f"systemd[1]: Started session-{R.randint(100, 9999)}.scope - Session {R.randint(100, 9999)} of User {u}.",
            lambda: f"systemd[1]: {R.choice(['logrotate', 'dnf-makecache', 'fstrim', 'sysstat-collect', 'certbot-renew'])}.service: Deactivated successfully.",
            lambda: f"CROND[{pid}]: (root) CMD (/usr/lib64/sa/sa1 1 1)",
            lambda: f"chronyd[{R.randint(600, 900)}]: Selected source {ext()} (pool.ntp.org)",
            lambda: f"kernel: nft-drop: IN=eth0 OUT= MAC={hx(12)} SRC={ext()} DST={ip} LEN=44 TOS=0x00 TTL={R.randint(38, 244)} ID={R.randint(1, 65000)} PROTO=TCP SPT={R.randint(1024, 65000)} DPT={R.choice([22, 23, 445, 3389, 5060, 8080, 8443])} WINDOW=1024 SYN",
            lambda: f"postfix/smtpd[{pid}]: connect from mail-{R.randint(10, 99)}.example[{ext()}]",
            lambda: f"postfix/qmgr[1892]: {hx(10).upper()}: from=<{u}@{w.dom}>, size={R.randint(900, 90000)}, nrcpt=1 (queue active)",
            lambda: f"sudo[{pid}]: {u} : TTY=pts/0 ; PWD=/home/{u} ; USER=root ; COMMAND=/usr/bin/systemctl status {R.choice(['nginx', 'postgresql', 'redis', 'haproxy'])}",
            lambda: f"haproxy[{R.randint(1000, 1999)}]: Server app/{h} is UP, reason: Layer7 check passed, code: 200, check duration: {R.randint(1, 30)}ms.",
        ])()
        s = f"{sh.t.fmt('%b %d %H:%M:%S')} {h} {m}"
        sh.out(c("1", s) if "Invalid user" in s else s)

    for _ in range(5):
        line(0)
    loop(sh, secs, .5, 3.2, line)
    stop(sh)


@watch
def access(sh, w, secs):
    host = w.servers[0]
    sh.cmd(f"ssh {host} tail -f /var/log/nginx/access.log | grep -v healthz", (3, 8))
    sh.wait(.5, 1.2)
    paths = ["/", "/login", "/api/v1/orders", "/api/v1/orders/%d", "/api/v1/customers/%d", "/static/app.%d.js", "/static/site.css",
             "/favicon.ico", "/search?q=%d", "/cart", "/api/v1/session", "/img/product-%d.webp", "/docs/faq", "/robots.txt"]
    probes = ["/wp-login.php", "/.env", "/.git/config", "/phpmyadmin/", "/admin.php", "/server-status", "/actuator/health", "/cgi-bin/luci"]
    agents = ["Mozilla/5.0 (X11; Fedora; Linux x86_64; rv:146.0) Gecko/20100101 Firefox/146.0",
              "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/143.0.0.0 Safari/537.36",
              "Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Mobile/15E148 Safari/604.1"]

    def line(_):
        if R.random() < .1:
            ip, p, st, sz, ua = ext(), R.choice(probes), 404, 153, R.choice(["curl/8.5.0", "python-requests/2.32.3", "Go-http-client/1.1", "-"])
        else:
            ip, p, ua = ext(), R.choice(paths), R.choice(agents)
            p = p % R.randint(1000, 99999) if "%d" in p else p
            st = R.choices([200, 304, 302, 401, 499, 502], [80, 10, 5, 3, 1, 1])[0]
            sz = 0 if st in (304, 499) else R.randint(140, 48000)
        m = "POST" if p in ("/login", "/api/v1/session", "/api/v1/orders") and R.random() < .6 else "GET"
        sh.out(f'{ip} - - [{sh.t.fmt("%d/%b/%Y:%H:%M:%S %z")}] "{m} {p} HTTP/2.0" {st} {sz} "-" "{ua}"')

    loop(sh, secs, .25, 1.9, line)
    stop(sh)


@watch
def packets(sh, w, secs):
    sh.cmd(f"sudo tcpdump -ni {sh.conf.interface} 'not port 22'", (3, 8))
    sh.wait(.3, .6)
    sh.out(f"dropped privs to tcpdump\ntcpdump: verbose output suppressed, use -v[v]... for full protocol decode\nlistening on {sh.conf.interface}, link-type EN10MB (Ethernet), snapshot length 262144 bytes")
    gw = w.lan.rsplit(".", 1)[0] + ".1"
    n = [0]
    peers = [ext() for _ in range(5)]
    seq = {p: 1 for p in peers}

    def line(_):
        n[0] += 1
        ts = sh.t.fmt("%H:%M:%S") + f".{int(sh.t.t % 1 * 1e6):06d}"
        k = R.random()
        if k < .62:
            p = R.choice(peers)
            sp = 40000 + int(p.split(".")[3]) * 41
            ln = R.choice([0, 0, 39, 517, 1208, 1448])
            a = seq[p]
            if ln and R.random() < .7:
                sh.out(f"{ts} IP {p}.443 > {w.lan}.{sp}: Flags [P.], seq {a}:{a + ln}, ack {R.randint(1, 4000)}, win {R.randint(200, 600)}, options [nop,nop,TS val {R.randint(10 ** 8, 4 * 10 ** 9)} ecr {R.randint(10 ** 8, 4 * 10 ** 9)}], length {ln}")
                seq[p] += ln
            else:
                sh.out(f"{ts} IP {w.lan}.{sp} > {p}.443: Flags [.], ack {a}, win {R.randint(500, 3000)}, options [nop,nop,TS val {R.randint(10 ** 8, 4 * 10 ** 9)} ecr {R.randint(10 ** 8, 4 * 10 ** 9)}], length 0")
        elif k < .78:
            q, sp = R.choice(["fedoraproject.org", "mirrors.fedoraproject.org", w.servers[-1], "ntp.example", w.badname]), R.randint(33000, 60999)
            i = R.randint(1, 65000)
            sh.out(f"{ts} IP {w.lan}.{sp} > {gw}.53: {i}+ A? {q}. ({len(q) + 18})")
            sh.wait(.01, .03)
            sh.out(f"{sh.t.fmt('%H:%M:%S')}.{int(sh.t.t % 1 * 1e6):06d} IP {gw}.53 > {w.lan}.{sp}: {i} 1/0/0 A {ext()} ({len(q) + 34})")
        elif k < .88:
            sh.out(f"{ts} ARP, Request who-has {gw} tell {w.lan.rsplit('.', 1)[0]}.{R.randint(2, 250)}, length 46")
        elif k < .95:
            sh.out(f"{ts} IP {w.lan.rsplit('.', 1)[0]}.{R.randint(2, 250)}.5353 > 224.0.0.251.5353: 0 PTR (QM)? _{R.choice(['ipp', 'googlecast', 'airplay', 'smb'])}._tcp.local. (40)")
        else:
            sh.out(f"{ts} IP6 fe80::{hx(4)}:{hx(4)}:{hx(4)}:{hx(4)} > ff02::1:ff{hx(2)}:{hx(4)}: ICMP6, neighbor solicitation, who has fe80::{hx(4)}:{hx(4)}:{hx(4)}:{hx(4)}, length 32")

    loop(sh, secs, .15, 1.6, line)
    stop(sh)
    sh.out(f"{n[0]} packets captured\n{n[0]} packets received by filter\n0 packets dropped by kernel")


@watch
def build(sh, w, secs):
    p = R.choice(w.projects)
    sh.cwd = f"~/src/{p}"
    sh.cmd("cmake -S . -B build -G Ninja && ninja -C build", (3, 8))
    sh.wait(.4, 1)
    for ln in ("The C compiler identification is GNU 15.2.1", "The CXX compiler identification is GNU 15.2.1", "Detecting C compiler ABI info",
               "Detecting C compiler ABI info - done", "Check for working C compiler: /usr/bin/cc - skipped", "Detecting CXX compiler ABI info",
               "Detecting CXX compiler ABI info - done", "Found OpenSSL: /usr/lib64/libcrypto.so (found version \"3.5.4\")", "Found ZLIB: /usr/lib64/libz.so (found version \"1.3.1\")",
               "Looking for pthread_create", "Looking for pthread_create - found", "Performing Test HAVE_STACK_PROTECTOR", "Performing Test HAVE_STACK_PROTECTOR - Success",
               "Configuring done (2.1s)", "Generating done (0.1s)", f"Build files have been written to: /home/{sh.user}/src/{p}/build"):
        sh.out("-- " + ln, .15)
    sh.out("ninja: Entering directory `build'")
    dirs = ["core", "net", "crypto", "storage", "http", "util", "auth", "queue", "cli", "json", "proto"]
    noun = ["buffer", "socket", "session", "parser", "router", "cache", "token", "index", "reader", "writer", "config", "logger", "timer", "stream", "handler",
            "digest", "cipher", "record", "journal", "pool", "worker", "event", "header", "cookie", "lexer", "arena", "mutex", "signal"]
    files = [f"{d}/{n}{s}" for d in dirs for n in noun for s in ("", "_impl")]
    R.shuffle(files)
    total = max(40, min(len(files), int(secs / R.uniform(.9, 1.3))))
    step = secs / total
    for i, f in enumerate(files[:total], 1):
        sh.wait(step * .1, step * 1.9)
        lib = f.split("/")[0]
        if i == total:
            sh.out(f"[{i}/{total}] Linking CXX executable bin/{p}")
        elif i % 37 == 0:
            sh.out(f"[{i}/{total}] Linking CXX static library lib/lib{p}_{lib}.a")
        else:
            sh.out(f"[{i}/{total}] Building CXX object src/{lib}/CMakeFiles/{p}_{lib}.dir/{f.split('/')[1]}.cpp.o")
            if R.random() < .018:
                n, col = R.randint(20, 900), R.randint(9, 40)
                sh.out(f"{c('1', f'/home/{sh.user}/src/{p}/src/{f}.cpp:{n}:{col}:')} {c('1;35', 'warning:')} unused variable '{c('1', 'rc')}' [{c('1;35', '-Wunused-variable')}]\n  {n} |     int {c('1;35', 'rc')} = {f.split('/')[1]}_flush(ctx);\n      |         {c('1;35', '^~')}")
    sh.cwd = "~"


@watch
def tests(sh, w, secs):
    p = R.choice(w.projects)
    sh.cwd = f"~/src/{p}"
    sh.cmd("python3 -m pytest -v", (3, 8))
    sh.wait(.8, 2)
    mods = ["api", "auth", "cache", "cli", "config", "crypto", "export", "import", "journal", "models", "parser", "queue", "rates", "retry", "schema", "search", "session", "storage"]
    acts = ["empty_input", "unicode", "roundtrip", "rejects_bad_token", "expired", "retries_on_timeout", "keeps_order", "large_file", "partial_write", "permission_denied",
            "concurrent_writers", "null_byte", "missing_key", "duplicate_key", "negative_offset", "resume", "idempotent", "leap_second", "defaults", "clock_skew"]
    names = [f"tests/test_{m}.py::test_{a}" for m in mods for a in R.sample(acts, 16)]
    n = max(30, min(len(names), int(secs / R.uniform(.8, 1.4))))
    names = names[:n]
    cols = min(sh.t.size().columns, 160)
    sh.out(c("1", " test session starts ".center(cols, "=")))
    sh.out(f"platform linux -- Python 3.14.2, pytest-8.4.2, pluggy-1.6.0 -- /usr/bin/python3\ncachedir: .pytest_cache\nrootdir: /home/{sh.user}/src/{p}\nconfigfile: pyproject.toml\n{c('1', f'collected {n} items')}\n")
    t0, skips = sh.t.t, 0
    for i, x in enumerate(names, 1):
        sh.wait(secs / n * .1, secs / n * 1.9)
        skip = R.random() < .015
        skips += skip
        word = "SKIPPED (needs network)" if skip else "PASSED"
        pad = max(1, cols - len(x) - len(word) - 8)
        sh.out(f"{x} {c('33' if skip else '32', word)}{' ' * pad}{c('32', f'[{i * 100 // n:>3}%]')}")
    msg = f" {n - skips} passed, {skips} skipped in {sh.t.t - t0:.2f}s ({dur(sh.t.t - t0)}) "
    sh.out("\n" + c("32", msg.center(cols, "=")))
    sh.cwd = "~"


@watch
def fleet(sh, w, secs):
    hosts = w.servers[:10]
    sh.cwd = "~/ansible"
    sh.cmd("ansible-playbook -i inventory/production site.yml --diff", (3, 8))
    sh.wait(1, 3)
    cols = min(sh.t.size().columns, 150)
    head = lambda s: sh.out("\n" + f"{s} ".ljust(cols, "*"))
    tasks = ["Gathering Facts", "common : Install base packages", "common : Set timezone", "common : Configure chrony", "common : Deploy sshd_config", "common : Remove unused accounts",
             "common : Deploy sudoers", "common : Enable automatic security updates", "firewall : Install nftables", "firewall : Deploy ruleset", "firewall : Validate ruleset",
             "monitoring : Create node_exporter user", "monitoring : Install node_exporter", "monitoring : Deploy unit file", "monitoring : Enable service",
             "logging : Install rsyslog", "logging : Forward to central log host", "logging : Limit journal size", "audit : Install audit", "audit : Deploy rules", "audit : Load rules",
             "tls : Copy CA bundle", "tls : Check certificate expiry", "backup : Install borg", "backup : Deploy backup script", "backup : Schedule backup timer", "backup : Test repository access"]
    n = max(4, min(len(tasks), int(secs / (len(hosts) * 1.3 + 3))))
    stat = {h: [0, 0] for h in hosts}
    head("PLAY [all]")
    for t in tasks[:n]:
        head(f"TASK [{t}]")
        for h in R.sample(hosts, len(hosts)):
            sh.wait(secs / n / len(hosts) * .2, secs / n / len(hosts) * 1.7)
            ch = t != "Gathering Facts" and R.random() < .07
            stat[h][0] += 1
            stat[h][1] += ch
            if ch and "Deploy" in t:
                sh.out(f"--- before\n+++ after\n@@ -1,4 +1,4 @@\n # managed by ansible\n{c('31', '-# generated 2026-09')}\n{c('32', '+# generated ' + sh.t.fmt('%Y-%m'))}\n")
            sh.out(c("33", f"changed: [{h}]") if ch else c("32", f"ok: [{h}]"))
    head("PLAY RECAP")
    W = max(map(len, hosts)) + 1
    for h in hosts:
        ok, ch = stat[h]
        sh.out(f"{c('33' if ch else '32', h.ljust(W))}: {c('32', f'ok={ok:<4}')} {c('33' if ch else '0', f'changed={ch:<4}')} unreachable=0    failed=0    skipped=0    rescued=0    ignored=0")
    sh.cwd = "~"


@watch
def backup(sh, w, secs):
    srv = R.choice(w.servers)
    sh.cmd(f"rsync -aHv --delete --info=progress2 --info=name0 {srv}:/srv/ /mnt/backup/{srv.split('.')[0]}/", (3, 8))
    sh.wait(1, 3)
    sh.out("receiving incremental file list")
    t0, total, files = sh.t.t, R.randint(20, 90) * 10 ** 9, R.randint(40000, 190000)
    while True:
        el = min(secs, sh.t.t - t0)
        p = el / secs
        x = int(files * p)
        left = int(secs - el)
        sh.out(f"\r{int(total * p):>18,} {int(p * 100):>3}% {total / secs / 1e6 * R.uniform(.9, 1.1):>7.2f}MB/s {dur(left if p < 1 else el):>10}" + (f" (xfr#{x}, {'ir' if p < .3 else 'to'}-chk={files - x}/{files})" if x else ""), end="")
        if p >= 1:
            break
        sh.wait(.9, 1.1)
    sh.out(f"\n\nsent {files * 21:,} bytes  received {total + files * 60:,} bytes  {total / secs:,.2f} bytes/sec\ntotal size is {total * 3:,}  speedup is {3 * total / (total + files * 81):.2f}")


@watch
def upgrade(sh, w, secs):
    fc = f"fc{sh.conf.fedora_release}"
    sh.cmd("sudo dnf upgrade --refresh", (3, 8))
    sh.wait(.5, 1)
    sh.out("Updating and loading repositories:")
    for r, k in ((f" Fedora {sh.conf.fedora_release} - x86_64 - Updates", 9.1), (f" Fedora {sh.conf.fedora_release} - x86_64", 28.4), (" RPM Fusion Free - Updates", 1.2)):
        sh.wait(.8, 2.5)
        sh.out(f"{r:<62}100% | {R.uniform(2, 11):>5.1f} MiB/s | {k:>5.1f} MiB |  00m0{R.randint(1, 4)}s")
    sh.out("Repositories loaded.")
    base = ["bash", "bind-libs", "bluez", "btrfs-progs", "coreutils", "cups", "curl", "dbus-broker", "dracut", "e2fsprogs", "expat", "firefox", "flatpak", "fwupd", "gdb", "git-core", "glib2",
            "glibc", "gnome-shell", "gnutls", "gtk4", "grub2-tools", "iproute", "kernel-core", "kernel-modules", "libarchive", "libcurl", "libreoffice-core", "libxml2", "llvm-libs", "mesa-dri-drivers",
            "mutter", "NetworkManager", "nss", "openssl-libs", "pam", "pipewire", "podman", "python3-libs", "qemu-kvm-core", "rpm", "selinux-policy", "sqlite-libs", "sudo", "systemd", "vim-enhanced", "xz-libs"]
    n = max(10, min(len(base), int(secs / 6)))
    pk = sorted(R.sample(base, n), key=str.lower)
    ver = {p: f"{R.randint(1, 60)}.{R.randint(0, 20)}.{R.randint(0, 9)}-{R.randint(1, 5)}.{fc}" for p in pk}
    size = {p: R.uniform(.1, 60) for p in pk}
    sh.out(f"{'Package':<26}{'Arch':<8}{'Version':<24}{'Repository':<14}{'Size':>10}\n{c('1', 'Upgrading:')}")
    for p in pk:
        sh.out(f" {c('32', p.ljust(25))}x86_64  {ver[p]:<24}updates    {size[p]:>9.1f} MiB", .01)
    sh.out(f"\nTransaction Summary:\n Upgrading: {n:>8} packages\n\nTotal size of inbound packages is {sum(size.values()) / 3:.0f} MiB. Need to download {sum(size.values()) / 3:.0f} MiB.")
    sh.out("Is this ok [y/N]: ", end="")
    sh.wait(4, 10)
    sh.type("y")
    sh.out()
    slot = secs / (n * 2.4)
    for i, p in enumerate(R.sample(pk, n), 1):
        sh.wait(slot * .3, slot * 1.4)
        sh.out(f"[{i:>2}/{n}] {(p + '-0:' + ver[p] + '.x86_64')[:52]:<54}100% | {R.uniform(2, 24):>5.1f} MiB/s | {size[p] / 3:>5.1f} MiB |  00m0{R.randint(0, 4)}s")
    sh.out("-" * 88 + "\nRunning transaction")
    for i, p in enumerate(["Verify package files", "Prepare transaction"] + ["Upgrading " + p for p in pk] + ["Removing " + p for p in pk[::3]], 1):
        sh.wait(slot * .2, slot * 1.6)
        sh.out(f"[{i:>3}/{n + 2 + len(pk[::3])}] {p[:52]:<53}100% | {R.uniform(5, 300):>5.1f} MiB/s | {R.uniform(1, 60):>5.1f} MiB |  00m0{R.randint(0, 3)}s")
    sh.out("Complete!")


@watch
def alerts(sh, w, secs):
    sh.cmd(f"ssh ids.{w.dom} tail -f /var/log/suricata/fast.log", (3, 8))
    sh.wait(.6, 1.4)
    sig = [("1:2210054:1", "SURICATA STREAM excessive retransmissions", "Generic Protocol Command Decode", 3), ("1:2001219:20", "ET SCAN Potential SSH Scan", "Attempted Information Leak", 2),
           ("1:2013028:7", "ET POLICY curl User-Agent Outbound", "Attempted Information Leak", 2), ("1:2002911:6", "ET SCAN Potential VNC Scan 5900-5920", "Attempted Information Leak", 2),
           ("1:2024364:5", "ET SCAN Possible Nmap User-Agent Observed", "Web Application Attack", 1), ("1:2027865:4", "ET INFO Observed DNS Query to .cloud TLD", "Potentially Bad Traffic", 2),
           ("1:2402000:7241", "ET DROP Dshield Block Listed Source group 1", "Misc Attack", 2), ("1:2260002:1", "SURICATA Applayer Detect protocol only one direction", "Generic Protocol Command Decode", 3),
           ("1:9000017:2", f"LOCAL connection to {w.badname}", "A Network Trojan was detected", 1)]

    def line(_):
        s = R.choices(sig, [6, 5, 3, 2, 2, 3, 8, 4, 1])[0]
        out = "Outbound" in s[1] or "LOCAL" in s[1]
        a, b = f"{w.net}.{R.randint(20, 250)}:{R.randint(33000, 60999)}", f"{ext()}:{R.choice([443, 80])}"
        if not out:
            a, b = f"{ext()}:{R.randint(1024, 65000)}", f"{w.net}.{R.randint(20, 250)}:{R.choice([22, 80, 443, 445, 5900])}"
        ln = f"{sh.t.fmt('%m/%d/%Y-%H:%M:%S')}.{R.randint(0, 999999):06d}  [**] [{s[0]}] {s[1]} [**] [Classification: {s[2]}] [Priority: {s[3]}] {{TCP}} {a} -> {b}"
        sh.out(c("1;31", ln) if s[3] == 1 else ln)

    loop(sh, secs, .7, 5, line)
    stop(sh)


@watch
def sweep(sh, w, secs):
    a = w.net.rsplit(".", 1)[0]
    sh.cmd(f"sudo nmap -sS -p22,80,443,445,3389 --open -T3 -v {a}.0.0/18 -oA wide", (3, 8))
    sh.wait(.3, .7)
    sh.out("Starting Nmap 7.92 ( https://nmap.org ) at " + sh.t.fmt("%Y-%m-%d %H:%M %Z") + "\nInitiating Ping Scan at " + sh.t.fmt("%H:%M"))
    t0 = sh.t.t
    ports = [22, 80, 443, 445, 3389]
    n = [0]

    def line(el):
        n[0] += 1
        if n[0] % 23 == 0:
            p = min(98, el / secs * 100)
            left = el * (100 - p) / max(p, 1)
            sh.out(f"SYN Stealth Scan Timing: About {p:.2f}% done; ETC: {time.strftime('%H:%M', time.localtime(sh.t.t + left))} ({dur(left)} remaining)")
        else:
            sh.out(f"Discovered open port {R.choice(ports)}/tcp on {a}.{int(el / secs * 63)}.{R.randint(1, 254)}")

    loop(sh, secs, .5, 3.5, line)
    sh.out(f"Completed SYN Stealth Scan at {sh.t.fmt('%H:%M')}, {sh.t.t - t0:.2f}s elapsed")
    sh.out(f"Read data files from: /usr/bin/../share/nmap\nNmap done: 16384 IP addresses ({R.randint(120, 400)} hosts up) scanned in {sh.t.t - t0:.2f} seconds")


@watch
def longfuzz(sh, w, secs):
    p = R.choice(w.projects)
    sh.cwd = f"~/src/{p}"
    sh.cmd(f"./fuzz_config -max_total_time={int(secs)} corpus/config/", (3, 8))
    fuzz_run(sh, R.randint(300, 420), R.randint(150, 400), int(secs), done=True)
    sh.cwd = "~"


@watch
def image(sh, w, secs):
    p = R.choice(w.projects)
    sh.cwd = f"~/src/{p}"
    sh.cmd(f"podman build -t localhost/{p}:dev .", (3, 8))
    steps = ["FROM registry.fedoraproject.org/fedora-minimal:" + str(sh.conf.fedora_release) + " AS build", "RUN microdnf install -y gcc make openssl-devel zlib-devel", "WORKDIR /src", "COPY . .", "RUN make -j8 release",
             "FROM registry.fedoraproject.org/fedora-minimal:" + str(sh.conf.fedora_release), f"COPY --from=build /src/{p} /usr/bin/{p}", "USER 1000", f'ENTRYPOINT ["/usr/bin/{p}"]']
    pk = ["binutils", "cpp", "gc", "gcc", "glibc-devel", "glibc-headers-x86", "gmp", "guile30", "isl", "jansson", "kernel-headers", "libmpc", "libtool-ltdl", "libxcrypt-devel", "make", "mpfr", "openssl-devel", "pkgconf", "zlib-ng-compat-devel"]
    src = ["alloc", "args", "base64", "buffer", "client", "config", "conn", "crc", "daemon", "dns", "error", "event", "file", "hash", "http", "io", "json", "list", "lock", "log", "main", "net", "pool", "proc", "queue", "random",
           "ring", "sched", "server", "signal", "slab", "socket", "stats", "string", "table", "thread", "time", "tls", "tree", "url", "user", "utf8", "vec", "worker"]
    left = secs
    for i, s in enumerate(steps):
        k = 0 if i < 5 else 1
        sh.out(f"[{k + 1}/2] STEP {(i + 1) if not k else i - 4}/{5 if not k else 4}: {s}", .6)
        if i == 1:
            for j, x in enumerate(pk, 1):
                sh.out(f"({j}/{len(pk)}) Installing: {x};{R.randint(1, 15)}.{R.randint(0, 9)}.{R.randint(0, 9)}-{R.randint(1, 4)}.fc{sh.conf.fedora_release};x86_64;updates", left * .35 / len(pk))
        elif i == 4:
            for x in src:
                sh.out(f"cc -O2 -Wall -Wextra -fstack-protector-strong -Iinclude -c src/{x}.c -o build/{x}.o", left * .5 / len(src))
            sh.out(f"cc -o {p} build/*.o -lssl -lcrypto -lz -lpthread\nstrip {p}", 1)
        if i not in (0, 5, 8):
            sh.out(f"--> {hx(12)}")
        sh.wait(.3, 1.5)
    sh.out(f"[2/2] COMMIT localhost/{p}:dev\n--> {hx(12)}\nSuccessfully tagged localhost/{p}:dev\n{hx(64)}")
    sh.cwd = "~"


@watch
def load(sh, w, secs):
    host = R.choice(w.servers)
    sh.cmd(f"ssh {host} vmstat -w -t 5", (3, 8))
    sh.wait(.6, 1.2)
    t0, i, free, cache = sh.t.t, 0, R.randint(900000, 4000000), R.randint(6000000, 20000000)
    while sh.t.t - t0 < secs:
        if i % 20 == 0:
            sh.out("--procs-- -----------------------memory---------------------- ---swap-- -----io---- -system-- ----------cpu---------- -----timestamp-----")
            sh.out(f"   r    b         swpd         free         buff        cache   si   so    bi    bo   in   cs  us  sy  id  wa  st  gu {sh.t.fmt('%Z'):>19}")
        us = min(88, int(R.lognormvariate(2.2, .6)))
        sy, wa = us // 3 + 1, R.choice([0, 0, 0, 1, 2])
        free = max(200000, free + R.randint(-60000, 60000))
        cache += R.randint(-5000, 20000)
        sh.out(f"{R.randint(0, 5):>4} {wa // 2:>4} {0:>12} {free:>12} {211004:>12} {cache:>12}    0    0 {R.randint(0, 90):>5} {R.randint(10, 900):>5} {us * 90 + R.randint(200, 900):>4} {us * 140 + R.randint(300, 900):>4} {us:>3} {sy:>3} {max(0, 100 - us - sy - wa):>3} {wa:>3}   0   0 {sh.t.fmt('%Y-%m-%d %H:%M:%S')}")
        i += 1
        sh.t.sleep(5)
    stop(sh)


def small(sh):
    """Something ordinary, like anyone does between two jobs."""
    k = R.randrange(6)
    fc = f"fc{sh.conf.fedora_release}"
    if k == 0:
        sh.cmd("uptime")
        sh.out(f" {sh.t.fmt('%H:%M:%S')} up {R.randint(2, 20)} days,  {R.randint(1, 9)}:{R.randint(10, 59)},  1 user,  load average: 0.{R.randint(20, 90)}, 0.{R.randint(20, 90)}, 0.{R.randint(20, 90)}")
    elif k == 1:
        sh.cmd("df -h ~")
        used = R.randint(140, 420)
        sh.out(f"Filesystem             Size  Used Avail Use% Mounted on\n/dev/mapper/luks-{hx(4)}  475G  {used}G  {473 - used}G  {used * 100 // 473 + 1}% /home")
    elif k == 2:
        sh.cmd("free -h")
        sh.lines("""
               total        used        free      shared  buff/cache   available
Mem:            27Gi       6.8Gi       9.1Gi       612Mi        12Gi        20Gi
Swap:          8.0Gi          0B       8.0Gi""")
    elif k == 3:
        sh.cmd("dnf check-upgrade | tail -5")
        sh.wait(3, 6)
        for a, b in (("curl.x86_64", "8.15.0-5"), ("firefox.x86_64", "146.0.1-1"), ("kernel.x86_64", "6.17.12-300"),
                     ("openssl.x86_64", "1:3.5.4-2"), ("vim-minimal.x86_64", "2:9.1.1972-1")):
            sh.out(f"{a:<32}{b + '.' + fc:<28}updates")
    elif k == 4:
        sh.cmd("date; cal")
        sh.out(sh.t.fmt("%a %b %e %I:%M:%S %p %Z %Y"))
        import calendar
        t = time.localtime(sh.t.t)
        day = f"{t.tm_mday:>2}"
        body = calendar.TextCalendar(6).formatmonth(t.tm_year, t.tm_mon).rstrip("\n").split("\n")
        sh.out("\n".join(body[:2]))
        for ln in body[2:]:
            cells = [ln[i:i + 2] for i in range(0, 20, 3)]
            sh.out(" ".join(c("7", x) if x == day else x for x in cells))
    else:
        sh.cmd(f"ping -c 4 {sh.conf.servers[0] if sh.conf.servers else 'fedoraproject.org'}")
        h, a = (sh.conf.servers[0] if sh.conf.servers else "fedoraproject.org"), ext()
        sh.out(f"PING {h} ({a}) 56(84) bytes of data.")
        ms = []
        for i in range(4):
            ms.append(R.uniform(11, 16))
            sh.out(f"64 bytes from {a}: icmp_seq={i + 1} ttl=52 time={ms[-1]:.1f} ms")
            sh.t.sleep(1 if i < 3 else .02)
        avg = sum(ms) / 4
        sh.out(f"\n--- {h} ping statistics ---\n4 packets transmitted, 4 received, 0% packet loss, time 3004ms\nrtt min/avg/max/mdev = {min(ms):.3f}/{avg:.3f}/{max(ms):.3f}/{(sum((m - avg) ** 2 for m in ms) / 4) ** .5:.3f} ms")
