%title Forty thousand mails
%about two automatic replies that found each other
%group systems
%let n = int 38000 61000
%let ext = support@@{pick office-supplies;parcel-service;travel-desk}.example
%log mail is an hour late. queue on mail01 has @{n} messages
$ ssh mail01.@{dom}
%wait .6 1.4
Last login: @{ago 3d %a %b %e %H:%M:%S %Y} from @{vpnip}
%prompt [root@mail01 ~]#
$ mailq | tail -1; qshape -s active | head -5
%wait 2 5
-- @{calc n * 9} Kbytes in @{red @{n}} Requests.
                             T     5    10    20    40    80   160   320
                     TOTAL @{n} @{int 9000 12000} @{int 6000 8900} @{int 6000 8900} @{int 5000 5900} @{int 3000 4900} @{int 1000 2900}  @{int 100 900}
     @{red helpdesk@@{dom|.9}} @{calc n - 214} @{int 9000 12000} @{int 6000 8900} @{int 6000 8900} @{int 5000 5900} @{int 3000 4900} @{int 1000 2900}  @{int 100 900}
%thought everything from one sender: our own helpdesk. to whom
$ postqueue -j | jq -r 'select(.sender|test("helpdesk")) | .recipients[0].address' | sort | uniq -c | sort -rn | head -3
%wait 3 7
  @{calc n - 220} @{red @{ext}}
      4 @{u4}@@{dom}
      2 @{u9}@@{dom}
$ postcat -qbh $(postqueue -j | jq -r 'select(.recipients[0].address=="@{ext}") | .queue_id' | tail -1) | grep -vE '^(Received|X-|DKIM|ARC)' | head -16
%wait 2 5
From: Helpdesk <helpdesk@@{dom}>
To: @{ext}
Subject: @{yellow Re: AW: Re: AW: Re: AW: Re: AW: Re: Your question} [#@{int 100000 900000}]

Dear customer,

Thank you for your message. We have created ticket #@{int 100000 900000}.
We will answer within two working days.

> Dear customer,
> Thank you for your message. We have created a ticket for you.
> We will answer within two working days.
>> Dear customer,
>> Thank you for your message. We have created ticket
%thought our robot thanks their robot, their robot thanks our robot. very polite, since hours
$ grep -h '@{ext}' /var/log/maillog | awk '{print $3}' | cut -c1-5 | sort | uniq -c | awk '{print $2, $1}' | awk 'NR%8==1' | head -8
%wait 2 4
@{ago 6h %H}:12 1
@{ago 6h %H}:20 2
@{ago 5h %H}:28 9
@{ago 4h %H}:36 31
@{ago 3h %H}:44 88
@{ago 2h %H}:52 160
@{ago 1h %H}:00 @{int 210 290}
@{ago 0h %H}:08 @{int 300 390}
%thought and it grows, because every reply makes a new ticket and a new ticket has two people in copy. who started it
$ grep -h '@{ext}' /var/log/maillog | head -2 | cut -c1-150
%wait .4 1
@{ago 6h %b %e %H:%M}:02 mail01 postfix/qmgr[@{int 1000 9000}]: @{HEX 10}: from=<@{ext}>, size=@{int 2000 9000}, nrcpt=1 (queue active)
@{ago 6h %b %e %H:%M}:04 mail01 postfix/smtp[@{int 1000 9000}]: @{HEX 10}: to=<@{ext}>, relay=mx.@{pick a;b}.example, status=sent
%thought first stop the bleeding: our side goes quiet
$ echo '@{ext} DISCARD loop, @{me} @{now %H:%M}' >> /etc/postfix/recipients && postmap /etc/postfix/recipients && postconf smtpd_recipient_restrictions | cut -c1-100
%wait .4 1
smtpd_recipient_restrictions = check_recipient_access hash:/etc/postfix/recipients, reject_unauth_destin
$ postqueue -j | jq -r 'select(.sender=="helpdesk@@{dom}" and .recipients[0].address=="@{ext}") | .queue_id' > ids; wc -l < ids; postsuper -d - < ids 2>&1 | tail -1
%wait 14 26
@{calc n - 220}
postsuper: Deleted: @{calc n - 220} messages
%thought selected by sender AND receiver. "delete ALL" is quicker to type, but there are two hundred real mails in between
$ postqueue -f; sleep 40; mailq | tail -1
%wait 42 46
-- @{int 20 90} Kbytes in @{int 2 9} Requests.
%thought the real mail is out. now the ticket system
$ ssh helpdesk.@{dom} "psql -d tickets -Atc \"select count(*), min(created)::time(0), max(created)::time(0) from tickets where email='@{ext}' and created>current_date-1\""
%wait 1 3
@{red @{int 18000 29000}}|@{ago 6h %H:%M:%S}|@{now %H:%M:%S}
$ ssh helpdesk.@{dom} 'grep -n -A14 "def autoreply" /srv/tickets/mail.py'
%wait .7 1.5
44:def autoreply(msg, ticket):
45-    send(to=msg["From"], subject=f"Re: {msg['Subject']} [#{ticket.id}]",
46-         body=render("thanks.txt", ticket=ticket))
%thought it answers everything. also newsletters, bounces and other robots. there is a rule for this since 2004, rfc 3834
%vim autoreply.patch
--- a/mail.py
+++ b/mail.py
@@ -41,6 +41,26 @@
+def is_robot(msg):
+    """RFC 3834: never answer something that a machine sent."""
+    return (msg.get("Auto-Submitted", "no").lower() != "no"
+            or msg.get("Precedence", "").lower() in ("bulk", "list", "junk")
+            or "List-Id" in msg
+            or msg.get("X-Auto-Response-Suppress")
+            or msg.get("Return-Path", "") == "<>")
+
+
 def autoreply(msg, ticket):
-    send(to=msg["From"], subject=f"Re: {msg['Subject']} [#{ticket.id}]",
-         body=render("thanks.txt", ticket=ticket))
+    if is_robot(msg):
+        return
+    sender = parseaddr(msg["From"])[1]
+    if Reply.count(sender, hours=24) >= 3:      # some robots do not say that they are one
+        log.warning("no more thanks for %s today", sender)
+        return
+    send(to=sender, subject=f"Re: {msg['Subject']} [#{ticket.id}]",
+         body=render("thanks.txt", ticket=ticket),
+         headers={"Auto-Submitted": "auto-replied", "X-Auto-Response-Suppress": "All"})
%end
$ scp autoreply.patch helpdesk.@{dom}: && ssh helpdesk.@{dom} 'cd /srv/tickets && sudo patch -sp1 < ~/autoreply.patch && sudo -u tickets python3 -m pytest -q tests/test_mail.py | tail -1 && sudo systemctl restart tickets'
%wait 9 16
autoreply.patch                               100% 1@{int 100 300}     1.@{int 1 9}MB/s   00:00
@{green @{int 14 30} passed} in 2.@{int 10 99}s
$ ssh helpdesk.@{dom} "psql -d tickets -c \"delete from tickets where email='@{ext}' and created>current_date-1 and subject ~ '^(Re: |AW: ){2,}'\""
%wait 3 7
DELETE @{int 17900 28900}
%thought is there a real question under it? the very first one
$ ssh helpdesk.@{dom} "psql -d tickets -Atc \"select subject, left(body,140) from tickets where email='@{ext}' order by created limit 1\""
%wait .8 1.8
Your question|Hello, we can not find the invoice of @{ago 40d %B}. Could you send it again? Thank you! Kind regards, @{pick Sam;Kim;Robin}
%thought twenty thousand times thank you, and nobody sent the invoice
$ ssh helpdesk.@{dom} "ticketctl assign --email '@{ext}' --to @{u9} --priority high --note 'please just send the invoice'"
%wait .8 1.8
ticket #@{int 100000 900000} assigned to @{u9}
$ sed -i '/@{ext}/d' /etc/postfix/recipients && postmap /etc/postfix/recipients && postconf -e 'smtpd_client_message_rate_limit=200' && systemctl reload postfix && exit
%prompt
%wait 1 2
logout
Connection to mail01.@{dom} closed.
%notes
our autoreply and the one of @{ext} thanked each other for six hours, @{n} mails in the queue
only those deleted, all real mail went out, at most an hour late
autoreply no longer answers robots, and at most three times a day to one address
the question was: please send the invoice. @{first9} does it tomorrow
%end
%shownotes
