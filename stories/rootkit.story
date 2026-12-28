%title Hidden process
%about finding a process that hides itself, with eBPF
%group forensics
%let hp = int 41000 99000
%let port = int 41000 60000
%let mod = pick nf_conntrak;snd_hda_cor;usb_storag;xt_recentx
%let addr = @{hex 9}
%log @{server}, cpu use does not add up
$ ssh root@@{server}
%wait .5 1.2
Last login: @{ago 1d %a %b %e %H:%M:%S %Y} from @{vpnip}
%prompt [root@@{server} ~]#
$ top -bn1 | head -11
top - @{now %H:%M:%S} up @{int 40 200} days,  2:1@{int 0 9},  1 user,  load average: 2.0@{int 1 9}, 2.0@{int 1 9}, 2.00
Tasks: @{int 140 180} total,   1 running, @{int 130 139} sleeping,   0 stopped,   0 zombie
\%Cpu(s): 49.8 us,  0.6 sy,  0.0 ni, 49.4 id,  0.0 wa,  0.1 hi,  0.1 si,  0.0 st
MiB Mem :   7681.2 total,   1204.5 free,   2410.8 used,   4065.9 buff/cache
MiB Swap:   4096.0 total,   4096.0 free,      0.0 used.   4870.1 avail Mem

    PID USER      PR  NI    VIRT    RES    SHR S  %CPU  %MEM     TIME+ COMMAND
   1204 postgres  20   0  221880  29104  26880 S   0.7   0.4  91:20.11 postgres
    812 root      20   0   17872   9216   7680 S   0.0   0.1   0:41.02 sshd
      1 root      20   0  171732  16128  10240 S   0.0   0.2   1:12.44 systemd
      2 root      20   0       0      0      0 S   0.0   0.0   0:00.91 kthreadd
%thought half the cpu in use, and no process that uses it
$ ps -e --no-headers | wc -l; ls -d /proc/[0-9]* | wc -l
@{int 140 180}
@{int 140 180}
$ for p in $(seq 1 99999); do kill -0 $p 2>/dev/null && [ ! -d /proc/$p ] && echo $p; done | head
%wait 5 9
%thought threads give false hits that way. ask the scheduler instead
$ bpftrace -e 'profile:hz:99 { @[pid, comm] = count(); } interval:s:10 { exit(); }' | sort -t: -k2 -n | tail -5
Attaching 2 probes...
%wait 10 11

@[1204, postgres]: 14
@[812, sshd]: 3
@[0, swapper/0]: 981
@[0, swapper/1]: 1007
@[@{hp}, kswapd1]: 1979
%thought pid @{hp}, two full cores. and this machine has only one kswapd
$ ls /proc/@{hp}
ls: cannot access '/proc/@{hp}': No such file or directory
$ cat /proc/@{hp}/cmdline | tr '\0' ' '; echo
/usr/lib/.kswapd1 --quiet
%thought you can open it but you cannot list it. something filters getdents
$ stat -c '%n %h' /usr/lib && ls -la /usr/lib | grep -c '^d'
/usr/lib @{int 60 69}
@{int 50 57}
$ bpftrace -e 'tracepoint:syscalls:sys_enter_getdents64 /comm=="ls"/ { @s = 1 } kretprobe:__x64_sys_getdents64 /@s/ { printf("%s\n", kstack); exit() }' & sleep 2; ls /proc >/dev/null; wait
[1] @{int 100000 200000}
Attaching 2 probes...
%wait 2 3

        0xffffffffc0@{hex 6}
        do_syscall_64+130
        entry_SYSCALL_64_after_hwframe+118

[1]+  Done
%thought an address in module space without a name in front of it
$ lsmod | wc -l; ls /sys/module | wc -l; grep -c '' /proc/modules
@{int 90 99}
@{int 190 220}
@{int 90 99}
$ comm -13 <(awk '{print $1}' /proc/modules | sort) <(for m in /sys/module/*/initstate; do basename ${m%/initstate}; done | sort)
@{red @{mod}}
%thought misspelled on purpose. loaded, but not in the list
$ modinfo @{mod} | head -5; dmesg | grep -iE 'taint|unsigned' | tail -2
modinfo: ERROR: Module @{mod} not found.
[@{int 3000000 9000000}.@{int 100000 999999}] @{mod}: loading out-of-tree module taints kernel.
[@{int 3000000 9000000}.@{int 100000 999999}] @{mod}: module verification failed: signature and/or required key missing - tainting kernel
$ dmesg -T | grep -m1 '@{mod}'
[@{ago 23d %a %b %e %H:%M:%S %Y}] @{mod}: loading out-of-tree module taints kernel.
%thought twenty-three days. ok. nothing this machine says can be trusted now, capture memory first
$ /mnt/ir/avml /mnt/ir/@{server}.lime && sha256sum /mnt/ir/@{server}.lime
%wait 25 40
@{hex 64}  /mnt/ir/@{server}.lime
$ bpftrace -e 'kprobe:tcp_connect { printf("%d %s %s\n", pid, comm, ntop(((struct sock *)arg0)->__sk_common.skc_daddr)); } interval:s:30 { exit(); }'
Attaching 2 probes...
%wait 9 15
@{hp} kswapd1 @{c2}
%wait 12 16
$ cp /proc/@{hp}/exe /mnt/ir/kswapd1.bin; /mnt/ir/busybox find / -xdev -newermt '@{ago 24d %Y-%m-%d}' ! -newermt '@{ago 22d %Y-%m-%d}' -type f 2>/dev/null | grep -vE '^/(var/log|proc|sys)'
%wait 8 16
/usr/lib/.kswapd1
/usr/lib/modules/.cache/@{mod}.ko
/etc/modules-load.d/systemd-net.conf
/root/.bash_history
%thought static busybox talks to the same kernel, but it asks by name and time, that works
$ cat /etc/modules-load.d/systemd-net.conf; last -s @{ago 24d %Y-%m-%d} -t @{ago 22d %Y-%m-%d} | head -3
# load network helpers
@{mod}
root     pts/1        @{evil}     @{ago 23d %a %b %e %H:%M} - @{ago 22d %H:%M}  (00:21)

$ journalctl _COMM=sshd --since @{ago 24d %Y-%m-%d} --until @{ago 22d %Y-%m-%d} --no-pager | grep -F '@{evil}'
@{ago 23d %b %d %H:%M:%S} @{server} sshd[@{int 10000 90000}]: Accepted password for root from @{evil} port @{int 33000 60000} ssh2
%thought password login for root, from the internet. that explains how
$ logger -t ir 'evidence taken, powering off' && sync && poweroff
Connection to @{server} closed by remote host.
Connection to @{server} closed.
%prompt
%cd ~/cases/@{org}
$ cd ~/cases/@{org} && scp ir01.@{dom}:/ir/@{server}/'{kswapd1.bin,@{mod}.ko}' .
%wait 1 2
%bar 3 kswapd1.bin                                 @{pct|>3}%  @{int 6 9}MB  @{int 20 40}.1MB/s   00:00
$ strings -n 7 @{mod}.ko | grep -iE 'hide|dents|vermagic|author' | head
hide_pid
hide_prefix
hooked_getdents64
vermagic=6.12.0-55.el10.x86_64 SMP preempt mod_unload modversions
$ objdump -s -j .modinfo @{mod}.ko | tail -3
\ 0040 @{hex 8} @{hex 8} @{hex 8} @{hex 8}  parm=hide_pid:in
\ 0050 @{hex 8} @{hex 8} @{hex 8} @{hex 8}  t.version=1.0.li
\ 0060 @{hex 8} @{hex 8} @{hex 8} @{hex 8}  cense=GPL.......
%notes
@{server}: kernel module @{mod} hides pid @{hp} and its files. miner on two cores
in: root password over ssh from @{evil}, @{ago 23d %b %e}. root login was open to the internet
out: @{c2}
machine is off. reinstall, do not clean. memory + files are on ir01
check: which other machines accept root with a password
%end
$ ansible all -i ~/ansible/inventory/production -m shell -a 'sshd -T | grep -i permitrootlogin' -o | awk '{print $1, $NF}'
%wait 6 11
%rep 6 .4 @{pick web;db;app;cache}@{int 10 99}.@{dom} without-password
build03.@{dom} @{red yes}
%thought one more. close it now
$ ssh root@build03.@{dom} "echo 'PermitRootLogin no' > /etc/ssh/sshd_config.d/10-root.conf && sshd -t && systemctl reload sshd"
%wait .6 1.5
%shownotes
