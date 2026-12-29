%title A signal from space
%about a mysterious radio signal, every day around noon
%group funny
%let f = 2.45@{int 1 9}
%let n = int 14 40
%log strange signal on 2.4 GHz. strong, regular, not wifi. @{first3} says it is nothing. @{first3} is wrong
%cd ~/lab/signal
$ mkdir -p lab/signal && cd $_ && hackrf_sweep -f 2400:2500 -w 1000000 -1 -N 40 2>/dev/null | python3 ~/tools/waterfall.py --rows 8
%wait 8 14
%pace .4
2400 .......................................................... 2500
     ..........:::..........::@{red **####**}:::......................
     .......................::@{red *######*}:::......................
     .........................@{red *######**}::......................
     ..........:::..........::@{red **####**}:::......................
     .......................::@{red *######*}:::......................
     ..............................................................
     ..............................................................
%thought there. @{f} GHz. very strong, two minutes long, and then suddenly gone. as if somebody stops talking
$ sqlite3 signal.db "select date(t), time(min(t)), count(*) from bursts group by 1 order by 1 desc limit 5"
%wait .3 .8
@{ago 1d %Y-%m-%d}|12:0@{int 1 5}:11|@{calc n + 2}
@{ago 2d %Y-%m-%d}|12:0@{int 1 5}:40|@{n}
@{ago 3d %Y-%m-%d}|12:0@{int 1 5}:02|@{calc n - 3}
@{ago 4d %Y-%m-%d}|11:5@{int 5 9}:51|@{calc n + 1}
@{ago 5d %Y-%m-%d}|12:0@{int 1 5}:19|@{calc n - 1}
%thought every day around twelve. never before eleven. an intelligence that likes to sleep in
%vim decode.py
"""Is there a message in it? Look at the length of the bursts."""
import sqlite3

rows = sqlite3.connect("signal.db").execute("select round(seconds) from bursts order by t desc limit 24")
lengths = [int(r[0]) for r in rows]
print("lengths:", *lengths)
print("distinct:", sorted(set(lengths)))
print("bits:   ", "".join("1" if n > 100 else "0" for n in lengths))
%end
$ python3 decode.py
%wait .3 .8
lengths: 120 90 120 180 30 120 120 90 60 120 30 30 120 180 120 90 120 120 30 120 240 120 90 120
distinct: [30, 60, 90, 120, 180, 240]
bits:    101100110100111011011101
%thought all lengths are multiples of 30 seconds. that can not be nature! nature does not count in half minutes!
$ python3 -c "print(bytes(int('101100110100111011011101'[i:i+8], 2) for i in range(0, 24, 8)))"; units '30 seconds' 'light years' | head -1
%wait .5 1.2
b'\xb3N\xdd'
	* 9.5@{int 10 90}e-07
%thought N. it says N. and two characters that we do not know on earth
$ python3 ~/tools/prime.py 30 60 90 120 180 240
%wait .4 1
common divisor 30 = 2 x 3 x 5   @{yellow (the first three primes!)}
%thought THE FIRST THREE PRIMES. i am writing a paper. where in the sky does it come from
$ python3 ~/tools/direction.py --antenna yagi --freq @{f} --turn 360
%wait 14 24
%pace 1.6
  0 deg   -71 dBm
 90 deg   -64 dBm
180 deg   -48 dBm   
205 deg   @{red -19 dBm}   <- strongest
elevation: @{red -4 degrees}
%thought minus four degrees. below the horizon. so it comes from... downstairs
%vim draft.md
# Evidence for a non-human intelligence on floor 1

Abstract. We found a repeating signal at @{f} GHz. It counts in units of 30
seconds (2 x 3 x 5) and never works before eleven. The source seems to be
in or below the kitchen. We rule out: wifi, bluetooth, @{first3}.
%end
$ scp -q draft.md @{u3}@files.@{dom}: && write @{u3} <<< 'Read it. Sit down first.'
%wait 6 10
Message from @{u3} on pts/2 at @{now %H:%M} ...
@{mag what time do you have lunch}
EOF
$ write @{u3} <<< 'Around twelve, why?'
%wait 5 8
Message from @{u3} on pts/2 at @{now %H:%M} ...
@{mag and what do you do with your soup}
EOF
%thought i put it in the
%wait 3 5
%thought oh
$ units -t '2.45 GHz' 'GHz' && grep -i 'freq' ~/docs/manuals/kitchen/*.txt
%wait .5 1.3
2.45
~/docs/manuals/kitchen/microwave.txt:  Operating frequency: @{red 2450 MHz}. Timer: steps of @{red 30 seconds}.
%thought the first contact with a higher intelligence, and it says: ping
$ sqlite3 signal.db "select round(seconds), count(*) from bursts group by 1" | sed 's/^30.0|/coffee, second try: /; s/^60.0|/milk: /; s/^90.0|/leftovers: /; s/^120.0|/soup: /; s/^180.0|/lasagna: /; s/^240.0|/lasagna, frozen inside: /'
%wait .3 .8
coffee, second try: @{int 40 90}
milk: @{int 10 30}
leftovers: @{int 100 190}
soup: @{int 200 400}
lasagna: @{int 40 80}
lasagna, frozen inside: @{int 5 9}
%thought i have written down a year of everybody's lunch, with a radio telescope
%thought still. -19 dBm up here is a lot. the door leaks. and the wifi in the kitchen is always bad at twelve
$ wifictl ap ap-1-03 --stats --hour 12 | grep -E 'channel|retries'; wifictl ap ap-1-03 set band 5
%wait .8 1.8
channel 9 (2.452 GHz)   retries @{red @{int 41 70}%}
ap-1-03: 5 GHz only
%thought so i did solve a real problem. by accident, and for the wrong reason. that is called science
$ git init -q . && sed -i 's/^# .*/# On the reheating of soup/' draft.md && git add -A && git commit -qm 'Results' && echo "microwave floor 1: door leaks, please replace" | mail -s 'not aliens' facility@@{dom}
%wait .5 1.2
%think 15 25
$ sqlite3 signal.db "select datetime(max(t)), round(seconds) from bursts"; date
%wait .3 .8
@{now %Y-%m-%d %H:%M}:0@{int 1 9}|@{red 314.0}
@{now %a %b %e %H:%M:%S %Z %Y}
%thought 314 seconds. just now. at this hour. there is nobody in the kitchen. the building is empty
%thought 314 is not a multiple of 30
%notes
signal from space = the microwave on floor 1. new one ordered, wifi there moved to 5 GHz
paper renamed. @{first3} may never mention this again
one burst tonight of 314 seconds. the microwave can not do 314 seconds
i am not going down there
%end
%shownotes
