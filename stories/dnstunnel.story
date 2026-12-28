%title DNS tunnel
%about digging a data tunnel out of DNS logs
%group forensics
%let host = ip
%let ws = ws-@{int 100 499}
%let z = @{pick ns-telemetry;px-status;img-cache}.example
%let q = int 21000 48000
%let kb = calc q * 110 / 1024
%log strange dns volume from @{host}
%cd ~/cases/@{org}/dns
$ cd cases/@{org}/dns && ls -lh
total 1.@{int 1 9}G
%rep 4 0 -rw-r-----. 1 @{me} @{me} @{int 200 390}M @{ago @{i}d %b %e %H:%M} dns.@{ago @{i}d %Y-%m-%d}.log.gz
$ zcat dns.@{ago 1d %Y-%m-%d}.log.gz | zeek-cut id.orig_h | sort | uniq -c | sort -rn | head -6
%wait 7 14
@{calc q + 9210|>7} @{host}
   @{int 9000 9900} @{ip}
   @{int 8000 8900} @{ip}
   @{int 7000 7900} @{ip}
   @{int 6000 6900} @{ip}
   @{int 5000 5900} @{ip}
%thought one workstation is far ahead of the rest
$ zcat dns.@{ago 1d %Y-%m-%d}.log.gz | zeek-cut id.orig_h query | awk '$1=="@{host}"{n=split($2,a,"."); print a[n-1]"."a[n]}' | sort | uniq -c | sort -rn | head -5
%wait 7 14
@{q|>7} @{z}
    @{int 700 990} microsoft.example
    @{int 400 690} office.example
    @{int 200 390} @{dom}
    @{int 90 190} fedoraproject.org
$ zcat dns.@{ago 1d %Y-%m-%d}.log.gz | grep -F '@{z}' | zeek-cut -d ts qtype_name query | head -8
%wait 1 3
%let t0 = epoch 26h
%rep 8 0 @{at t0 @{calc i * 2} %Y-%m-%dT%H:%M:%S%z}	TXT	@{hex 60}.@{hex 48}.@{calc i + 4096}.@{z}
%thought hex labels, a counter, TXT. that is a tunnel, not telemetry
%vim entropy.py
"""Score DNS zones on how much their names look like carried data."""
import collections
import math
import sys


def entropy(s):
    n = len(s)
    return -sum(k / n * math.log2(k / n) for k in collections.Counter(s).values())


zones = collections.defaultdict(lambda: [0, 0, 0.0, set()])
for line in sys.stdin:
    name = line.strip().rstrip(".")
    parts = name.split(".")
    if len(parts) < 3:
        continue
    sub = "".join(parts[:-2])
    z = zones[".".join(parts[-2:])]
    z[0] += 1
    z[1] += len(sub)
    z[2] += entropy(sub)
    z[3].add(sub)

print(f"{'zone':<28}{'queries':>8}{'unique':>8}{'length':>8}{'entropy':>9}")
for name, (n, size, ent, uniq) in sorted(zones.items(), key=lambda x: -x[1][1])[:8]:
    print(f"{name:<28}{n:>8}{len(uniq) / n:>8.0%}{size / n:>8.1f}{ent / n:>9.2f}")
%end
$ zcat dns.*.log.gz | zeek-cut query | python3 entropy.py
%wait 20 35
zone                         queries  unique  length  entropy
@{z|<28}@{q|>8}    100%   112.0     3.92
microsoft.example              @{int 41000 60000}      2%    11.4     2.71
office.example                 @{int 31000 40000}      1%     9.8     2.60
@{dom|<28} @{int 21000 30000}      1%     6.1     2.11
fedoraproject.org               @{int 4000 9000}      1%     8.0     2.40
%thought 100 percent unique, 112 long. nothing else comes close
$ for f in dns.*.log.gz; do echo "$f $(zgrep -cF '@{z}' $f)"; done
%wait 4 8
dns.@{ago 4d %Y-%m-%d}.log.gz 0
dns.@{ago 3d %Y-%m-%d}.log.gz 0
dns.@{ago 2d %Y-%m-%d}.log.gz 0
dns.@{ago 1d %Y-%m-%d}.log.gz @{q}
$ zcat dns.@{ago 1d %Y-%m-%d}.log.gz | grep -F '@{z}' | zeek-cut query | awk -F. '{print length($1)+length($2)}' | paste -sd+ | bc
%wait 1 3
@{calc q * 108}
%thought hex, so half: about @{calc q * 54 / 1048576} MB out. enough for documents, not for a file server
$ zcat dns.@{ago 1d %Y-%m-%d}.log.gz | grep -F '@{z}' | zeek-cut query | awk -F. '{print $1$2}' | xxd -r -p > stream.bin; file stream.bin
%wait 1 3
stream.bin: data
$ binwalk stream.bin | head; ent stream.bin | head -1
DECIMAL       HEXADECIMAL     DESCRIPTION
--------------------------------------------------------------------------------

Entropy = 7.999@{int 1 9}@{int 10 99} bits per byte.
%thought encrypted. we will not know what it was from here, only from the machine
$ ssh edr.@{dom} "edrctl process-tree --host @{ws} --dns '*.@{z}'"
%wait 2 4
explorer.exe (@{int 3000 6000}) @{u5}
  chrome.exe (@{int 6001 8000})
    vpn-helper-setup.exe (@{int 8001 9000})  @{red unsigned}  C:\Users\@{u5}\Downloads
      vpnhlp.exe (@{int 9001 9900})  @{red unsigned}  C:\Users\@{u5}\AppData\Local\vpnhlp
%thought a "vpn helper" from the downloads folder
$ ssh edr.@{dom} "edrctl files --host @{ws} --pid-name vpnhlp.exe --read --since 2d" | awk '{print $2}' | sort | uniq -c | sort -rn | head
%wait 2 4
    @{int 200 390} C:\Users\@{u5}\Documents\tenders\@{at t0 0 %Y}\
     @{int 60 99} C:\Users\@{u5}\Documents\contracts\
     @{int 20 40} C:\Users\@{u5}\Desktop\
      2 C:\Users\@{u5}\.ssh\
$ ssh edr.@{dom} "edrctl isolate --host @{ws} --reason 'dns tunnel, case @{int 1000 9999}'"
%wait 1 3
@{ws}: isolated (dns and edr channel only)
$ ssh dns01.@{dom} "echo 'local-zone: \"@{z}\" always_nxdomain' | sudo tee /etc/unbound/local.d/block-@{now %Y%m%d}.conf && sudo unbound-checkconf && sudo unbound-control reload"
%wait .8 2
local-zone: "@{z}" always_nxdomain
unbound-checkconf: no errors in /etc/unbound/unbound.conf
ok
$ dig +short TXT test.@{z} @dns01.@{dom}
$ dig TXT test.@{z} @dns01.@{dom} | grep status
;; ->>HEADER<<- opcode: QUERY, status: NXDOMAIN, id: @{int 1000 60000}
%notes
@{ws} (@{u5}): fake vpn helper, installed by hand, dns tunnel to @{z}
started @{at t0 0 %a %H:%M}, one day, about @{calc q * 54 / 1048576} MB out. tenders + contracts folders
two files in .ssh read: treat those keys as lost
isolated and zone blocked. nobody else asked for this zone
tomorrow: image the disk, legal needs the list of files
%end
%shownotes
