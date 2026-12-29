%title The voice of the director
%about a phone call from somebody who did not call
%group ai
%let f = voicemail-@{now %m%d}.wav
%let amt = int 38 94
%let v1 = @{u1}-01.wav
%let v2 = @{u1}-02.wav
%let v3 = @{u1}-03.wav
%log finance got a voicemail of @{p1}: transfer @{amt}.000 euros, today, secret. @{first7} did not trust it
%cd ~/cases/voice
$ mkdir -p cases/voice && cd $_ && scp -q pbx.@{dom}:/var/spool/asterisk/voicemail/finance/INBOX/msg0003.wav @{f} && scp -q pbx.@{dom}:/var/spool/asterisk/voicemail/finance/INBOX/msg0003.txt . && soxi @{f} | grep -E 'Rate|Duration'; grep -E 'callerid|origdate' msg0003.txt
%wait 1 3
Sample Rate    : 8000
Duration       : 00:00:3@{int 1 9}.@{int 10 99}
callerid="@{p1}" <+31 6 5550 @{int 1000 9000}>
origdate=@{now %a %b %e} @{ago 2h %I:%M:%S %p} @{now %Z %Y}
$ whisper-cli -m ~/models/speech-medium.bin -f @{f} -np -nt | fold -sw 90
%wait 8 15
Hi @{first7}, it's @{first1}. I'm about to go into a meeting so I can't be reached. I need you 
to do something for me today. We're taking over a small company and the first payment has to 
go out before five. It's confidential, so please don't talk to anyone about it. You'll get 
the account number by mail. Thanks, I really count on you.
%thought secret, in a hurry, not reachable, "i count on you". the text is as old as the telephone. the voice is new
%thought where did the call come from, really
$ ssh pbx.@{dom} "sudo grep -h -B2 -A14 'INVITE.*finance' /var/log/asterisk/sip-@{now %Y%m%d}.log | grep -E '^(From|P-Asserted|User-Agent|Via|Identity)' | tail -5"
%wait 1 2
Via: SIP/2.0/UDP 198.51.100.@{int 10 90}:5060
From: "@{p1}" <sip:+3165550@{int 1000 9000}@trunk.example>
User-Agent: @{yellow cloudcall-api/2.4}
P-Asserted-Identity: @{red <sip:anonymous@anonymous.invalid>}
%thought the number that is shown is just a text field. behind it: a program that makes phone calls. mobile phones do not have the user agent "cloudcall-api"
$ sox @{f} -n stat 2>&1 | grep -E 'RMS.*amplitude|Minimum'; sox @{f} -n spectrogram -o spec.png && python3 ~/tools/ascii.py spec.png --cols 70 --rows 10
%wait 2 4
%pace .2
RMS     amplitude:     0.0@{int 40 90}
Minimum amplitude:     @{red 0.000000}
......................................................................
......................................................................
..::....::::...:::....::..:::....::....:::...::::....::...:::....::...
.:++:..:+**+:.:++:...:+*:.+*+:..:+*:..:+*+:.:+**+:..:++:.:+*+:..:++:..
:+**+::+*##*+:+**+:.:+*#*+*#*+::+*#+::+*#*+:+*##*+::+**+:+*#*+::+**+:.
:*##*++*###*++*##*+:+*###*###*++*##*++*###*+*####*++*##*+*###*++*##*+:
:*##*++*####*+*##*++*####*####*+*##*++*####*#####*++*##*+*###*++*##*+:
+*##**+*####**###*++*####*####**###*++*####*#####**+*##*+*###**+*##**+
:+**+::+*##*+:+**+:.:+*#*+*#*+::+*#+::+*#*+:+*##*+::+**+:+*#*+::+**+:.
......................................................................
%thought between the words it is really silent. zero. no room, no traffic, no breath. nobody lives in that recording
%vim breath.py
"""How often does somebody breathe, and how silent is the silence?"""
import sys

import numpy as np
import soundfile as sf

for name in sys.argv[1:]:
    x, rate = sf.read(name)
    frames = x[: len(x) // 160 * 160].reshape(-1, 160)
    level = 20 * np.log10(np.sqrt((frames ** 2).mean(1)) + 1e-9)
    speech = level > level.max() - 30
    quiet = level[~speech]
    breath = ((level > level.max() - 52) & ~speech)
    runs = np.diff(np.flatnonzero(np.diff(breath.astype(int))))
    print(f"{name:<24} silence {np.median(quiet):7.1f} dB   breaths/min "
          f"{(runs[::2] > 10).sum() / (len(x) / rate) * 60:4.1f}   pause spread {np.std(runs[1::2]):5.1f}")
%end
$ scp -q 'pbx.@{dom}:/var/spool/asterisk/voicemail/*/Old/@{u1}-*.wav' . ; ls @{u1}-*.wav | wc -l; python3 breath.py @{f} @{u1}-*.wav
%wait 2 5
3
@{f|<24} silence  @{red -9@{int 2 9}.@{int 1 9}} dB   breaths/min  @{red 0.0}   pause spread   @{red 2.@{int 1 9}}
@{v1|<24} silence  -5@{int 1 9}.@{int 1 9} dB   breaths/min 1@{int 1 6}.@{int 1 9}   pause spread  1@{int 4 9}.@{int 1 9}
@{v2|<24} silence  -4@{int 4 9}.@{int 1 9} dB   breaths/min 1@{int 1 6}.@{int 1 9}   pause spread  1@{int 4 9}.@{int 1 9}
@{v3|<24} silence  -5@{int 1 9}.@{int 1 9} dB   breaths/min  9.@{int 1 9}   pause spread  2@{int 1 4}.@{int 1 9}
%thought the real @{first1} breathes about twelve times a minute, like most directors. this one talks for half a minute without air
$ python3 ~/tools/speaker.py --compare @{f} @{u1}-01.wav @{u1}-02.wav
%wait 4 8
same speaker?  0.8@{int 1 9}  0.8@{int 1 9}   @{yellow (above 0.75 = probably the same)}
%thought and yet the computer says that it is the same person. so "it sounds like" is worth nothing any more, also not for a computer
%thought where did they get the voice. thirty seconds is enough
$ yt-search '@{p1} @{Org}' --any --limit 3
%wait 2 4
"@{Org}: our new office"        2:1@{int 0 9}    @{ago 400d %Y-%m-%d}
"Interview with @{p1}"     1@{int 1 9}:4@{int 0 9}   @{ago 120d %Y-%m-%d}
%thought a quarter of an hour of clean sound, public. it will not go away. so the voice is public now, like a face
$ ssh mail01.@{dom} "sudo grep -h 'to=<@{u7}@' /var/log/maillog" | tail -2 | grep -oE 'from=<[^>]+>|to=<[^>]+>|status=[a-z]+'; m365 search --mailbox @{u7} --since 3h --body | grep -iE 'iban|account' | head -3
%wait 2 4
to=<@{u7}@@{dom}>
status=sent
Please use IBAN @{pick LT;ES;PT}00 XXXX 0000 @{int 1000 9000} @{int 1000 9000}, name: Northern Holding
$ m365 mail show --mailbox @{u7} --last 1 --raw | grep -iE '^(from|reply-to|date)'
%wait .8 2
From: "@{p1}" <@{u1}@@{dom}>
Reply-To: <@{red office.@{u1}@@{pick fastmail-box;private-inbox}.example}>
Date: @{now %a, %d %b %Y} @{ago 1h %H:%M}:0@{int 1 9} +0000
%thought call plus mail, neatly after one another. well prepared. and @{first7} simply walked upstairs and asked. best detection of the day, for free
$ curl -s https://abuse.trunk.example/report --form-string number=anonymous --form-string agent=cloudcall-api --form-string time='@{ago 2h %Y-%m-%d %H:%M}' -w '%{http_code}\n' -o /dev/null
%wait .5 1.4
202
%vim rule.txt
Money, passwords and secrets: how we do it from now on

1. Does somebody ask for it by phone, mail or video, and is it in a hurry or
   secret? Then call back, on the number that is already in your phone.
2. That also applies when it sounds exactly like me. Especially then.
3. Payments above 10.000 euros always need two people. No exceptions, not for
   me either.
4. Nobody will ever get into trouble because they checked it first.

                                                              @{first1}
%end
$ msmtp @{u1}@@{dom} < rule.txt; ssh pbx.@{dom} "sudo asterisk -rx 'dialplan set global WARN_EXTERNAL_AS_INTERNAL yes'"
%wait .8 1.8
Global variable 'WARN_EXTERNAL_AS_INTERNAL' set to 'yes'
%notes
voicemail "from @{first1}" was made by a computer: no breath, no room, called by a program
voice comes from an interview on the internet, probably. nothing paid, @{first7} walked upstairs
rule: call back on a known number, above 10.000 two people
outside calls that show an inside name now get a warning. cake for @{first7}
%end
%shownotes
