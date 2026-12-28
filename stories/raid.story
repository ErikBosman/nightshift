%title Failing disk
%about replacing a dying disk in a storage server
%group systems
%let sn = HEX 8
%let nn = HEX 8
%log nas01, disk alarm
$ ssh nas01.@{dom}
%wait .5 1.2
Last login: @{ago 12d %a %b %e %H:%M:%S %Y} from @{vpnip}
%prompt [@{me}@nas01 ~]$
$ cat /proc/mdstat
Personalities : [raid6] [raid5] [raid4]
md0 : active raid6 sdf1[5] sde1[4] sdd1[3](F) sdc1[2] sdb1[1] sda1[0]
      31255572480 blocks super 1.2 level 6, 512k chunk, algorithm 2 [6/5] [UUU_UU]
      bitmap: 11/59 pages [44KB], 65536KB chunk

unused devices: <none>
%thought one out of six. raid6, so one more may fail before it hurts
$ sudo dmesg -T | grep sdd | tail -6
%secret [sudo] password for @{me}:
[@{ago 3h %a %b %e %H:%M:%S %Y}] ata4.00: failed command: READ FPDMA QUEUED
[@{ago 3h %a %b %e %H:%M:%S %Y}] sd 3:0:0:0: [sdd] tag#@{int 1 31} Sense Key : Medium Error [current]
[@{ago 3h %a %b %e %H:%M:%S %Y}] sd 3:0:0:0: [sdd] tag#@{int 1 31} Add. Sense: Unrecovered read error - auto reallocate failed
[@{ago 3h %a %b %e %H:%M:%S %Y}] I/O error, dev sdd, sector @{int 100000000 900000000} op 0x0:(READ) flags 0x4000 phys_seg 4 prio class 2
[@{ago 3h %a %b %e %H:%M:%S %Y}] md/raid:md0: Disk failure on sdd1, disabling device.
[@{ago 3h %a %b %e %H:%M:%S %Y}] md/raid:md0: Operation continuing on 5 devices.
$ sudo smartctl -A /dev/sdd | grep -E 'ID#|Realloc|Pending|Uncorrect|Power_On|Temp'
%wait .5 1.5
ID# ATTRIBUTE_NAME          FLAG     VALUE WORST THRESH TYPE      UPDATED  WHEN_FAILED RAW_VALUE
  5 Reallocated_Sector_Ct   0x0033   071   071   010    Pre-fail  Always       -       @{int 11000 19000}
  9 Power_On_Hours          0x0032   041   041   000    Old_age   Always       -       @{int 41000 52000}
194 Temperature_Celsius     0x0022   036   052   000    Old_age   Always       -       36
197 Current_Pending_Sector  0x0012   098   098   000    Old_age   Always       -       @{int 300 900}
198 Offline_Uncorrectable   0x0010   098   098   000    Old_age   Offline      -       @{int 300 900}
%thought five years of running. how are its neighbours, same batch
$ for d in a b c e f; do printf "sd$d "; sudo smartctl -A /dev/sd$d | awk '/Reallocated_Sector|Pending/{printf "%s ", $10} /Power_On/{print $10"h"}' | xargs; done
%pace .7
sda 0 @{int 41000 52000}h 0
sdb 0 @{int 41000 52000}h 0
sdc @{yellow @{int 8 40}} @{int 41000 52000}h 0
sde 0 @{int 41000 52000}h 0
sdf 0 @{int 9000 12000}h 0
%thought sdc has started too. order two
$ ls -t /backup/.last-ok && cat /backup/.last-ok
/backup/.last-ok
@{ago 9h %Y-%m-%dT%H:%M:%S%z} full, verified
%thought backup is good. go ahead then
$ sudo smartctl -i /dev/sdd | grep Serial; sudo ledctl locate=/dev/sdd
Serial Number:    @{sn}
$ sudo mdadm /dev/md0 --remove /dev/sdd1
mdadm: hot removed /dev/sdd1 from /dev/md0
%thought serial @{sn}, blinking light. check it twice, pull it once
%wait 60 110
$ sudo dmesg -T | tail -4
[@{now %a %b %e %H:%M:%S %Y}] ata4: SATA link up 6.0 Gbps (SStatus 133 SControl 300)
[@{now %a %b %e %H:%M:%S %Y}] scsi 3:0:0:0: Direct-Access     ATA      @{HEX 12}     0A81 PQ: 0 ANSI: 5
[@{now %a %b %e %H:%M:%S %Y}] sd 3:0:0:0: [sdg] 15628053168 512-byte logical blocks: (8.00 TB/7.28 TiB)
[@{now %a %b %e %H:%M:%S %Y}] sd 3:0:0:0: [sdg] Attached SCSI disk
$ sudo smartctl -i /dev/sdg | grep -E 'Serial|Capacity' && sudo smartctl -A /dev/sdg | grep Power_On
Serial Number:    @{nn}
User Capacity:    8,001,563,222,016 bytes [8.00 TB]
  9 Power_On_Hours          0x0032   100   100   000    Old_age   Always       -       2
$ sudo sgdisk -R /dev/sdg /dev/sda && sudo sgdisk -G /dev/sdg
The operation has completed successfully.
The operation has completed successfully.
%thought -R is target first. read that three times before enter
$ sudo mdadm /dev/md0 --add /dev/sdg1
mdadm: added /dev/sdg1
$ cat /proc/mdstat | sed -n '2,5p'
md0 : active raid6 sdg1[6] sdf1[5] sde1[4] sdc1[2] sdb1[1] sda1[0]
      31255572480 blocks super 1.2 level 6, 512k chunk, algorithm 2 [6/5] [UUU_UU]
      [>....................]  recovery =  0.0% (@{int 1000000 3000000}/7813893120) finish=@{int 640 790}.4min speed=@{int 164000 198000}K/sec

$ echo 'nas01 md0: @{sn} out, @{nn} in' | logger -t disk
$ watch -n 5 cat /proc/mdstat
%rep 14 5       [>....................]  recovery =  0.@{i}% (@{calc i * 7813893}/7813893120) finish=@{int 610 660}.@{int 1 9}min speed=@{int 164000 198000}K/sec
^C
$ exit
logout
Connection to nas01.@{dom} closed.
%prompt
%notes
nas01: sdd dead (@{sn}), replaced with @{nn}. rebuild runs until about noon
sdc shows the first bad sectors. order two disks, not one
backup from this morning is complete and verified
%end
%shownotes
