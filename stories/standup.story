%title The meeting without end
%about a video meeting that is still going on, and who is in it
%group funny
%let days = int 9 23
%let b1 = @{first3}'s notetaker
%let b2 = @{first9}'s notetaker
%let b3 = @{first2}'s AI assistant
%let b4 = @{first4} (phone)
%log video server is slow. one meeting has been running for @{days} days
$ ssh meet01.@{dom} 'meetctl list --sort duration | head -4'
%wait .6 1.5
ROOM                     PEOPLE   DURATION
quick-sync-5-min         @{red 7}        @{red @{days}d 04h 12m}
sales-weekly             0        -
test-please-ignore       1        0d 02h 40m
%thought "quick sync, 5 min". @{days} days. seven people. do they still have food
$ ssh meet01.@{dom} 'meetctl show quick-sync-5-min'
%wait .6 1.4
@{p4|<23}  camera off   mic off   "@{yellow connecting...}"
@{b4|<23}  camera off   mic on    hold music
@{p6|<23}  camera on    mic off   talking
@{p8|<23}  camera on    mic off   @{yellow has not blinked in 6 days}
@{b1|<23}  bot          -         writing
@{b2|<23}  bot          -         writing
@{b3|<23}  bot          -         nodding
%thought no blinking in six days. is that a photo
$ ssh meet01.@{dom} 'meetctl snapshot quick-sync-5-min --person @{u8} --compare 6d'
%wait 1 3
images are @{red identical} (also the bird behind the window)
%thought a cardboard photo in front of the camera. since six days. respect
$ ssh meet01.@{dom} 'meetctl transcript quick-sync-5-min --first 8'
%wait .8 1.8
%pace 1.1
@{cyan @{first6}}: Can everybody see my screen?
@{cyan @{first4}}: We can see your screen.
@{cyan @{first9}}: You are on mute.
@{cyan @{first6}}: (on mute)
@{cyan @{first4}}: You are still on mute.
@{cyan @{first8}}: I have a hard stop in five minutes.
@{cyan @{first3}}: Let's take this offline.
@{cyan @{first6}}: (on mute)
%thought still on mute after @{days} days. what is @{first6} telling us all this time
$ ssh meet01.@{dom} 'meetctl transcript quick-sync-5-min --last 9'
%wait .8 1.8
%pace 1.1
@{mag @{first3}'s notetaker}: Thank you. Shall I summarise the summary?
@{mag @{first9}'s notetaker}: Yes please. I will then summarise yours.
@{mag @{first2}'s AI assistant}: Great point.
@{mag @{first3}'s notetaker}: Action item: make a list of action items.
@{mag @{first9}'s notetaker}: Who takes that one?
@{mag @{first2}'s AI assistant}: Great question.
@{mag @{first3}'s notetaker}: Let us plan a meeting about it.
@{mag @{first9}'s notetaker}: We are in a meeting.
@{mag @{first2}'s AI assistant}: Great point.
%thought the people have left. it is only bots now. and they are more polite than we ever were
$ ssh meet01.@{dom} 'ls -lh /srv/meet/notes/quick-sync-5-min/ | awk "{print \$5, \$9}"; meetctl actions quick-sync-5-min | wc -l'
%wait .6 1.4
@{red @{int 14 60}G} summary-of-summary-final-v@{int 900 4000}.docx
@{int 2 9}.1M presentation.pdf
@{red @{int 9000 30000}}
$ ssh meet01.@{dom} 'meetctl actions quick-sync-5-min --status done'
%wait .8 1.8
%pace .8
#4      buy a whiteboard                       @{green done}
#812    write to supplier about whiteboard     @{green done}
#2204   merge sales and marketing              @{red done}
#2205   split sales and marketing              @{red done}
#7001   rename the company to "Synergy"        @{red waiting for the notary}
%thought they have DONE things. the bots have been running the company. since when are sales and marketing one department
$ mysql finance -Ne "select month(paid), round(sum(profit)) from results where paid > now() - interval 60 day group by 1"
%wait .5 1.3
@{ago 30d %m}	@{int 41000 60000}
@{now %m}	@{green @{int 90000 140000}}
%thought and the profit has doubled. i am going to pretend that i did not see this
%thought but the name. stop that one
$ ssh meet01.@{dom} 'meetctl actions quick-sync-5-min cancel 7001 --reason "please no"'
%wait .6 1.4
#7001: cancelled. @{mag @{first2}'s AI assistant}: Great point.
$ ssh meet01.@{dom} 'meetctl end quick-sync-5-min'
%wait .8 1.8
@{red error:} "@{first3}'s notetaker" has one last question
$ ssh meet01.@{dom} 'meetctl transcript quick-sync-5-min --last 1'
%wait .6 1.2
@{mag @{first3}'s notetaker}: Before we go, does anybody have anything for the any-other-business round?
%thought no. NO. there is one way to end a meeting. everybody knows it
$ ssh meet01.@{dom} 'meetctl chat quick-sync-5-min "Somebody else has booked this room."'
%wait 3 5
%pace 1.2
@{first9}'s notetaker left
@{first3}'s notetaker left
@{first2}'s AI assistant left "great meeting"
@{p4} left
%rep 1 1 @{yellow @{p6} is still on mute, and still talking}
%think 20 35
$ ssh meet01.@{dom} 'meetctl unmute quick-sync-5-min --person @{u6}; sleep 5; meetctl transcript quick-sync-5-min --last 1'
%wait 6 8
@{cyan @{first6}}: ...so that is why the backup has not worked since @{ago 30d %B}. Any questions?
%thought WHAT
%vim /srv/meet.conf
[rooms]
max_duration = 45m
; more bots than people: nobody is meeting, end it
end_when = bots > people
; a photo is not a person
require = blinking
; after 10 seconds of talking on mute, tell them. and tell everybody
mute_warning = loud
%end
$ scp -q /srv/meet.conf meet01.@{dom}:/etc/meet.conf && ssh meet01.@{dom} 'sudo systemctl restart meet; uptime | grep -o "load.*"'
%wait 2 4
load average: 0.@{int 10 40}, 8.@{int 10 90}, 14.@{int 10 90}
$ ssh backup.@{dom} 'restic snapshots --latest 1 | tail -3 | head -1; sudo systemctl start backup && systemctl is-active backup'
%wait 9 16
@{hex 8}  @{ago 31d %Y-%m-%d} 02:00:11  @{red 31 days ago}
active
%notes
meeting of 5 minutes ended after @{days} days. only bots left, they had merged two departments and it works
@{first8} has been a cardboard photo since six days. do not wake
@{first6} tried to tell us for @{days} days that the backup is broken. on mute. backup runs again
new rule: more bots than people = end of meeting
%end
%shownotes
