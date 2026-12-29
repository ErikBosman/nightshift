%title Insider trading
%about the best trader of the company lives in a bowl
%group funny
%let g = @{pick Bubbles;Gordon;Finley}
%let win = int 61 74
%let acc = trader-07
%log account @{acc} makes more profit than all others together. compliance wants to know how
$ psql -h db01.@{dom} trading -c "select account, trades, win_pct, profit from month order by profit desc limit 4"
%wait .8 2
  account  | trades | win_pct |  profit
-----------+--------+---------+----------
 @{red @{acc}} |   @{int 800 990} |      @{win} |  @{int 41000 88000}
 trader-02 |   @{int 100 300} |      49 |    @{int 1000 2900}
 trader-05 |   @{int 100 300} |      47 |   -@{int 1000 2900}
 algo-main |  @{int 9000 9900} |      50 |     -@{int 100 900}
(4 rows)
%thought @{win} percent right. nobody has @{win} percent right. except people who know something
$ psql -h db01.@{dom} trading -Atc "select extract(hour from t), count(*) from orders where account='@{acc}' group by 1 order by 1" | awk -F'|' '{printf "%02d %s\n", $1, substr("########################################", 1, $2/4)}' | sed -n '1~4p'
%wait .8 2
%pace .3
00 @{int 1 9}###########
04 ##########
08 ###########
12 @{yellow ##}
16 ###########
20 ############
%thought day and night. never sleeps. only quiet around twelve. a bot? with a lunch break?
$ grep -h '@{acc}' ~/inventory/*.csv
%wait .2 .5
@{acc},reception floor 0,webcam + small pc,"@{first9}: experiment, do not touch"
$ ssh reception-pc.@{dom}
%wait .6 1.4
%prompt pi@reception:~ $
$ ls; crontab -l | tail -1
fish.py  fish.log  feed.sh  README
@reboot python3 fish.py >> fish.log 2>&1
%thought fish.py
$ cat fish.py
%wait .2 .5
"""Left half of the bowl = buy. Right half = sell. That is all."""
import time

from broker import order
from camera import find_orange_blob

while True:
    x = find_orange_blob()
    if x is None:
        print("behind the castle, no trade")
    elif x < .4:
        print("BUY ", order("buy"))
    elif x > .6:
        print("SELL", order("sell"))
    else:
        print("thinking")
    time.sleep(60)
%thought it is the fish. our best trader is a goldfish
$ tail -6 fish.log; cat README
%wait .3 .8
%pace .8
BUY  filled @{int 100 180}.@{int 10 99}
thinking
thinking
behind the castle, no trade
SELL filled @{int 181 199}.@{int 10 99}
thinking
Meet @{g}. No diploma. Memory of three seconds, so never regrets a decision.
%thought no regret and no news. that is what they teach in all those expensive books
%thought still. @{win} percent. that is not luck any more after nine hundred trades
$ python3 -c "
%+ from math import comb
%+ n, k = 900, 9 * @{win}
%+ print('chance that this is luck: 1 in', round(1 / (sum(comb(n, i) for i in range(k, n + 1)) / 2**n)))"
%wait .3 .8
chance that this is luck: 1 in @{red @{int 100000000 900000000}}
%thought so the fish KNOWS something. who does the fish talk to
$ python3 -c "
%+ import collections, camera
%+ print(collections.Counter(camera.who_was_there(since='30d')).most_common(4))"
%wait 3 6
[('@{first9}', @{int 200 400}), ('@{first1}', @{red @{int 90 190}}), ('cleaner', @{int 40 60}), ('@{pick Bobby;Biscuit;Rex;Noodle} (dog)', @{int 20 39})]
%thought the director stands at the bowl more than a hundred times a month
$ python3 -c "import camera; camera.transcribe('@{first1}', last=3)"
%wait 4 8
%pace 1.4
"...so if the merger goes through, @{g}, we have to buy before thursday..."
"...do not tell anyone, but the numbers are terrible..."
"...you are the only one who really listens..."
%thought and the fish listens. swims to the left at good news, to the right at bad news. this is insider trading. by a fish
$ grep -c 'BUY' <(ssh reception-pc.@{dom} "grep -A30 '$(date -d thursday +%F)' fish.log"); whois regulator.example | grep -i fish
%wait 1 3
@{int 20 30}
%% no match for "fish"
%thought the law says nothing about fish. i checked
%vim fish.patch
--- a/fish.py
+++ b/fish.py
@@ -9,2 +9,5 @@
 while True:
+    if camera.who_is_there() == "@{first1}":
+        print("inside information, no trade")
+        time.sleep(3600)
+        continue
     x = find_orange_blob()
%end
$ patch -s fish.py < fish.patch && sudo systemctl restart fish 2>/dev/null || (pkill -f fish.py; nohup python3 fish.py >> fish.log 2>&1 &)
$ sleep 60; tail -2 fish.log
%wait 61 63
restarted
@{yellow looking at the camera}
%thought there is no print for that in the program
$ grep -n 'looking' fish.py
%thought nothing. there is no such line
$ exit
%prompt
%wait .3 .8
Connection to reception-pc.@{dom} closed.
%vim to-compliance.txt
Subject: @{acc}

The account belongs to an employee at the reception. Has been with us for
two years, does not have a contract and lives in the building.

There was access to inside information, because the director uses this
employee as a therapist. That is solved now: no trades for an hour after
every talk.

Advice: no measures. A fine makes no sense, there are no pockets.
%end
$ msmtp compliance@@{dom} < to-compliance.txt; psql -h db01.@{dom} trading -Atc "select sum(profit) from month where account='@{acc}'"
%wait .8 2
@{int 41000 88000}
$ psql -h db01.@{dom} trading -c "insert into expenses (what, amount, approved_by) values ('bigger bowl, second castle', 340, '@{me}')"
%wait .5 1.2
INSERT 0 1
%notes
best trader = @{g}, goldfish, reception. memory of three seconds, @{win} percent right
the director tells it everything. no trades for an hour after a visit from now on
bigger bowl ordered, paid from its own profit
it looked at me. through the camera. the program can not log that
%end
%shownotes
