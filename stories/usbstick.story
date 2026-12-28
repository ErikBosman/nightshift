%title USB stick
%about a USB stick from the car park, opened the careful way
%group forensics
%let ser = HEX 16
%let sz = 15728640
%let h = hex 64
%log usb stick, found by @{p7} next to the bicycles
%cd ~/lab/usb
$ mkdir -p lab/usb && cd $_
%thought old laptop, no network, no disk of mine mounted. and the stick through a write blocker
$ nmcli networking off; cat /sys/bus/usb/drivers_autoprobe; lsblk -d -o NAME,SIZE,MODEL
1
NAME     SIZE MODEL
nvme0n1 238G  Lab disk
%thought it could also be a keyboard that looks like a stick. do not let the kernel attach anything
$ echo 0 | sudo tee /sys/bus/usb/drivers_autoprobe && sudo dmesg -Tw
%secret [sudo] password for @{me}:
0
%wait 9 18
%pace .1
[@{now %a %b %e %H:%M:%S %Y}] usb 1-2: new high-speed USB device number @{int 5 30} using xhci_hcd
[@{now %a %b %e %H:%M:%S %Y}] usb 1-2: New USB device found, idVendor=0781, idProduct=5567, bcdDevice= 1.00
[@{now %a %b %e %H:%M:%S %Y}] usb 1-2: New USB device strings: Mfr=1, Product=2, SerialNumber=3
[@{now %a %b %e %H:%M:%S %Y}] usb 1-2: Product: Cruzer Blade
[@{now %a %b %e %H:%M:%S %Y}] usb 1-2: SerialNumber: @{ser}
%wait 1 2
^C
$ lsusb -v -d 0781:5567 2>/dev/null | grep -E 'bInterface(Class|Protocol)|bNumInterfaces'
    bNumInterfaces          1
      bInterfaceClass         8 Mass Storage
      bInterfaceProtocol     80 Bulk-Only
%thought one interface, storage only. no hidden keyboard. good
$ echo 1-2:1.0 | sudo tee /sys/bus/usb/drivers/usb-storage/bind; lsblk -o NAME,RO,SIZE,FSTYPE,LABEL /dev/sda
%wait 1 2
1-2:1.0
NAME   RO  SIZE FSTYPE LABEL
sda     1  7.5G
└─sda1  1  7.5G vfat   SALARIES
%thought "salaries". of course that is what it is called. everybody would click that
$ sudo dd if=/dev/sda of=stick.img bs=4M status=progress conv=noerror,sync
%bar 60 @{calc 80400000 * pct} bytes copied (@{pct}%), 1@{int 10 40} MB/s
@{int 1910 1920}+0 records in
@{int 1910 1920}+0 records out
$ sha256sum stick.img | tee stick.sha256; echo 1-2 | sudo tee /sys/bus/usb/drivers/usb/unbind
%wait 12 20
@{h}  stick.img
1-2
%thought stick goes in a bag, from here on only the copy
$ mmls stick.img | tail -3; fls -r -o 2048 stick.img
     Slot      Start        End          Length       Description
001:  -------   0000000000   0000002047   0000002048   Unallocated
002:  000:000   0000002048   0@{sz}   0015726593   Win95 FAT32 (0x0c)
r/r 3:	SALARIES    (Volume Label Entry)
r/r 6:	Salaries @{now %Y}.xlsx.lnk
r/r 9:	desktop.ini
d/d 11:	System Volume Information
+ r/r 1030:	WPSettings.dat
d/d 13:	_data
+ r/r 1542:	view.dat
r/r * 15:	_ESUME.DOC
r/r * 18:	IMG_@{int 1000 9000}.JPG
r/r * 20:	IMG_@{int 1000 9000}.JPG
%thought a shortcut that acts as a spreadsheet, and a hidden folder. there are deleted files too
$ icat -o 2048 stick.img 6 > s.lnk && lnkparse s.lnk | grep -E 'Relative|Arguments|Icon|Creation|Machine|Description'
%wait .6 1.4
   Description: Microsoft Excel Worksheet
   Relative path: ..\..\Windows\System32\cmd.exe
   Command line arguments: /c start "" excel & start /min rundll32 _data\view.dat,Open
   Icon location: C:\Program Files\Microsoft Office\root\Office16\EXCEL.EXE
   Creation time: @{ago 40d %Y-%m-%d %H:%M:%S}
   Machine identifier: desktop-@{hex 7}
%thought opens excel, so you think it works, and loads view.dat behind your back
$ icat -o 2048 stick.img 1542 > view.dat && file view.dat && sha256sum view.dat
view.dat: PE32+ executable (DLL) (GUI) x86-64, for MS Windows, 6 sections
@{hex 64}  view.dat
$ python3 -c "
%+ import pefile, time
%+ p = pefile.PE('view.dat')
%+ print(time.strftime('%F %T', time.gmtime(p.FILE_HEADER.TimeDateStamp)))
%+ for s in p.sections: print(s.Name.rstrip(b'\0').decode(), s.SizeOfRawData, round(s.get_entropy(), 2))
%+ for i in p.DIRECTORY_ENTRY_IMPORT: print(i.dll.decode(), len(i.imports))"
%wait .5 1.2
@{ago 41d %Y-%m-%d %H:%M:%S}
.text 41472 6.31
.rdata 18944 4.88
.data 2560 2.1
.pdata 2048 4.02
.rsrc @{int 160000 260000} @{yellow 7.98}
.reloc 512 2.47
KERNEL32.dll 71
WINHTTP.dll 9
ADVAPI32.dll 6
%thought resource with entropy 7.98: something is packed in there. and winhttp to phone home
$ strings -el view.dat | grep -iE 'http|\.example|user-agent|mozilla' ; floss -q view.dat 2>/dev/null | grep -E '\.example|/[a-z]+/[a-z]+'
%wait 8 16
Mozilla/5.0 (Windows NT 10.0; Win64; x64)
@{badname}
/news/latest
%thought is that name known here
$ ls ../../logs-copy/ && zgrep -hF '@{badname}' ../../logs-copy/dns-*.gz | awk '{print $1, $3}' | sort | uniq -c
%wait 2 5
dns-@{ago 3d %Y%m%d}.gz  dns-@{ago 2d %Y%m%d}.gz  dns-@{ago 1d %Y%m%d}.gz  dns-@{ago 0d %Y%m%d}.gz
      @{int 40 200} @{ago 1d %Y-%m-%d} @{ip}
%thought no. somebody already put one in. so there were more sticks
$ grep -h '@{ip}' ../../logs-copy/leases.txt | head -1
@{ip} @{mac} ws-@{int 100 499} @{u9}
%thought phone first, that machine has to come off the network
%think 60 100
%thought @{first9} found one too, yesterday, at the same place. pulled the cable. now the deleted files
$ icat -r -o 2048 stick.img 15 > resume.doc; icat -r -o 2048 stick.img 18 > a.jpg; file resume.doc a.jpg; exiftool -Author -LastModifiedBy -Company resume.doc
%wait .5 1.2
resume.doc: Composite Document File V2 Document, Little Endian, Os: Windows, Version 10.0
a.jpg: JPEG image data, Exif standard: [TIFF image data, little-endian, direntries=11], baseline, precision 8, 4032x3024
Author                          : user
Last Modified By                : user
Company                         :
%thought old contents of somebody who sold their stick second-hand. nothing to do with it, and not my business. i stop there
$ rm resume.doc a.jpg
%vim yara/stick.yar
rule usb_salaries_loader
{
    meta:
        description = "Loader from the USB sticks in the car park"
        date = "@{now %Y-%m-%d}"
    strings:
        $path = "/news/latest" wide ascii
        $export = "Open" ascii fullword
        $host = "@{badname}" wide ascii
    condition:
        uint16(0) == 0x5A4D and filesize < 500KB and $export and ($path or $host)
}
%end
$ yara yara/stick.yar . && yara -r yara/stick.yar /usr/lib64 | wc -l
%wait 6 12
usb_salaries_loader ./view.dat
0
%vim intranet.md
# Did you find a USB stick?

Someone left USB sticks around our building this week. The label says
SALARIES. There is malware on them, no salaries.

- Do not plug it in, also not at home, also not "just to see whose it is".
- Bring it to the IT desk. We have cake.
- Did you already try it? Call us right away. Nobody will be angry, and we
  can still prevent damage today.

Thank you @{first7}, for bringing the first one.
%end
%notes
stick @{ser}: shortcut disguised as a spreadsheet, starts view.dat, contacts @{badname}
at least two sticks. ws of @{u9} was infected since yesterday, off the network now
yara rule and dns name go to the edr. image + hash kept, old private files not read
ask security to walk around the building and look at the camera images
%end
$ echo 1 | sudo tee /sys/bus/usb/drivers_autoprobe && nmcli networking on
1
%shownotes
