%title Phishing mail
%about taking a phishing mail apart, from headers to attachment
%group defense
%let n = int 1000 9999
%let t0 = epoch 7h
%let kit = pick docs-share;secure-invoice;mail-verify
%let bad = @{kit}-@{int 10 99}.example
%let bip = ext
%let sha = hex 64
%log phishing report from @{u4}
%cd ~/cases/@{org}/mail
$ cd cases/@{org}/mail && ls -lt | head -4
total 212
-rw-r-----. 1 @{me} @{me}  61204 @{ago 1h %b %e %H:%M} report-@{n}.eml
-rw-r-----. 1 @{me} @{me}  18833 @{ago 2d %b %e %H:%M} report-@{calc n - 7}.eml
-rw-r-----. 1 @{me} @{me}  70912 @{ago 5d %b %e %H:%M} report-@{calc n - 12}.eml
$ sed '/^$/q' report-@{n}.eml
Return-Path: <bounce@@{bad}>
Received: from mx1.@{dom} (@{net}.25) by mail01.@{dom} with ESMTPS
        (TLS1.3:TLS_AES_256_GCM_SHA384) id @{HEX 10}; @{at t0 4 %a, %d %b %Y %H:%M:%S %z}
Received: from smtp.@{bad} (unknown [@{bip}]) by mx1.@{dom} with ESMTP
        id @{HEX 10} for <@{u4}@@{dom}>; @{at t0 1 %a, %d %b %Y %H:%M:%S %z}
Authentication-Results: mx1.@{dom};
        spf=pass smtp.mailfrom=bounce@@{bad};
        dkim=pass header.d=@{bad} header.s=s1;
        dmarc=none header.from=@{org}-finance.example
From: "@{p1}" <@{u1}@@{org}-finance.example>
Reply-To: @{u1}@@{bad}
To: @{u4}@@{dom}
Subject: Re: Re: overdue invoice @{calc n * 7}, please check today
Date: @{at t0 0 %a, %d %b %Y %H:%M:%S %z}
Message-ID: <@{hex 24}@@{bad}>
X-Mailer: PHPMailer 6.9.1
MIME-Version: 1.0
Content-Type: multipart/mixed; boundary="b1_@{hex 32}"

%thought spf and dkim pass, for their own domain. from header is a lookalike
$ python3 -c "import email,sys; m=email.message_from_file(open(sys.argv[1])); [print(p.get_content_type(), p.get_filename(), len(p.get_payload(decode=True) or b'')) for p in m.walk()]" report-@{n}.eml
multipart/mixed None 0
multipart/alternative None 0
text/plain None 611
text/html None 4208
text/html Invoice_@{calc n * 7}.html 40921
$ ripmime -i report-@{n}.eml -d parts/ && ls parts
Invoice_@{calc n * 7}.html  textfile0  textfile1  textfile2
$ cat parts/textfile1
Hi @{first4},

As discussed with @{first2}, this one is still open and the supplier is getting
nervous. Could you have a look before four? The document is protected, just
sign in with your normal work account to open it.

I am in meetings all day so mail works better than calling.

@{p1}
%thought "do not call me". classic
$ whois @{bad} | grep -iE 'creat|registrar:|name server'
Registrar: Example Registrar Ltd
Creation Date: @{ago 6d %Y-%m-%d}T09:12:44Z
Name Server: NS1.PARKING.EXAMPLE
Name Server: NS2.PARKING.EXAMPLE
$ dig +short A @{bad} MX @{bad} TXT @{org}-finance.example
@{bip}
10 smtp.@{bad}.
$ sha256sum parts/*.html && file parts/*.html
@{sha}  parts/Invoice_@{calc n * 7}.html
parts/Invoice_@{calc n * 7}.html: HTML document, ASCII text, with very long lines (39804)
$ grep -oE '<(form|input|script|iframe)[^>]{0,120}' parts/*.html
<script>
<script src="data:text/javascript;base64,@{b64 60}
%thought one big blob. unpack without running it
%think 6 14
$ python3 unpack.py parts/Invoice_@{calc n * 7}.html > page.html && wc -c page.html
22187 page.html
$ less page.html
%less page.html
<!doctype html>
<html>
<head>
  <title>Sign in to your account</title>
  <link rel="icon" href="https://@{bad}/a/favicon.ico">
  <style>
    body { background: #f2f2f2; font-family: "Segoe UI", sans-serif }
    .box { width: 440px; margin: 12% auto; background: #fff; padding: 44px }
    .err { color: #e81123; display: none }
    input { width: 100%; border: 0; border-bottom: 1px solid #666; padding: 6px 0 }
    button { float: right; background: #0067b8; color: #fff; border: 0; padding: 8px 32px }
  </style>
</head>
<body>
  <div class="box">
    <h1>Sign in</h1>
    <p class="err" id="e">Your account or password is incorrect.</p>
    <input id="u" value="@{u4}@@{dom}" readonly>
    <input id="p" type="password" placeholder="Password" autofocus>
    <button id="b">Next</button>
  </div>
  <script>
    // tries: always fail once, so that people type it again
    var tries = 0, id = "@{hex 12}";
    var hook = "https://@{bad}/a/c.php";

    document.getElementById("b").onclick = function () {
      tries++;
      send();
      if (tries < 2) {
        document.getElementById("e").style.display = "block";
        document.getElementById("p").value = "";
      } else {
        location = "https://@{org}-finance.example/invoice.pdf";
      }
    };

    // send() posts id, user, value and screen size to hook
  </script>
</body>
</html>
%end
%thought address is filled in already, so it was made for one person
$ grep -c '' /var/tmp/proxy-@{at t0 0 %Y%m%d}.log
@{int 800000 2400000}
$ grep -F '@{bad}' /var/tmp/proxy-@{at t0 0 %Y%m%d}.log | awk '{print $1, $3, $6, $7, $4}'
%wait 2 5
%let c1 = ip
%let c3 = ip
@{at t0 1460 %H:%M:%S} @{c1} GET https://@{bad}/a/favicon.ico 200
@{at t0 1502 %H:%M:%S} @{c1} POST https://@{bad}/a/c.php 200
@{at t0 1519 %H:%M:%S} @{c1} POST https://@{bad}/a/c.php 200
@{at t0 3121 %H:%M:%S} @{c3} GET https://@{bad}/a/favicon.ico 200
%thought two posts from one address. so somebody typed it twice
$ grep -hE '@{c1}|@{c3}' leases.txt
@{c1} @{mac} ws-@{int 100 499} @{u4}
@{c3} @{mac} ws-@{int 100 499} @{u7}
$ grep -F '@{u4}' signin-@{at t0 0 %Y%m%d}.csv | column -s, -t | tail -5
@{at t0 -30211 %H:%M:%S}  @{u4}  @{lanip}    success  Edge     mfa=ok
@{at t0 -9120 %H:%M:%S}  @{u4}  @{lanip}    success  Outlook  mfa=cached
@{at t0 1893 %H:%M:%S}  @{u4}  @{bip}  failure  Chrome   mfa=denied
@{at t0 1921 %H:%M:%S}  @{u4}  @{bip}  failure  Chrome   mfa=denied
@{at t0 1977 %H:%M:%S}  @{u4}  @{bip}  failure  Chrome   mfa=timeout
%thought six minutes later they tried it. mfa held
$ zgrep -lF '@{bad}' /srv/mail/log/mx1-*.gz | wc -l
1
$ zgrep -hF 'from=<bounce@@{bad}>' /srv/mail/log/mx1-@{at t0 0 %Y%m%d}.gz | grep -oE 'to=<[^>]+>' | sort -u
to=<@{u2}@@{dom}>
to=<@{u4}@@{dom}>
to=<@{u7}@@{dom}>
to=<@{u8}@@{dom}>
%notes
4 mailboxes got it, 2 opened the page, 1 entered a password (@{u4})
sender domain @{bad}, 6 days old, @{bip}
sign-in attempts with the stolen password failed on mfa
done: password reset asked, sessions revoked, domain on the block list
%end
%vim reply-@{u4}.txt
Hi @{first4},

Thanks for reporting this mail, that was exactly right. It was fake.

You entered your password on that page. No harm done so far: the sign-in
was stopped because you did not approve the request on your phone. We have
reset your password. Please choose a new one, not a variation of the old.

If you use the old password anywhere else, change it there too.

Nobody is angry. Two colleagues opened it as well and did not tell us.
%end
$ echo '@{sha}' >> ../iocs/hashes.txt && echo '@{bad}' >> ../iocs/domains.txt
%shownotes
