%title The intruder has four paws
%about somebody typed very strange commands on a server
%group funny
%let cat = @{pick Pixel;Muffin;Waffle;Captain}
%let t = epoch 7h
%log alarm: unusual commands on @{server}, account @{u9}. this is no human
$ ssh @{server}
%wait .5 1.3
Last login: @{at t 0 %a %b %e %H:%M:%S %Y} from @{vpnip}
%prompt [root@@{server} ~]#
$ tail -9 /home/@{u9}/.bash_history
%wait .2 .5
cd /srv/app
git status
vim config.yml
jjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjj
;;;;;;;;;l,
sssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss2wwwwwwwwwwwww
[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[
yes
=-0099999999999999999999999999999999999999
%thought vim, and then this. some kind of encoded payload? a buffer overflow in readline?
$ sed -n '4,9p' /home/@{u9}/.bash_history | ent | head -2; sed -n '4,9p' /home/@{u9}/.bash_history | fold -w1 | sort | uniq -c | sort -rn | head -4 | paste -sd' '
%wait .3 .8
Entropy = @{yellow 2.1@{int 1 9}} bits per byte.
     65 s      43 j      38 9      38 [
%thought very low entropy. so no encryption. a tool that brute forces the shell with... one key at a time?
$ ausearch -k commands -ui @{int 1001 1040} -ts @{at t 0 %H:%M} -i 2>/dev/null | grep -oE 'proctitle=.*' | tail -3
%wait .5 1.4
proctitle=vim config.yml
proctitle=@{red yes}
proctitle=@{red yes}
%thought it started "yes". twice. it agrees with something
$ ps -C yes -o pid,etime,pcpu,args
    PID     ELAPSED %CPU COMMAND
@{int 10000 60000}    06:5@{int 1 9}:12 99.@{int 1 9} yes
%thought for seven hours it has been saying yes, as fast as it can. the most positive malware i have ever seen
%vim timing.py
"""Look at the time between keys. People, scripts and other animals all have a rhythm."""
import statistics
import sys

times = [float(x.split()[0]) for x in open(sys.argv[1])]
gaps = [b - a for a, b in zip(times, times[1:])]
print("keys", len(times))
print("median gap", round(statistics.median(gaps) * 1000), "ms")
print("longest pause", round(max(gaps)), "s")
print("keys at the same time", sum(g < .002 for g in gaps))
%end
$ python3 timing.py <(tlog-export --user @{u9} --since '@{at t 0 %H:%M}' --keys)
%wait .8 2
keys @{int 380 700}
median gap @{red 33 ms}
longest pause @{red @{int 900 2400} s}
keys at the same time @{red @{int 14 40}}
%thought 33 ms: that is key repeat. something is ON the keyboard. several keys at once, and a break of half an hour. it was sleeping
%thought wait
$ tlog-export --user @{u9} --since '@{at t 0 %H:%M}' --keys | awk '{print $2}' | sort -u | paste -sd' '
%wait .3 .8
, - 0 2 9 ; = [ j l s w
%vim paws.py
"""Draw which keys were pressed. Sizes in centimetres, for the report."""
ROWS = ["1234567890-=", " qwertyuiop[]", " asdfghjkl;'", "  zxcvbnm,./"]
pressed = set(",-029;=[jlsw")
for row in ROWS:
    print("  " + " ".join(k.upper() if k in pressed and k.isalpha() else "#" if k in pressed else "." if k != " " else " " for k in row))
%end
$ python3 paws.py
%wait .1 .3
%pace .5
  . @{red #} . . . . . . @{red #} @{red #} @{red #} @{red #}
    . @{red W} . . . . . . . . @{red #} .
    . @{red S} . . . . @{red J} . @{red L} @{red #} .
      . . . . . . . @{red #} . .
%pace 1
%thought two small ones on the left. two small ones in the middle. and one big area on the right. that is not an exploit, that is a bottom
$ grep -h '@{u9}' ~/inventory/people.csv; curl -s https://chat.@{dom}/api/users/@{u9}/status | jq -r .text
%wait .5 1.3
@{u9},@{p9},works from home on wednesday
working from home with my new colleague 🐈
%thought closed the case in eleven minutes. suspect: @{cat}. motive: warm laptop
$ pkill -u @{u9} yes; cat /srv/app/config.yml | head -8
%wait .2 .5
app:
  name: @{project}
  workers: 4
  timeout: 30
  motd: "@{yellow ;;;;;;;l,}"
database:
  host: db01.@{dom}
%thought and it saved the file. how. it takes most people a year to get out of vim
$ curl -s https://www.@{dom}/ | grep -o '<p class="motd">[^<]*'
%wait .3 .8
<p class="motd">;;;;;;;l,
%thought live since seven hours. how many complaints?
$ mysql helpdesk -Ne "select count(*) from tickets where created > now() - interval 7 hour; select body from tickets where body like '%;;;%'"
%wait .5 1.2
1
"love the new slogan on the home page, very brave"
$ git -C /srv/app checkout -q config.yml && systemctl reload app
%wait .8 1.8
%vim /etc/profile.d/paws.sh
# a human does not press the same key more than 25 times
case $- in *i*)
    _paws() {
        local last; last=$(fc -ln -1 2>/dev/null)
        if [[ $last =~ ([^[:space:]])\1{25} ]]; then
            echo "Hello @{cat}. Please get off the keyboard. Logging out."
            exit
        fi
    }
    PROMPT_COMMAND="_paws;${PROMPT_COMMAND}"
esac
%end
$ usermod -c '@{p9} (and @{cat})' @{u9} && getent passwd @{u9}
@{u9}:x:@{int 1001 1040}:1001:@{p9} (and @{cat}):/home/@{u9}:/bin/bash
$ exit
%prompt
%wait .1 .3
logout
Connection to @{server} closed.
%notes
incident solved. attacker: @{cat}, about 4 kg, black, came in over the laptop of @{first9}
damage: a new slogan on the home page and one processor that said yes for seven hours
servers now log out when a paw is detected
note: @{cat} can quit vim. ask for tips
%end
%shownotes
