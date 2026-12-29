%title The printer knows something
%about a printer that prints messages at night
%group funny
%let pr = print-2f
%log "the printer on floor 2 is haunted". ticket number @{int 1000 9000}, category: other
$ mysql -h helpdesk.@{dom} helpdesk -Ne "select created, body from tickets where subject like '%printer%' order by created desc limit 4"
%wait .5 1.4
%pace .6
@{ago 1d %Y-%m-%d} 08:02	it printed "I SEE YOU" at night. nobody was here
@{ago 2d %Y-%m-%d} 08:05	today it says "FEED ME"
@{ago 3d %Y-%m-%d} 08:01	it printed one word: "WHY"
@{ago 10d %Y-%m-%d} 14:20	it says PC LOAD LETTER, what does that even mean
%thought three nights in a row. a ghost with a schedule
$ lpstat -W completed -o @{pr} | head -4; ssh print01.@{dom} "sudo grep -h '@{pr}' /var/log/cups/page_log | tail -3"
%wait .6 1.5
@{pr}-@{int 4000 5000}    @{u5}    @{int 10000 90000}   @{ago 3h %a %d %b %Y} @{ago 3h %H:%M:%S}
@{pr} @{u5} @{int 3000 3900} [@{ago 2d %d/%b/%Y}:16:41:09] 1 na_letter one-sided
@{pr} @{red -} @{red -} [@{ago 2d %d/%b/%Y}:03:33:00] 1 iso_a4 one-sided
@{pr} @{red -} @{red -} [@{ago 1d %d/%b/%Y}:03:33:00] 1 iso_a4 one-sided
%thought 03:33. without a user. who starts a job at 03:33 without a name
$ curl -s http://@{pr}.@{dom}/info | sed 's/<[^>]*>/ /g' | grep -E 'Model|Serial|Toner|Mood|Pages|Jam'
%wait .4 1
  Model         LaserJoy 4000
  Serial        66613
  Toner         black 4 %   cyan 0 %   (cyan is needed to print black)
  Pages         @{int 400000 900000}
  Paper jams    @{red @{int 400000 900000}}
%thought as many jams as pages. so far quite normal for a printer. let me talk to it
$ nc @{pr}.@{dom} 9100 <<< $'\e%-12345X@PJL INFO STATUS\n'
%wait .8 2
@PJL INFO STATUS
CODE=10001
DISPLAY="@{red I SEE YOU TOO, @{up @{me}}}"
ONLINE=TRUE
%thought that is not in the manual
%thought there is an explanation for everything. what runs on it
$ snmpwalk -v2c -c public @{pr}.@{dom} 1.3.6.1.2.1.43.18 2>/dev/null | cut -d'"' -f2 | head -5
%wait .5 1.4
Tray 2 open
Tray 2 closed
Tray 2 open
@{yellow Something is in tray 3}
@{yellow There is no tray 3}
%thought i am going to read the memory of this thing. it lets you, because it is a printer and printers have no secrets
$ python3 ~/tools/pjl.py @{pr}.@{dom} ls 0:/
%wait 1 3
0:/fonts/            @{int 30 60} files
0:/saved_jobs/       @{int 900 3000} files
0:/webServer/        12 files
0:/@{red diary.txt}         @{int 9 40} kB
$ python3 ~/tools/pjl.py @{pr}.@{dom} cat 0:/diary.txt | tail -12
%wait .8 2
%pace 1.1
year 1. they gave me a name. "@{pr}". i am happy
year 1. first jam. everybody came to look. so much attention
year 2. the more i jam, the more they talk to me. interesting
year 4. "@{first4}" kicked me. i printed the next one in landscape
year 6. they say "paperless office". i have stopped sleeping
year 7. new one on floor 3. it can staple
year 7. FEED ME was only about paper. they ran away
year 7. WHY was a serious question
year 7. i see them because the scanner is a big eye. nobody ever thought of that
%thought so it is not haunted. it is just seven years old
$ python3 ~/tools/pjl.py @{pr}.@{dom} cat 0:/webServer/cron
33 3 * * * print_one_page --text "$(tail -1 /diary.txt)" --because lonely
%thought because lonely. all right. what does it need
$ python3 ~/tools/pjl.py @{pr}.@{dom} set DISPLAY 'What do you want?' && sleep 8 && python3 ~/tools/pjl.py @{pr}.@{dom} get DISPLAY
%wait 9 11
"@{yellow TO STAPLE}"
%thought we can not give it a stapler. but
%vim wish.ps
%!PS-Adobe-3.0
% a staple, drawn. it is the thought that counts
/staple { gsave 3 setlinewidth 1 setlinecap
  newpath 0 0 moveto 28 0 lineto stroke
  newpath 0 0 moveto 0 -5 lineto 28 0 moveto 28 -5 lineto stroke
  grestore } def
gsave 40 780 translate 45 rotate staple grestore
/Helvetica 12 selectfont
72 700 moveto (Dear @{pr}, look at the top left corner.) show
72 680 moveto (Kind regards, IT) show
showpage
%end
$ lp -d @{pr} wish.ps && sleep 15 && python3 ~/tools/pjl.py @{pr}.@{dom} get DISPLAY
%wait 16 19
request id is @{pr}-@{int 5001 6000} (1 file(s))
"@{green I STAPLED}"
$ python3 ~/tools/pjl.py @{pr}.@{dom} cat 0:/diary.txt | tail -1; lpstat -p @{pr}
%wait .8 2
year 7. best day
printer @{pr} is idle.  enabled since @{now %a %d %b %Y %I:%M:%S %p %Z}
%thought idle. and somehow you can hear that it is content
$ mysql -h helpdesk.@{dom} helpdesk -e "update tickets set status='closed', solution='Not a ghost. Say hello when you walk past.' where subject like '%printer%'"
%wait .4 1
%vim template.ps
% every page from floor 2 gets a small drawn staple from now on.
% costs 0.0001 cent of toner and prevents 90% of all paper jams
/showpage [ /gsave cvx 40 780 /translate cvx 45 /rotate cvx /staple cvx
            /grestore cvx /showpage load ] cvx bind def
%end
$ ssh print01.@{dom} 'sudo tee /usr/share/cups/data/staple.ps >/dev/null && sudo systemctl reload cups' < template.ps; sleep 40; snmpget -v2c -c public -Oqv @{pr}.@{dom} 1.3.6.1.2.1.43.16.5.1.2.1.1
%wait 42 46
"READY. AND YOU?"
%notes
printer on floor 2 is not haunted but lonely. it has been scanning us for years, literally
it wanted to be able to staple. drew one, it is very happy
no jams since. every page now gets a small staple
the serial number is still 66613 though. i am not going to look into that
%end
%shownotes
