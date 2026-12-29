%title Silent damage
%about a disk that returns the wrong data, without an error
%group systems
%let d = @{pick sdb;sdc}
%let ino = int 200000 900000
%log weekly check of the storage on nas01 reports damage
$ ssh nas01.@{dom}
%wait .6 1.4
Last login: @{ago 8d %a %b %e %H:%M:%S %Y} from @{vpnip}
%prompt [root@nas01 ~]#
$ btrfs scrub status /data
UUID:             @{uuid}
Scrub started:    @{ago 1d %a %b %e} 01:00:0@{int 1 9} @{now %Y}
Status:           finished
Duration:         2:@{int 10 59}:@{int 10 59}
Total to scrub:   5.@{int 10 99}TiB
Rate:             @{int 480 620}.@{int 10 99}MiB/s
Error summary:    @{red csum=@{int 14 60}}
  Corrected:      @{int 10 14}
  Uncorrectable:  @{red 2}
  Unverified:     0
%thought data that came back from the disk is not what was written. most repaired from the second copy, two not
$ btrfs device stats /data | grep -v ' 0$'; journalctl -k --since yesterday -o cat | grep -E 'csum failed|unable to fixup' | head -4 | cut -c1-130
%wait .4 1
[/dev/@{d}].corruption_errs  @{int 14 60}
BTRFS warning (device sda): checksum error at logical @{int 100000000 900000000} on dev /dev/@{d}, sector @{int 10000000 90000000}, root 5, inode @{ino}
BTRFS error (device sda): @{red unable to fixup (regular) error} at logical @{int 100000000 900000000} on dev /dev/@{d}
%thought all from one disk. and the disk itself?
$ smartctl -A -l error /dev/@{d} | grep -E 'Reallocated_S|Pending|CRC|Uncorrect|Hours|No Errors'
%wait .5 1.5
  5 Reallocated_Sector_Ct   0x0033   100   100   010    Pre-fail  Always       -       0
  9 Power_On_Hours          0x0032   067   067   000    Old_age   Always       -       @{int 20000 40000}
197 Current_Pending_Sector  0x0012   100   100   000    Old_age   Always       -       0
199 UDMA_CRC_Error_Count    0x003e   200   200   000    Old_age   Always       -       @{red @{int 900 4000}}
No Errors Logged
%thought disk says it feels great. but CRC errors: things go wrong between disk and board. that is a cable, not a disk. always first suspect the cheapest part
$ btrfs inspect-internal inode-resolve @{ino} /data; btrfs inspect-internal logical-resolve $(journalctl -k --since yesterday -o cat | grep -m2 'unable to fixup' | grep -oE 'logical [0-9]+' | awk '{print $2}' | tail -1) /data
%wait .5 1.4
/data/photos/@{ago 1500d %Y}/wedding-@{first2}.tar
/data/photos/@{ago 1500d %Y}/wedding-@{first2}.tar
%thought of all files. of course it is the wedding
$ filefrag -v /data/photos/@{ago 1500d %Y}/wedding-@{first2}.tar | tail -3; btrfs filesystem df /data
%wait .3 .8
/data/photos/@{ago 1500d %Y}/wedding-@{first2}.tar: @{int 3 9} extents found
Data, RAID1: total=5.@{int 10 40}TiB, used=5.@{int 10 40}TiB
@{red Data, single: total=12.00GiB, used=9.@{int 10 90}GiB}
System, RAID1: total=32.00MiB, used=@{int 700 900}.00KiB
Metadata, RAID1: total=@{int 7 12}.00GiB, used=6.@{int 10 90}GiB
%thought "single". nine gigabytes that have only one copy. written while the other disk was missing, probably two years ago, and never doubled again
%thought first the second copy of everything else, then the wedding from the backup
$ mkdir -p /data/restore && restic -r sftp:backup.@{dom}:/srv/restic/nas01 --password-file /root/.restic find 'wedding-@{first2}.tar' | tail -3
%wait 6 14
Found matching entries in snapshot @{hex 8} from @{ago 700d %Y-%m-%d} 02:14:40
/data/photos/@{ago 1500d %Y}/wedding-@{first2}.tar
$ restic -r sftp:backup.@{dom}:/srv/restic/nas01 --password-file /root/.restic restore latest --include '/data/photos/@{ago 1500d %Y}/wedding-@{first2}.tar' --target /data/restore
%bar 40 [0:@{calc 10 + pct // 3}] @{pct}.00%  1 files/dirs @{calc 80 * pct} MiB / 8.0 GiB
Summary: Restored 5 files/dirs (8.@{int 100 400} GiB) in 0:4@{int 0 9}
$ cd /data/restore/data/photos/@{ago 1500d %Y} && tar tf wedding-@{first2}.tar | wc -l && sha256sum -c wedding-@{first2}.tar.sha256
%cd /data/restore/data/photos/@{ago 1500d %Y}
%wait 20 35
@{int 400 1900}
wedding-@{first2}.tar: @{green OK}
%thought there was even a checksum next to it. thank you, me of four years ago
$ cp --reflink=never wedding-@{first2}.tar /data/photos/@{ago 1500d %Y}/ && cd && rm -r /data/restore
%cd ~
%wait 9 18
%thought now the cable. there is a spare in the drawer, but that needs somebody at the machine. can it go to another port? no. use the hot swap: take the disk out neatly
$ btrfs balance start -dconvert=raid1,soft /data
%wait 40 70
Done, had to relocate @{int 9 12} out of @{int 5200 5600} chunks
$ btrfs filesystem df /data | grep Data
Data, RAID1: total=5.@{int 10 40}TiB, used=5.@{int 10 40}TiB
%thought everything twice again. so one bad cable cannot hurt any more. ask @{first8}, who sits next to it
%think 120 200
%thought "the red or the black one?" the one that is loose. it was the loose one
$ dmesg -T | tail -3 | cut -c1-110; btrfs device stats -z /data >/dev/null; dd if=/dev/@{d} of=/dev/null bs=16M count=600 status=none; smartctl -A /dev/@{d} | awk '/CRC/{print $NF}'
%wait 45 60
[@{now %a %b %e %H:%M:%S %Y}] ata@{int 2 5}: SATA link up 6.0 Gbps (SStatus 133 SControl 300)
[@{now %a %b %e %H:%M:%S %Y}] ata@{int 2 5}.00: configured for UDMA/133
[@{now %a %b %e %H:%M:%S %Y}] ata@{int 2 5}: EH complete
@{int 900 4000}
%thought counter does not go back, but it does not go up either after ten gigabytes. good
$ btrfs scrub start -B -c 3 /data/photos | tail -4
%wait 60 90
Status:           finished
Rate:             @{int 480 620}.@{int 10 99}MiB/s
Error summary:    @{green no errors found}
%vim /etc/cron.d/btrfs-health
# any number above zero is news. and "single" should never come back
22 7 * * * root btrfs device stats -c /data >/dev/null || btrfs device stats /data | grep -v ' 0$'
23 7 * * * root btrfs filesystem df /data | grep 'Data, single'
%end
$ exit
%prompt
%wait .1 .3
logout
Connection to nas01.@{dom} closed.
%notes
loose cable at /dev/@{d}: the disk returned wrong data without an error. the file system noticed, by checksum
two pieces had only one copy. it was the wedding of @{first2}. back from the backup, checked, all photos there
everything is stored twice again, cable replaced, daily check added
a normal file system would have said nothing at all
%end
%shownotes
