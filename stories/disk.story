%title Disk image
%about recovering deleted files from a disk image
%group forensics
%let start = 1128448
%let ino = int 41000 88000
%let sz = int 180000 900000
%let t0 = epoch 60h
%let usb = HEX 12
%log laptop of @{u6}, disk image
%cd ~/cases/@{org}/disk
$ cd cases/@{org}/disk && cat chain-of-custody.txt
item    1x laptop, serial @{HEX 8}, user @{u6}
taken   @{ago 1d %Y-%m-%d %H:%M} by @{p2}, sealed
imaged  @{ago 20h %Y-%m-%d %H:%M} by @{me}, write blocker used
$ ewfinfo laptop.E01 | grep -E 'Acquisition date|Media size|MD5'
	Acquisition date:	@{ago 20h %a %b %e %H:%M:%S %Y}
	Media size:		238 GiB (256060514304 bytes)
	MD5:			@{hex 32}
$ ewfverify -q laptop.E01
%wait 25 45
ewfverify: SUCCESS
$ sudo ewfmount laptop.E01 /mnt/ewf && sudo mmls /mnt/ewf/ewf1
%wait 1 2
ewfmount 20140816

GUID Partition Table (EFI)
Offset Sector: 0
Units are in 512-byte sectors

      Slot      Start        End          Length       Description
000:  Meta      0000000000   0000000000   0000000001   Safety Table
001:  -------   0000000000   0000002047   0000002048   Unallocated
002:  Meta      0000000001   0000000001   0000000001   GPT Header
003:  Meta      0000000002   0000000033   0000000032   Partition Table
004:  000       0000002048   0000206847   0000204800   EFI system partition
005:  001       0000206848   0001128447   0000921600   Recovery
006:  002       000@{start}   0500117503   0498989056   Basic data partition
$ sudo fsstat -o @{start} /mnt/ewf/ewf1 | head -8
FILE SYSTEM INFORMATION
--------------------------------------------
File System Type: NTFS
Volume Serial Number: @{HEX 16}
OEM Name: NTFS
Volume Name: OS
Version: Windows XP

$ sudo fls -r -p -d -o @{start} /mnt/ewf/ewf1 | grep -i 'users/@{u6}' | head -14
%wait 12 24
r/r * @{ino}-128-1:	Users/@{u6}/Documents/offer_final_v3.xlsx
r/r * @{calc ino + 4}-128-1:	Users/@{u6}/Documents/customers_all.csv
r/r * @{calc ino + 9}-128-3:	Users/@{u6}/Documents/pricing_@{at t0 0 %Y}.xlsx
r/r * @{calc ino + 31}-128-1:	Users/@{u6}/Desktop/todo-before-leaving.txt
r/r * @{calc ino + 57}-128-4:	Users/@{u6}/Downloads/sdelete.zip
r/r * @{calc ino + 58}-128-1(realloc):	Users/@{u6}/Downloads/sdelete64.exe
%thought deleted, and a wipe tool in the downloads. did they run it
$ sudo icat -o @{start} /mnt/ewf/ewf1 @{calc ino + 31}-128-1
- hand in badge
- copy contacts
- customer list!!
- clean laptop
- cake for the team
%thought the cake makes it worse somehow
$ sudo istat -o @{start} /mnt/ewf/ewf1 @{calc ino + 4} | sed -n '1,22p'
MFT Entry Header Values:
Entry: @{calc ino + 4}        Sequence: @{int 2 19}
$LogFile Sequence Number: @{int 1000000000 2000000000}
Not Allocated File
Links: 1

$STANDARD_INFORMATION Attribute Values:
Flags: Archive
Owner ID: 0
Created:	@{at t0 -8400 %Y-%m-%d %H:%M:%S}.@{int 100000000 999999999} (@{now %Z})
File Modified:	@{at t0 -8391 %Y-%m-%d %H:%M:%S}.@{int 100000000 999999999} (@{now %Z})
MFT Modified:	@{at t0 210 %Y-%m-%d %H:%M:%S}.@{int 100000000 999999999} (@{now %Z})
Accessed:	@{at t0 95 %Y-%m-%d %H:%M:%S}.@{int 100000000 999999999} (@{now %Z})

$FILE_NAME Attribute Values:
Flags: Archive
Name: customers_all.csv
Parent MFT Entry: @{int 2000 9000} 	Sequence: 3
Allocated Size: @{calc (sz // 4096 + 1) * 4096}   	Actual Size: @{sz}

Attributes:
Type: $DATA (128-1)   Name: N/A   Non-Resident   size: @{sz}  init_size: @{sz}
$ sudo icat -r -o @{start} /mnt/ewf/ewf1 @{calc ino + 4}-128-1 > out/customers_all.csv; ls -l out; head -3 out/customers_all.csv
total @{calc sz // 1024 + 4}
-rw-r--r--. 1 @{me} @{me} @{sz} @{now %b %e %H:%M} customers_all.csv
id,name,contact,phone,yearly
1001,Example Foods Ltd,contact@example.com,555-0101,@{int 10000 90000}
1002,Example Metals,contact@example.org,555-0144,@{int 10000 90000}
%thought complete. no wipe pattern, so sdelete never ran on this one
$ sudo fls -r -p -m C: -o @{start} /mnt/ewf/ewf1 > body.txt && mactime -b body.txt -d -z @{now %Z} @{at t0 -9000 %Y-%m-%d}..@{at t0 90000 %Y-%m-%d} > timeline.csv; wc -l timeline.csv
%wait 30 55
@{int 9000 40000} timeline.csv
$ grep -E '@{u6}/(Documents|Desktop|Downloads)|USBSTOR|Prefetch/(SDELETE|EXCEL)' timeline.csv | cut -d, -f1,3,8 | tail -12
@{at t0 -8400 %a %b %d %Y %H:%M:%S},...b,"C:/Users/@{u6}/Documents/customers_all.csv"
@{at t0 -8391 %a %b %d %Y %H:%M:%S},m...,"C:/Users/@{u6}/Documents/customers_all.csv"
@{at t0 -7711 %a %b %d %Y %H:%M:%S},macb,"C:/Windows/Prefetch/EXCEL.EXE-@{HEX 8}.pf"
@{at t0 60 %a %b %d %Y %H:%M:%S},.a..,"C:/Users/@{u6}/Documents/offer_final_v3.xlsx"
@{at t0 95 %a %b %d %Y %H:%M:%S},.a..,"C:/Users/@{u6}/Documents/customers_all.csv"
@{at t0 98 %a %b %d %Y %H:%M:%S},.a..,"C:/Users/@{u6}/Documents/pricing_@{at t0 0 %Y}.xlsx"
@{at t0 171 %a %b %d %Y %H:%M:%S},...b,"C:/Users/@{u6}/Downloads/sdelete.zip"
@{at t0 210 %a %b %d %Y %H:%M:%S},..c.,"C:/Users/@{u6}/Documents/customers_all.csv"
%thought three files read within a minute, wipe tool, delete. where did they go. usb
$ sudo icat -o @{start} /mnt/ewf/ewf1 $(sudo ifind -n Windows/System32/config/SYSTEM -o @{start} /mnt/ewf/ewf1) > out/SYSTEM && regipy-plugins-run out/SYSTEM -p usbstor_plugin -o usb.json -q; jq -c '.usbstor_plugin[] | {device_name, serial_number, last_write}' usb.json
%wait 3 7
{"device_name":"Generic Flash Disk USB Device","serial_number":"@{usb}","last_write":"@{at t0 41 %Y-%m-%dT%H:%M:%S}"}
{"device_name":"Office Backup Disk","serial_number":"@{HEX 12}","last_write":"@{ago 210d %Y-%m-%dT%H:%M:%S}"}
%thought stick goes in, 19 seconds later the first file is read
$ LECmd -d out/recent --csv . -q >/dev/null; csvcut -c TargetAccessed,DriveType,VolumeSerialNumber,LocalPath LECmd_Output.csv | csvlook
%wait 2 4
| TargetAccessed      | DriveType       | VolumeSerialNumber | LocalPath              |
| ------------------- | --------------- | ------------------ | ---------------------- |
| @{at t0 101 %Y-%m-%d %H:%M:%S} | Removable       | @{HEX 8}           | E:\customers_all.csv   |
| @{at t0 106 %Y-%m-%d %H:%M:%S} | Removable       | @{HEX 8}           | E:\pricing_@{at t0 0 %Y}.xlsx   |
| @{at t0 -7720 %Y-%m-%d %H:%M:%S} | Fixed           | @{HEX 8}           | C:\Users\@{u6}\Do... |
%thought opened from E: to check the copy. that is as clear as it gets
$ sudo umount /mnt/ewf && sha256sum out/customers_all.csv timeline.csv usb.json > hashes.txt && cat hashes.txt
%wait .4 1
@{hex 64}  out/customers_all.csv
@{hex 64}  timeline.csv
@{hex 64}  usb.json
%notes
@{at t0 41 %a %H:%M:%S} usb stick connected, serial @{usb}
@{at t0 60 %H:%M:%S} three files read, @{at t0 101 %H:%M:%S} opened again from the stick
@{at t0 171 %H:%M:%S} sdelete downloaded, never started. files deleted by hand @{at t0 210 %H:%M:%S}
customers_all.csv recovered, complete. hashes in hashes.txt
facts only in the report. what it means is for the lawyers
%end
%vim report.md
# Laptop of @{u6}

All times are local time. The image was verified before and after.

| Time | What |
| --- | --- |
| @{at t0 -8400 %d %b %H:%M:%S} | customers_all.csv is created |
| @{at t0 41 %d %b %H:%M:%S} | USB stick connected, serial @{usb} |
| @{at t0 95 %d %b %H:%M:%S} | customers_all.csv is read |
| @{at t0 101 %d %b %H:%M:%S} | the same file is opened from the stick |
| @{at t0 210 %d %b %H:%M:%S} | the file is deleted from the laptop |

The deleted file could be recovered in full. A wipe tool was downloaded.
There is no trace that it was started.

## What we do not know

- Who was behind the laptop. The account was @{u6}.
- Where the stick is now, and whether it was used elsewhere.
%end
%shownotes
