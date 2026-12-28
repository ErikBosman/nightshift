%title No boot
%about a server that stays in the emergency shell after an update
%group systems
%let u = uuid
%let u2 = uuid
%let kn = 6.@{int 14 18}.@{int 2 9}-200.fc@{fc}.x86_64
%let ko = 6.@{int 12 13}.@{int 2 9}-200.fc@{fc}.x86_64
%let bmc = @{net}.@{int 200 250}
%log @{server} did not come back after its update
$ ping -c 3 -W 1 @{server}
%wait 3 4
PING @{server} (@{ip}) 56(84) bytes of data.

--- @{server} ping statistics ---
3 packets transmitted, 0 received, 100% packet loss, time 2051ms

$ ipmitool -I lanplus -H @{bmc} -U ops -f ~/.ipmi chassis status | head -3
%wait .6 1.5
System Power         : on
Power Overload       : false
Power Interlock      : inactive
%thought power is on. look at the console
$ ipmitool -I lanplus -H @{bmc} -U ops -f ~/.ipmi sol activate
%wait 1 2
[SOL Session operational.  Use ~? for help]
%wait 1 2.5
%prompt :/#

[  @{int 180 190}.@{int 100000 999999}] dracut-initqueue[@{int 400 700}]: Warning: dracut-initqueue: timeout, still waiting for following initqueue hooks:
[  @{int 180 190}.@{int 100000 999999}] dracut-initqueue[@{int 400 700}]: Warning: /lib/dracut/hooks/initqueue/finished/devexists-\x2fdev\x2fvg0\x2froot.sh
[  @{int 190 199}.@{int 100000 999999}] dracut-initqueue[@{int 400 700}]: Warning: Could not boot.
         Starting dracut-emergency.service - Dracut Emergency Shell...

Generating "/run/initramfs/rdsosreport.txt"

Entering emergency mode. Exit the shell to continue.
Type "journalctl" to view system logs.
You might want to save "/run/initramfs/rdsosreport.txt" to a USB stick or /boot
after mounting them and attach it to a bug report.

%thought it cannot find its own root disk. is it the disk or the driver
$ cat /proc/cmdline
BOOT_IMAGE=(hd0,gpt2)/vmlinuz-@{kn} root=/dev/mapper/vg0-root ro rd.lvm.lv=vg0/root rd.md.uuid=@{hex 8}:@{hex 8}:@{hex 8}:@{hex 8} console=ttyS0,115200
$ ls /dev/sd* /dev/nvme* /dev/md* 2>&1
/dev/sda  /dev/sda1  /dev/sda2  /dev/sda3  /dev/sdb  /dev/sdb1  /dev/sdb2  /dev/sdb3
ls: cannot access '/dev/nvme*': No such file or directory
ls: cannot access '/dev/md*': No such file or directory
%thought disks are there, no raid. somebody forgot raid
$ cat /proc/mdstat
cat: /proc/mdstat: No such file or directory
$ modprobe raid1; echo $?
modprobe: FATAL: Module raid1 not found in directory /lib/modules/@{kn}
1
%thought the driver is not in this initramfs at all. so the image was built wrong, the disks are fine
%thought the old kernel still has a good image. start that one
$ reboot -f
%wait 2 4
%prompt [@{me}@@{server} ~]$
Rebooting.
%wait 25 45

                          GNU GRUB  version 2.12

  Fedora Linux (@{kn}) @{fc} (Server Edition)
 *Fedora Linux (@{ko}) @{fc} (Server Edition)
  UEFI Firmware Settings

%wait 4 7
%pace .12
[    0.000000] Linux version @{ko} (mockbuild@@{hex 32}) (gcc (GCC) 15.2.1)
[    0.000000] Command line: BOOT_IMAGE=(hd0,gpt2)/vmlinuz-@{ko} root=/dev/mapper/vg0-root ro
[    1.@{int 100000 999999}] ahci 0000:00:17.0: AHCI vers 0001.0301, 32 command slots, 6 Gbps, SATA mode
[    2.@{int 100000 999999}] md/raid1:md127: active with 2 out of 2 mirrors
[    2.@{int 100000 999999}] md127: detected capacity change from 0 to @{int 900000000 999999999}
[    3.@{int 100000 999999}] EXT4-fs (dm-0): mounted filesystem @{u} ro with ordered data mode.
[    3.@{int 100000 999999}] systemd[1]: Successfully transitioned to SELinux policy in @{int 90 160}.@{int 100 999}ms.
[  @{green OK}  ] Reached target multi-user.target - Multi-User System.

Fedora Linux @{fc} (Server Edition)
Kernel @{ko} on x86_64 (ttyS0)

@{server} login: @{me}
%secret Password:
Last login: @{ago 1d %a %b %e %H:%M:%S %Y} from @{vpnip}
%thought two mirrors, both healthy. now, why
$ sudo lsinitrd /boot/initramfs-@{kn}.img | grep -c raid; sudo lsinitrd /boot/initramfs-@{ko}.img | grep -c raid
%secret [sudo] password for @{me}:
%wait 3 6
0
9
$ ls -l /etc/dracut.conf.d/ /usr/lib/dracut/dracut.conf.d/ | grep -v total
/etc/dracut.conf.d/:
-rw-r--r--. 1 root root 61 @{ago 20d %b %e %H:%M} 90-smaller.conf

/usr/lib/dracut/dracut.conf.d/:
-rw-r--r--. 1 root root 489 @{ago 200d %b %e  %Y} 01-dist.conf
$ cat /etc/dracut.conf.d/90-smaller.conf
# initramfs was too big for /boot
omit_dracutmodules+=" mdraid plymouth "
%thought mdraid, on a machine with raid. written 20 days ago, only noticed at the next kernel
$ df -h /boot | tail -1; ls -lh /boot/initramfs-* | awk '{print $5, $9}'
/dev/md126      974M  @{int 610 740}M  @{int 170 290}M  @{int 71 79}% /boot
@{int 21 26}M /boot/initramfs-@{kn}.img
@{int 34 39}M /boot/initramfs-@{ko}.img
@{int 120 190}M /boot/initramfs-0-rescue-@{hex 32}.img
%thought there is room. the big one is the rescue image, not raid
$ sudo sed -i 's/ mdraid//' /etc/dracut.conf.d/90-smaller.conf && sudo dracut -f --kver @{kn}
%wait 20 38
$ sudo lsinitrd /boot/initramfs-@{kn}.img | grep -E 'raid1|mdadm$' | awk '{print $NF}'
%wait 2 4
usr/lib/modules/@{kn}/kernel/drivers/md/raid1.ko.xz
usr/bin/mdadm
$ sudo grub2-editenv list | grep saved; sudo grubby --default-kernel
saved_entry=@{hex 32}-@{kn}
/boot/vmlinuz-@{kn}
$ sudo systemctl reboot
%wait 50 85

Fedora Linux @{fc} (Server Edition)
Kernel @{kn} on x86_64 (ttyS0)

@{server} login: ~.
[terminated ipmitool]
%prompt
$ ssh @{server} 'uname -r; systemctl is-system-running; cat /proc/mdstat | grep -A1 ^md'
%wait 1 2
@{kn}
running
md126 : active raid1 sdb2[1] sda2[0]
      1046528 blocks super 1.2 [2/2] [UU]
md127 : active raid1 sdb3[1] sda3[0]
      @{int 460000000 480000000} blocks super 1.2 [2/2] [UU]
$ ansible all -i ~/ansible/inventory/production -m shell -a 'grep -l "omit.*mdraid" /etc/dracut.conf.d/* 2>/dev/null; true' -o | grep dracut
%wait 5 10
db02.@{dom} | CHANGED | rc=0 | (stdout) /etc/dracut.conf.d/90-smaller.conf
%thought same file on db02, waiting for its next reboot
$ ssh db02.@{dom} "sudo sed -i 's/ mdraid//' /etc/dracut.conf.d/90-smaller.conf && sudo dracut -f --regenerate-all && sudo lsinitrd | grep -c raid1.ko"
%wait 30 55
1
%notes
@{server}: new kernel image was made without the raid driver, so no root disk
cause: 90-smaller.conf of 20 days ago. fixed, image rebuilt, rebooted twice, runs
db02 had the same file. also fixed, it would have failed at the next reboot
the old kernel saved us. never keep only one
%end
%shownotes
