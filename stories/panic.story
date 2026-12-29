%title Restarts by itself
%about a server that restarts at night and says nothing about it
%group systems
%let k = 6.17.@{int 4 11}-300.fc@{fc}.x86_64
%log @{server} restarted three times this week. no message, no pattern
$ ssh @{server}
%wait .6 1.4
Last login: @{ago 2d %a %b %e %H:%M:%S %Y} from @{vpnip}
%prompt [root@@{server} ~]#
$ last -x reboot | head -5; uptime -s
reboot   system boot  @{k|.14} @{ago 1d %a %b %e} 03:1@{int 1 9} - still running
reboot   system boot  @{k|.14} @{ago 3d %a %b %e} 14:4@{int 1 9} - @{ago 1d %b %e} 03:1@{int 1 9}
reboot   system boot  @{k|.14} @{ago 5d %a %b %e} 21:0@{int 1 9} - @{ago 3d %b %e} 14:4@{int 1 9}
reboot   system boot  @{k|.14} @{ago 91d %a %b %e} 10:2@{int 1 9} - @{ago 5d %b %e} 21:0@{int 1 9}

@{ago 1d %Y-%m-%d} 03:1@{int 1 9}:@{int 10 59}
%thought ninety days fine, and then three times in five days
$ journalctl -b -1 -n 5 --no-pager -o short-iso
@{ago 1d %Y-%m-%d}T03:0@{int 1 5}:11+0000 @{server|.5} systemd[1]: Finished sysstat-collect.service.
@{ago 1d %Y-%m-%d}T03:0@{int 6 8}:02+0000 @{server|.5} CROND[@{int 2000 90000}]: (root) CMD (/usr/lib64/sa/sa1 1 1)
@{ago 1d %Y-%m-%d}T03:0@{int 6 8}:58+0000 @{server|.5} chronyd[@{int 700 1200}]: Selected source @{dc}
%thought the log just stops. no shutdown, no error. so it did not get the chance to write anything. power, hardware or a kernel panic
$ ls -la /var/lib/systemd/pstore/ /sys/fs/pstore/ 2>/dev/null | grep -E 'dmesg|^/' ; ls /var/crash
%wait .2 .5
/var/lib/systemd/pstore/:
drwxr-xr-x. 2 root root 4096 @{ago 1d %b %e} 03:1@{int 1 9} @{int 170 179}@{int 10000000 90000000}
drwxr-xr-x. 2 root root 4096 @{ago 3d %b %e} 14:4@{int 1 9} @{int 170 179}@{int 10000000 90000000}
drwxr-xr-x. 2 root root 4096 @{ago 5d %b %e} 21:0@{int 1 9} @{int 170 179}@{int 10000000 90000000}
%thought pstore! the kernel wrote its last words into the memory of the bios. for all three
$ for d in /var/lib/systemd/pstore/*/; do cat $d/dmesg.txt | grep -m2 -E 'BUG|Oops|MCE|Hardware Error|panic|RIP'; echo --; done
%wait .3 .8
[@{int 170000 180000}.@{int 100000 900000}] mce: [Hardware Error]: @{red CPU 6: Machine Check: 0 Bank 7: 8c00004000010090}
[@{int 170000 180000}.@{int 100000 900000}] Kernel panic - not syncing: Fatal machine check
--
[@{int 210000 220000}.@{int 100000 900000}] BUG: unable to handle page fault for address: ffff@{hex 12}
[@{int 210000 220000}.@{int 100000 900000}] RIP: 0010:kmem_cache_alloc_noprof+0x@{hex 2}/0x3@{hex 2}
--
[@{int 7800000 7900000}.@{int 100000 900000}] BUG: Bad page state in process postgres  pfn:@{hex 6}
[@{int 7800000 7900000}.@{int 100000 900000}] Oops: general protection fault, probably for non-canonical address
--
%thought three different crashes. a bug in software crashes the same way every time. three different ways means the ground is moving: memory
$ ras-mc-ctl --error-count; ras-mc-ctl --errors 2>/dev/null | grep -A4 'Memory' | cut -c1-120
%wait .5 1.5
Label               	CE	UE
CPU_SrcID#0_MC#0_Chan#0_DIMM#0	0	0
CPU_SrcID#0_MC#0_Chan#1_DIMM#0	0	0
CPU_SrcID#0_MC#1_Chan#0_DIMM#0	@{red @{int 2000 9000}}	@{red 2}
CPU_SrcID#0_MC#1_Chan#1_DIMM#0	0	0
%thought there. thousands of repaired errors and two that could not be repaired, all on one stick
$ sqlite3 /var/lib/rasdaemon/ras-mc_event.db "select date(timestamp), count(*) from mc_event group by 1 order by 1 desc limit 7"
%wait .3 .8
@{ago 0d %Y-%m-%d}|@{int 900 1900}
@{ago 1d %Y-%m-%d}|@{int 900 1900}
@{ago 2d %Y-%m-%d}|@{int 500 800}
@{ago 3d %Y-%m-%d}|@{int 200 400}
@{ago 4d %Y-%m-%d}|@{int 60 90}
@{ago 5d %Y-%m-%d}|@{int 10 40}
@{ago 6d %Y-%m-%d}|@{int 1 9}
%thought and it gets worse every day. this server must stop doing important things tonight
$ dmidecode -t memory | grep -E 'Locator: (DIMM|P)|Part Number|Serial|Size' | paste - - - - | sed 's/\t\+/ /g' | sed -n 3p
 Size: 32 GB Locator: @{yellow DIMM_B1} Serial Number: @{HEX 8} Part Number: M393A4K40EB3-CWE
%thought what runs on here
$ virsh list --name | grep . ; systemctl is-active postgresql httpd
%wait .4 1
web03
cache02
inactive
inactive
$ for v in web03 cache02; do virsh migrate --live --persistent --undefinesource --verbose $v qemu+ssh://kvm01.@{dom}/system 2>&1 | tr '\r' '\n' | tail -1; done
%wait 25 45
%pace 12
Migration: [100.00 %]
Migration: [100.00 %]
$ ping -c 3 -q web03.@{dom} | tail -2 | head -1; virsh list --name | grep -c .
%wait 2 2.4
3 packets transmitted, 3 received, 0% packet loss, time 2002ms
0
%thought moved while they were running, nobody noticed. now this machine may break as much as it wants
%thought until the new stick is here: tell the kernel not to use the bad part at all
$ sqlite3 /var/lib/rasdaemon/ras-mc_event.db "select printf('0x%x', address & ~4095), count(*) c from mc_event group by 1 order by c desc limit 4"
%wait .3 .8
0x@{int 1 7}@{hex 6}000|@{int 900 2900}
0x@{int 1 7}@{hex 6}000|@{int 90 400}
0x@{int 1 7}@{hex 6}000|@{int 9 60}
0x@{int 1 7}@{hex 6}000|@{int 1 8}
%thought four pages. no, spread out over the stick. not worth it, take it out of service completely
$ ipmitool sel elist | tail -3; ipmitool chassis identify force
%wait .8 2
 @{int 40 60} | @{ago 3d %m/%d/%Y} | 14:4@{int 1 9}:02 | Memory #0x53 | Uncorrectable ECC | Asserted
 @{int 61 70} | @{ago 1d %m/%d/%Y} | 03:1@{int 1 9}:55 | Memory #0x53 | Uncorrectable ECC | Asserted
Chassis identify interval: indefinite
%thought blue light on the front is on, so that whoever goes there takes the right server. the board also knew, for three days. nobody asked it
$ poweroff
%prompt
%wait 1 2
Connection to @{server} closed by remote host.
%vim mail.txt
Subject: memory module @{server}, warranty

Server:   @{server}, serial @{HEX 7}
Part:     DIMM_B1, 32 GB, M393A4K40EB3-CWE
Problem:  @{int 4000 9000} corrected and 2 uncorrectable errors in 6 days, growing

The machine is switched off and empty. You can come at any time. The blue
light on the front is on.

@{me}
%end
$ msmtp support@server-vendor.example < mail.txt && ansible all -i ~/ansible/inventory/hardware -b -m shell -a 'ras-mc-ctl --error-count | awk "\$2>0||\$3>0" | grep -v Label' -o 2>/dev/null | grep -v 'rc=1'
%wait 9 16
kvm02.@{dom} | CHANGED | rc=0 | (stdout) CPU_SrcID#0_MC#0_Chan#1_DIMM#0 @{int 1 4} 0
%thought a few repaired ones on kvm02. that is normal, a cosmic ray now and then. keep an eye on it
$ ansible-playbook -i ~/ansible/inventory/hardware ~/ansible/monitoring.yml --tags ras,ipmi | tail -2 | cut -c1-80
%wait 10 18
kvm01.@{dom} : ok=7    changed=2    unreachable=0    failed=0
kvm02.@{dom} : ok=7    changed=2    unreachable=0    failed=0
%notes
@{server}: memory module B1 is dying, more errors every day, caused all three restarts
machines moved to kvm01 without interruption, server is off, part under warranty ordered
monitoring now reads the error counters and the board log. those had been warning for six days
%end
%shownotes
