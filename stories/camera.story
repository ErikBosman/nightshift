%title Camera
%about testing a cheap network camera before it goes on the wall
%group testing
%let cam = 192.168.77.@{int 20 90}
%let sn = HEX 10
%let cl = @{pick eu;us}-p2p.cloudcam.example
%let v = 2.@{int 1 9}.@{int 0 20}
%log camera for the entrance, bought for 39 euro. test network only
%cd ~/lab/camera
$ mkdir -p lab/camera && cd $_ && ip -br addr show lab0
lab0             UP             192.168.77.1/24
$ sudo tcpdump -ni lab0 -w boot.pcap -U & sleep 1; echo 'plug it in now'
%secret [sudo] password for @{me}:
[1] @{int 10000 90000}
plug it in now
%wait 35 60
$ sudo pkill tcpdump; tshark -r boot.pcap -Y 'dns.flags.response==0' -T fields -e ip.src -e dns.qry.name | sort | uniq -c
%wait 1 2
      1 @{cam}	pool.ntp.org
     12 @{cam}	@{cl}
      4 @{cam}	log.cloudcam.example
      1 @{cam}	www.example.com
%thought one minute old and it already wants to talk to three places. there is no internet here, bad luck
$ nmap -sV -p- -T4 @{cam}
%wait 38 65
Starting Nmap 7.98 ( https://nmap.org ) at @{now %Y-%m-%d %H:%M %Z}
Nmap scan report for @{cam}
Host is up (0.0011s latency).
Not shown: 65529 closed tcp ports (reset)
PORT      STATE SERVICE    VERSION
@{yellow 23/tcp    open  telnet     BusyBox telnetd}
80/tcp    open  http       mini_httpd 1.19
554/tcp   open  rtsp       (DESCRIBE without authentication)
8000/tcp  open  http-alt?
8899/tcp  open  soap       gSOAP 2.8 (ONVIF)
@{int 30000 49000}/tcp open  unknown
Service Info: Host: IPCAM; OS: Linux

Nmap done: 1 IP address (1 host up) scanned in @{int 38 64}.@{int 10 99} seconds
%thought telnet, and rtsp without a password. that did not take long
$ ffprobe -v error -show_entries stream=codec_name,width,height,r_frame_rate -of csv=p=0 rtsp://@{cam}/live/ch0
%wait 1 3
hevc,2304,1296,15/1
pcm_alaw,0,0,0/0
$ ffmpeg -v error -i rtsp://@{cam}/live/ch0 -frames:v 1 -y look.jpg && file look.jpg
%wait 1 3
look.jpg: JPEG image data, JFIF standard 1.02, baseline, precision 8, 2304x1296, components 3
%thought that is me, from behind, eating a sandwich. no password asked. it also records sound
$ curl -si http://@{cam}/ | head -8
HTTP/1.1 200 OK
Server: mini_httpd/1.19 19dec2003
Date: Thu, 01 Jan 1970 00:01:@{int 10 59} GMT
Content-Type: text/html
Connection: close

<html><head><title>IPCAM</title>
<script>if(!getCookie("user")) location="login.htm"; else location="main.htm"</script>
%thought server from 2003. and the login is checked in the browser, by a cookie. they cannot mean that
$ curl -s http://@{cam}/main.htm -o /dev/null -w '%{http_code}\n'; curl -s http://@{cam}/cgi-bin/param.cgi?cmd=getserverinfo
200
var model="C6-IP";
var softVersion="@{v}";
var startdate="1970-01-01 00:00:09";
var sn="@{sn}";
var cloud="@{cl}";
%thought they do mean that. everything answers without logging in
%thought is there newer firmware
$ curl -s "https://dl.cloudcam.example/fw/C6-IP/latest.txt"; curl -sO https://dl.cloudcam.example/fw/C6-IP/@{v}.bin && ls -l @{v}.bin
%wait 3 6
@{v}
-rw-r--r--. 1 @{me} @{me} @{int 7000000 7900000} @{now %b %e %H:%M} @{v}.bin
%thought already the newest. open it up
$ binwalk -e @{v}.bin | head -12
%wait 4 9

DECIMAL       HEXADECIMAL     DESCRIPTION
--------------------------------------------------------------------------------
64            0x40            uImage header, header size: 64 bytes, created: @{ago 900d %Y-%m-%d %H:%M:%S}, image size: 1786@{int 100 900} bytes, OS: Linux, CPU: ARM, image name: "Linux-3.4.35"
1835008       0x1C0000        Squashfs filesystem, little endian, version 4.0, compression:xz, size: 4@{int 100000 900000} bytes, 412 inodes, blocksize: 131072 bytes
6291456       0x600000        JFFS2 filesystem, little endian

$ cd _@{v}.bin.extracted/squashfs-root && cat etc/passwd etc/init.d/rcS | grep -vE '^#|^$' | head -12
%cd ~/lab/camera/_@{v}.bin.extracted/squashfs-root
root:$1$@{b64 8}$@{b64 22}:0:0::/root:/bin/sh
mount -a
mdev -s
telnetd &
insmod /lib/modules/sensor.ko
/app/cloudlink -s $(cat /mnt/sn) &
/app/ipcam &
sleep 5; [ -f /mnt/sd/debug.sh ] && sh /mnt/sd/debug.sh
%thought same root password in every camera they ever sold, and it runs a script from the sd card if you put one in
$ strings app/cloudlink | grep -iE 'udp|key|%s|http' | head -8
http://log.cloudcam.example/r.php?sn=%s&ssid=%s&psk=%s
p2p login sn=%s
udp hole punch to %s:%d
video relay start %s
aes key: %s
0123456789abcdef
%thought hold on. ssid and PSK. it sends the wifi password to the maker, over plain http
%cd ~/lab/camera
$ cd ~/lab/camera && tshark -r boot.pcap -Y 'udp && ip.dst!=192.168.77.0/24' -T fields -e udp.dstport -e data.data -c 3 | cut -c1-70
%wait 1 2
32100	f1300000
32100	f1300000
32100	f120002c@{hex 40}
%thought prove it. let the lab answer for log.cloudcam.example
$ echo 'address=/log.cloudcam.example/192.168.77.1' | sudo tee /etc/dnsmasq.d/lab.conf && sudo systemctl restart dnsmasq && sudo timeout 90 python3 -m http.server 80
address=/log.cloudcam.example/192.168.77.1
Serving HTTP on 0.0.0.0 port 80 (http://0.0.0.0:80/) ...
%wait 30 60
@{cam} - - [@{now %d/%b/%Y %H:%M:%S}] code 404, message File not found
@{cam} - - [@{now %d/%b/%Y %H:%M:%S}] "@{red GET /r.php?sn=@{sn}&ssid=lab-test&psk=just-for-testing HTTP/1.1}" 404 -
%wait 12 25
%thought there it is, in plain text
%vim advice.md
# Camera C6-IP: do not use

We tested it for one evening on a separate network, without internet.

1. Anyone on the same network can watch and listen. No password needed.
2. The login page is only a picture of a login page.
3. It sends the name and password of the wifi to the maker, unencrypted.
4. The administrator password is the same in all cameras and cannot be
   changed. There is no newer software.

None of this can be fixed by settings. Even without internet, number 1
stays.

For the entrance: a camera with a cable, from a maker that publishes
updates, on its own network. About 120 euro. Recording people at the door
also needs a sign, and somebody who deletes the images after some weeks.
%end
$ curl -s http://@{cam}/cgi-bin/param.cgi?cmd=reset >/dev/null; sudo rm /etc/dnsmasq.d/lab.conf && sudo systemctl restart dnsmasq
%wait 1 2
%notes
C6-IP @{v}: open video + sound, login checked in the browser, telnet with a fixed root password
sends wifi password to log.cloudcam.example over http. shown in the lab
advice: back to the shop. are there more of these in the building? search for mini_httpd 1.19
report to the maker, and to the national cyber centre because many shops sell it
%end
%shownotes
