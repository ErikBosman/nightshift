%title Stuck since February
%about a colleague who has been in vim for months and does not dare to ask
%group funny
%let days = int 190 420
%let pid = int 2000 9000
%log strange: a process of @{days} days old on @{server}
$ ssh @{server} "ps -eo pid,user,etime,tty,args --sort=-etime | grep -vE 'root|systemd' | head -3"
%wait .6 1.4
    PID USER         ELAPSED TT       COMMAND
   @{pid} @{u7}   @{red @{days}-04:12:51} pts/0    @{red vim todo.txt}
   @{int 5000 9999} postgres  12-03:41:10 ?        postgres: checkpointer
%thought a todo list that has been open for @{days} days. well. mine too, but not in vim
$ ssh -t @{server} 'sudo -i'
%secret [sudo] password for @{me}:
%wait .6 1.4
%prompt [root@@{server} ~]#
$ ls -la --time-style=+'%F %H:%M' /home/@{u7}/.todo.txt.sw* | awk '{print $5, $6, $7, $8}'
@{int 400000 900000} @{now %Y-%m-%d %H:%M} /home/@{u7}/.todo.txt.swp
%thought changed just now. half a megabyte. @{first7} is still in there. alive
$ strings /home/@{u7}/.todo.txt.swp | grep -v '^[~ ]*$' | head -30
%wait .3 .8
%pace .7
buy milk
call dentist
exit
quit
bye
^C
^C^C^C
stop
:help
how do i get out
q
Q
QQQQQQ
please
exit()
sudo exit
logout
:wq   (somebody on the internet said this, it is just text)
Esc :wq
Alt F4
i unplugged the monitor
that did not help
%thought oh no. in insert mode. all this time in insert mode
$ strings /home/@{u7}/.todo.txt.swp | grep -v '^[~ ]*$' | sed -n '31,60p'
%wait .3 .8
%pace .9
day 9. i now use this window for everything
day 14. told @{first3} that i "work in the terminal a lot". was impressed
day 30. wrote the monthly report in here. printed it with a photo of the screen
day 51. promoted, because of my "discipline"
day 88. bought a second laptop so that this one can stay open
day 120. i am teaching the vim course on friday. help
day 121. the course went well. nobody asked how to leave
day 122. nobody left
day @{calc days - 1}. it is quite nice in here really
%thought the course. i was there! i ended that one by closing my laptop
$ ps -eo user,etime,args | grep '[v]im' | awk '{print $1, $2}' | sort -t- -k1 | head -9
%wait .3 .8
@{u7} @{days}-04:13:02
@{u3} @{calc days - 121}-02:40:11
@{u4} @{calc days - 121}-02:40:09
@{u8} @{calc days - 121}-02:39:58
@{u9} @{calc days - 121}-02:39:57
@{u2} @{calc days - 121}-02:38:40
%thought the complete course is still in there
%thought kill is not nice. they would lose everything. is there a way to press Esc for somebody else
$ grep -c . /proc/$(pgrep -u @{u7} vim)/fdinfo/0; tty=$(ps -o tty= -p $(pgrep -u @{u7} vim)); echo /dev/$tty
@{int 3 6}
/dev/pts/0
%vim free.py
"""Press Esc :wq Enter on the terminal of somebody else. Use only for good."""
import fcntl
import sys
import termios
import time

with open(sys.argv[1], "wb", buffering=0) as tty:
    for key in "\x1b:wq\r":
        fcntl.ioctl(tty, termios.TIOCSTI, key.encode())
        time.sleep(.4)          # slowly, so that they can see how it is done
%end
%thought first a warning. after @{days} days the light may be bright
$ write @{u7} <<< 'This is @{me}. Do not be afraid. In ten seconds you will be back in the shell. Take a deep breath.'
$ sleep 10; sysctl -qw dev.tty.legacy_tiocsti=1; python3 free.py /dev/pts/0; sysctl -qw dev.tty.legacy_tiocsti=0
%wait 13 14
$ ps -u @{u7} -o etime,args | tail -1; wc -l /home/@{u7}/todo.txt
%wait .3 .8
      00:03 -bash
@{int 4000 9000} /home/@{u7}/todo.txt
%thought free
%wait 3 5
Message from @{u7}@@{server|.5} on pts/0 at @{now %H:%M} ...
@{mag WHAT IS THIS}
@{mag THERE IS A DOLLAR SIGN}
EOF
$ write @{u7} <<< 'That is the prompt. You can type things here and they happen.'
%wait 6 9
Message from @{u7}@@{server|.5} on pts/0 at @{now %H:%M} ...
@{mag can i go back}
EOF
%thought hm
$ for u in @{u3} @{u4} @{u8} @{u9} @{u2}; do write $u <<< 'Esc, then :q! and Enter. You are not alone.'; done
%wait 4 7
%pace 1.6
@{u4}: terminal is free
@{u8}: terminal is free
@{u2}: terminal is free
Message from @{u3} ... @{mag what is Esc}
Message from @{u9} ... @{mag we have a good thing going here, leave us alone}
%vim /etc/vimrc.local
" for whoever comes after us
set showmode ruler
set statusline=%f\ %m\ %=\ to\ leave:\ Esc\ :q!\ Enter
set laststatus=2
" after an hour without saving: a kind word
autocmd CursorHoldI * echo "Are you all right? Esc :q! Enter"
%end
$ exit
%prompt
%wait .1 .3
logout
Connection to @{server} closed.
%notes
@{first7} freed from vim after @{days} days. doing well, a bit pale
the five from the vim course: three free, one is looking for Esc, one wants to stay
way out is now at the bottom of the screen
next course: nano
%end
%shownotes
