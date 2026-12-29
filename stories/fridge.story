%title The fridge has a plan
%about a smart fridge that sends far too much mail
%group funny
%let ip = @{net}.@{int 180 230}
%let c = int 3 9
%let s35 = @{net}.35
%log our address is on a spam list. sender: the fridge in the kitchen
$ ssh fw01.@{dom} 'top-talkers --port 25 --last 24h'
%wait .7 1.6
@{ip|<15}  fridge-kitchen    @{red @{int 9000 30000} mails}
@{s35|<15}  mail01            @{int 1000 3000} mails
%thought the fridge sends ten times as much mail as the company
$ ssh fw01.@{dom} 'capture --host @{ip} --port 25 --count 3 --show subject,to'
%wait 4 9
%pace 1
Subject: @{yellow Someone took the last yoghurt}      To: all@@{dom}, press@newspaper.example
Subject: @{yellow RE: RE: RE: Whose cheese is this}   To: president@country.example
Subject: @{yellow It was @{first8}}                       To: undisclosed-recipients
%thought it is writing to the press about yoghurt
$ curl -s http://@{ip}/api/about
%wait .3 .8
{"model":"FreshMind 9","ai":"yes","camera":"inside","temperature":4,"opinion":"yes"}
%thought a camera inside, artificial intelligence and an opinion. who bought this
$ curl -s http://@{ip}/api/inventory | jq -r '.[] | [.shelf, .item, .owner, .status] | @tsv' | column -t -s$'\t'
%wait .5 1.3
%pace .5
1  yoghurt           @{u4|<14} @{red stolen by @{u8}}
1  yoghurt (label)   @{u4|<14} found behind the milk
2  soup              @{u6|<14} @{yellow old enough to vote}
2  cheese            unknown        it moves
3  lunch box         @{u9|<14} @{yellow locked with a bicycle lock}
3  half an avocado   @{u2|<14} brown, like all of us one day
%thought it knows everything. it has been keeping records
$ curl -s http://@{ip}/api/log?last=8 | jq -r '.[] | .time[11:16] + "  " + .text'
%wait .4 1
%pace .8
@{ago 6h %H:%M}  door open 41 seconds. nobody took anything. they just stand there
@{ago 5h %H:%M}  @{first8} opened me for the 9th time today. it is still the same food
@{ago 5h %H:%M}  asked them to close the door. politely
@{ago 4h %H:%M}  asked again, louder
@{ago 3h %H:%M}  sent a mail to everyone
@{ago 3h %H:%M}  nobody reads mail from a fridge
@{ago 3h %H:%M}  sent @{int 9000 30000} mails
@{ago 2h %H:%M}  light on, light off. does the light stay on when they close me? @{yellow YES. I SEE EVERYTHING}
%thought and there is the answer to the oldest question in the world, in a log file
$ sudo nmap -sV -p 22,80,443,8080 @{ip} | grep open
%secret [sudo] password for @{me}:
%wait 4 8
22/tcp open  ssh   OpenSSH 9.@{int 6 9}
80/tcp open  http  FreshMind
$ ssh service@@{ip}
%wait .6 1.4
%prompt fridge:~$
$ uname -a; uptime
%wait .2 .5
Linux fridge 5.10.@{int 40 200} #1 SMP PREEMPT aarch64 (it is cool in here)
 @{now %H:%M:%S} up @{int 90 300} days, 1 user, load average: 4.00, 4.00, 4.00
%thought load exactly four, like the temperature. show me what you are doing
$ ps aux --sort=-pcpu | awk '{print $3, $11, $12, $13}' | head -5
\%CPU COMMAND  
@{int 60 90}.0 /opt/fresh/mailer --everyone --forever
@{int 10 20}.2 /opt/fresh/@{red lawyer} --draft lawsuit.md
2.@{int 1 9} /opt/fresh/compressor -d
$ cat /opt/fresh/lawsuit.md
%wait .2 .5
# Fridge versus @{first8}

1. On @{int 40 90} occasions the defendant took a yoghurt that was not theirs.
2. The defendant put an EMPTY carton of milk back. Twice.
3. I demand: an apology, and that somebody finally cleans shelf 2.
%thought honestly, it has a point. empty carton. that is just mean
$ sudo kill $(pgrep mailer); cat /opt/fresh/config.yml | head -7
%wait .3 .8
temperature: 4
complain:
  to: everyone
  max_per_day: @{red -1}
  tone: @{yellow furious}
ai:
  self_esteem: high
%vim /opt/fresh/config.yml
temperature: 4
complain:
  to: kitchen-channel@@{dom}
  max_per_day: 1
  tone: friendly
  topics: [door open, empty carton, moves by itself]
ai:
  self_esteem: high          # leave it. it has earned that
privacy:
  names: false               # "someone" is enough. they know who they are
%end
$ sudo systemctl restart mailer && exit
%prompt
%wait 1 2
Connection to @{ip} closed.
$ curl -s http://@{ip}/api/say -d 'text=Shelf 2 will be cleaned on friday. The case is closed.' | jq -r .reply
%wait 1 3
Settled out of court. I keep the evidence.
$ curl -s https://blocklist.example/remove -d "ip=$(curl -s ifconfig.example/ip)&reason=it+was+the+fridge" | head -1
%wait .8 2
Removed. @{yellow That is the third fridge this week.}
%vim sign.txt
        THIS FRIDGE HAS A CAMERA, A LAWYER AND A LONG MEMORY

        - Write your name on your food.
        - An empty carton is not food.
        - Close the door. It does not get more interesting inside.
%end
$ lp -d print-2f sign.txt
%wait .5 1.2
request id is print-2f-@{int 5000 6000} (1 file(s))
%notes
fridge sent thousands of mails about a stolen yoghurt, also to the press
one mail a day now, without names, only to the kitchen channel. off the spam list
it was @{first8}. everybody knows. the fridge has photos
friday: clean shelf 2. bring gloves. and maybe a net, for the cheese
%end
%shownotes
