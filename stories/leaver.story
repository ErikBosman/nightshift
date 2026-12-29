%title Last day of work
%about what went along with an employee who left
%group forensics
%let usb = HEX 14
%let t = epoch 5d4h
%log @{p6} left for a competitor. legal and the works council approved this check, company laptop only
%cd ~/cases/leaver
$ mkdir -p cases/leaver && cd $_ && cat order.txt
Scope:   laptop ws-@{int 100 480}, company account, last 30 days
Not in scope: private mail, private photos, messages
Signed:  @{p1}, @{p2}   @{ago 1d %e %B %Y}
%thought good that it is written down. not my job to read somebody's private life
$ ewfverify -q laptop.E01 && ewfmount laptop.E01 /mnt/ewf && sudo mount -o ro,show_sys_files /dev/mapper/bitlk /mnt/w
%secret [sudo] password for @{me}:
%wait 50 80
ewfverify: SUCCESS
$ rip.pl -r /mnt/w/Windows/System32/config/SYSTEM -p usbstor 2>/dev/null | grep -A3 'Disk&Ven'
%wait 1 2
Disk&Ven_SanDisk&Prod_Extreme [@{ago 200d %a %b %e %H:%M:%S %Y}]
  S/N: @{hex 12}&0
Disk&Ven_Samsung&Prod_T7 [@{red @{at t 0 %a %b %e %H:%M:%S %Y}}]
  S/N: @{usb}&0
%thought a fast external disk, plugged in for the first time on the last day but two. what was opened from it
$ LECmd.exe -d /mnt/w/Users/@{u6}/AppData/Roaming/Microsoft/Windows/Recent --csv . -q >/dev/null; csvcut -c SourceModified,LocalPath,VolumeSerialNumber *_LECmd*.csv | grep '@{at t 0 %Y-%m-%d}' | grep 'E:' | head -7
%wait 3 6
@{at t 200 %Y-%m-%d %H:%M:%S},E:\holiday\IMG_@{int 1000 9000}.jpg,@{up @{hex 8}}
@{at t 900 %Y-%m-%d %H:%M:%S},@{red E:\w\customers-all.xlsx},@{up @{hex 8}}
@{at t 940 %Y-%m-%d %H:%M:%S},@{red E:\w\prices @{now %Y}.xlsx},@{up @{hex 8}}
%thought folder "holiday" is private. not looking in there. folder "w" is ours
$ MFTECmd.exe -f '/mnt/w/$Extend/$J' --csv . -q >/dev/null; csvgrep -c ParentPath -r 'Sales|Customers' *_J*.csv | csvcut -c UpdateTimestamp,UpdateReasons,Name | grep '@{at t 0 %Y-%m-%d}' | grep -c .
%wait 12 25
@{int 3 9}
%thought few changes on the laptop itself. copying leaves traces at the other side: the file server
$ ssh files.@{dom} "sudo journalctl -t smbd_audit --since '@{at t -3600 %Y-%m-%d %H:%M}' --until '@{at t 7200 %Y-%m-%d %H:%M}' -o cat | grep '^@{u6}|' | grep -E 'openat|pread' | awk -F'|' '{print \$NF}' | cut -d/ -f1-3 | sort | uniq -c | sort -rn | head -6"
%wait 3 7
    @{int 1200 2900} sales/Customers/@{now %Y}
     @{int 300 800} sales/Customers/@{ago 370d %Y}
      @{int 90 200} sales/Prices
       @{int 2 9} sales/Templates
$ ssh files.@{dom} "sudo journalctl -t smbd_audit --since -90d -o short-iso | grep '|@{u6}\||@{u6}|' | cut -c1-10 | sort | uniq -c | sort -rn | head -4"
%wait 6 12
    @{red @{int 2100 3900}} @{at t 0 %Y-%m-%d}
     @{int 90 210} @{ago 20d %Y-%m-%d}
     @{int 80 90} @{ago 41d %Y-%m-%d}
     @{int 60 80} @{ago 12d %Y-%m-%d}
%thought twenty times a normal day. in one hour. nobody reads customers at that speed
%thought and by mail or cloud?
$ ssh mail01.@{dom} "sudo zgrep -h 'from=<@{u6}@@{dom}>' /var/log/maillog* | grep -oE 'size=[0-9]+|to=<[^>]+>' | paste - - | sort -t= -k2 -rn | grep -v @{dom} | head -3"; zgrep -hE '@{net}\.@{int 60 190} .*(drive|dropbox|wetransfer)' ~/logs-copy/proxy-*.gz | awk '$4=="POST"' | wc -l
%wait 3 7
size=@{int 20000 90000}	to=<info@@{pick bakery;florist;garage}.example>
0
%thought nothing there. just the disk
%thought now the honest question: was this @{first6} working, or taking along? what did the screen do in that hour
$ EvtxECmd.exe -f /mnt/w/Windows/System32/winevt/Logs/Security.evtx --inc 4800,4801 --csv . -q >/dev/null; csvcut -c TimeCreated,MapDescription *_EvtxECmd*.csv | grep '@{at t 0 %Y-%m-%d}'
%wait 4 9
@{at t -1500 %Y-%m-%d %H:%M:%S},The workstation was locked
@{at t -120 %Y-%m-%d %H:%M:%S},The workstation was unlocked
@{at t 3300 %Y-%m-%d %H:%M:%S},The workstation was locked
$ csvgrep -c ParentPath -r 'E:' *_J*.csv | wc -l; csvgrep -c Name -r 'handover' *_J*.csv | csvcut -c UpdateTimestamp,Name | tail -2
%wait 2 4
0
@{ago 6d %Y-%m-%d %H:%M:%S},handover to @{first7}.docx
@{ago 5d %Y-%m-%d %H:%M:%S},handover to @{first7}.docx
%thought also wrote a neat handover. people are never only one thing
%vim report.md
# Check of company laptop, employee who left

Within the agreed scope, facts only:

1. @{at t 0 %e %B, %H:%M}: an external disk was connected (serial @{usb}).
   First time on this laptop.
2. In the hour after that the account read about 20 times as many customer
   files from the server as on a busy day.
3. At least two of those files were opened from the external disk.
4. No sign of sending by mail or cloud.

Not looked at: folder `holiday` on the disk, private mail, photos.
Not known: whether the files were still used afterwards.

Advice: ask for the disk and the files in a normal letter first. Most
people give them back.
%end
$ sudo umount /mnt/w && sudo umount /mnt/ewf; sha256sum report.md | cut -c1-40; rm -f *_LECmd* *_J* *_EvtxECmd*
%wait 1 2
@{hex 40}
%notes
external disk on @{at t 0 %e %B}, whole customer folder copied within an hour
report for @{first1} and @{first2}, facts only. private folders not opened
the account could read ten years of customers. nobody needs that. ask sales for shorter access
%end
%shownotes
