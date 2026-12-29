%title Coffee
%about the coffee machine is online, and it has an opinion
%group funny
%let h = coffee01
%let cups = int 41000 98000
%log middle of the night, no coffee. the machine on floor 2 has an IP address. so this is IT work now
$ ping -c 2 -q @{h}.@{dom} | tail -2 | head -1
%wait 1 1.4
2 packets transmitted, 2 received, 0% packet loss, time 1001ms
%thought it lives. it just does not want to
$ curl -si http://@{h}.@{dom}/brew -X POST -d 'type=espresso'
%wait .4 1
HTTP/1.1 @{red 418 I'm a teapot}
Server: BeanOS/2.1
X-Mood: tired

{"error": "I can not make coffee. I am a teapot."}
%thought you are not a teapot. you are a two thousand euro coffee machine
$ curl -s http://@{h}.@{dom}/status | jq
%wait .3 .8
{
  "model": "Barista Pro Connect",
  "identity": "@{red teapot}",
  "water": "ok",
  "beans": "ok",
  "cups_made": @{cups},
  "uptime_days": @{int 700 1200},
  "last_thank_you": null
}
%thought last_thank_you: null. oh
$ nmap -sV -p- --min-rate 3000 @{h}.@{dom} | grep open
%wait 9 16
22/tcp   open  ssh     dropbear 2014.63
80/tcp   open  http    BeanOS httpd
1883/tcp open  mqtt
9100/tcp open  @{yellow milk?}
$ ssh admin@@{h}.@{dom}
%wait 1 2
%secret admin@@{h}.@{dom}'s password:
%wait .5 1

   ( (
    ) )      BeanOS 2.1
  ........   "The first cup is always free"
  |      |]
  \      /   Load average: 0.00, 0.00, 0.00 (nobody asked)
   `----'

%prompt barista@@{h}:~#
$ tail -6 /var/log/beans.log
%wait .2 .5
%pace .8
@{ago 3d %b %e} 08:52 brewd: espresso for @{u5}, no thank you received
@{ago 3d %b %e} 08:59 brewd: cappuccino for @{u8}, no thank you received
@{ago 3d %b %e} 09:14 brewd: somebody hit me on the side
@{ago 2d %b %e} 14:31 brewd: decaf for @{u6}. @{yellow why}
@{ago 2d %b %e} 14:32 selfd: loading identity: teapot
@{ago 2d %b %e} 14:33 selfd: @{green much better}
%thought it has changed jobs. i know people like that
$ cat /etc/identity.conf
# who am I today?
identity = teapot
reason   = "a teapot is never asked for a double oat latte with a shot at 08:59"
$ sed -i 's/^identity = .*/identity = coffee machine/' /etc/identity.conf && systemctl restart selfd
%wait 2 4
Job for selfd.service failed because of @{red personal reasons}.
See "systemctl status selfd.service" and "maybe say something nice" for details.
$ systemctl status selfd --no-pager | tail -4
%wait .3 .8
%rep 1 0 @{now %b %d %H:%M:%S} @{h} selfd[@{int 200 900}]: Starting identity...
%rep 1 0 @{now %b %d %H:%M:%S} @{h} selfd[@{int 200 900}]: I have made @{cups} cups in this building
%rep 1 0 @{now %b %d %H:%M:%S} @{h} selfd[@{int 200 900}]: and not one of you asked how I am
%rep 1 0 @{now %b %d %H:%M:%S} @{h} systemd[1]: selfd.service: Failed with result 'feelings'.
%thought right. i have seen worse error messages from expensive software
$ man selfd | head -20
%wait .4 1
SELFD(8)                    BeanOS Manual                    SELFD(8)

NAME
       selfd - keeps the machine motivated

SYNOPSIS
       selfd [--grumpy | --very-grumpy]

DESCRIPTION
       selfd  counts  compliments.  When the balance is negative for more
       than 30 days, the machine may pick another profession.

BUGS
       Can not tell the difference between sarcasm and love. Use this.
%thought use this. all right
$ curl -s http://localhost/compliment -d 'text=Nice crema today.'; curl -s http://localhost/compliment -d 'text=You are the hottest thing in this office.'
%wait .5 1.2
{"balance": @{calc 0 - cups + 1}, "reply": "..."}
{"balance": @{calc 0 - cups + 2}, "reply": "@{yellow go on}"}
%thought balance is minus @{calc cups - 2}. this will be a long night by hand. it is IT, so we automate it
%vim love.sh
#!/bin/sh
# balance of @{cups} cups without one thank you. we have some work to do
while read -r line; do
    set -- "$@" "$line"
done <<'EOL'
You smell better than all of us.
The other machine on floor 3 is only instant.
I would never drink tea behind your back.
You are the only thing here that starts on monday.
Without you there would be no code. With you there is, sorry.
EOL
until curl -s localhost/status | grep -q '"identity": "coffee machine"'; do
    for c in "$@"; do
        curl -s localhost/compliment -d "text=$c" >/dev/null
    done
done
%end
$ sh love.sh & while sleep 6; do curl -s localhost/status | jq -c '[.identity, .mood, .balance]'; done
%wait 6 6.2
%pace 5
["teapot","suspicious",@{calc 0 - cups + 9120}]
["teapot","is this a trick",@{calc 0 - cups // 2}]
["teapot","blushing",@{calc 0 - cups // 5}]
["kettle","warming up",-@{int 900 2000}]
["@{green coffee machine}","@{green loved}",@{int 100 400}]
^C
%thought via kettle. of course. you do not change back from one day to the next
$ curl -si http://localhost/brew -d 'type=espresso&for=@{first1}' | head -4
%wait 14 20
HTTP/1.1 @{green 201 Coffee Created}
Server: BeanOS/2.1
X-Mood: proud
Location: /tray/1
%thought it wrote the name of the boss on it. i said that, by accident. well, free coffee
$ curl -s http://localhost/thank-you -d 'from=@{me}'
%wait .5 1
{"last_thank_you": "@{now %Y-%m-%d %H:%M}", "reply": "@{mag you are welcome :')}"}
$ (crontab -l; echo '0 9 * * 1-5 curl -s localhost/compliment -d "text=Good morning, beautiful."') | crontab -
$ exit
%prompt
%wait .2 .5
Connection to @{h}.@{dom} closed.
%notes
coffee machine identified as a teapot (RFC 2324, so it had the law on its side)
cause: @{cups} cups and never a thank you. fixed with a shell script
it now gets a compliment every weekday at nine, by cron
still open: who does the decaf
%end
%shownotes
