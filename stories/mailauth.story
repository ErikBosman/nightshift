%title Mail in spam
%about why invoices land in the spam folder
%group network
%let sel = s@{now %Y}
%let n = int 1100 4800
%log our own invoices end up in spam since last week
%cd ~/work/@{org}-mail
$ mkdir -p work/@{org}-mail && cd $_
$ dig +short TXT @{dom} | grep spf; dig +short TXT _dmarc.@{dom}
%wait .1 .4
"v=spf1 mx ip4:@{net}.25 include:_spf.newsletter.example -all"
"v=DMARC1; p=quarantine; rua=mailto:dmarc@@{dom}; adkim=s; aspf=s"
%thought quarantine and strict. fine, if everybody that sends for us is in there
$ grep -iE '^(from|return-path|authentication-results|received-spf|dkim-signature)|dkim=|spf=|dmarc=| d=' spam-example.eml
Return-Path: <bounce+@{hex 8}@@{red mailer.billing-tool.example}>
Authentication-Results: mx.mailbox.example;
       dkim=pass header.i=@@{red billing-tool.example} header.s=k1;
       spf=pass smtp.mailfrom=mailer.billing-tool.example;
       @{red dmarc=fail (p=QUARANTINE)} header.from=@{dom}
DKIM-Signature: v=1; a=rsa-sha256; c=relaxed/relaxed; d=billing-tool.example; s=k1;
From: @{Org} <invoices@@{dom}>
%thought spf pass, dkim pass, dmarc fail. they pass for billing-tool, not for us. nothing lines up with From
$ ls dmarc/ | wc -l; ls dmarc | tail -2
@{int 40 90}
mailbox.example!@{dom}!@{ago 2d %s}!@{ago 1d %s}.xml.gz
webmail.example!@{dom}!@{ago 2d %s}!@{ago 1d %s}.xml.gz
%vim dmarc.py
"""Add up DMARC reports: who sends mail in our name, and does it pass?"""
import collections
import gzip
import pathlib
import socket
import xml.etree.ElementTree as ET

seen = collections.Counter()
for f in pathlib.Path("dmarc").glob("*.xml.gz"):
    for rec in ET.fromstring(gzip.open(f).read()).iter("record"):
        row = rec.find("row")
        res = row.find("policy_evaluated")
        key = (row.findtext("source_ip"), res.findtext("dkim"), res.findtext("spf"))
        seen[key] += int(row.findtext("count"))

print(f"{'count':>7}  {'address':<16}{'dkim':<6}{'spf':<6}name")
for (ip, dkim, spf), n in seen.most_common(10):
    try:
        name = socket.gethostbyaddr(ip)[0]
    except OSError:
        name = "-"
    print(f"{n:>7}  {ip:<16}{dkim:<6}{spf:<6}{name}")
%end
$ python3 dmarc.py
%wait 3 7
  count  address         dkim  spf   name
@{int 21000 48000|>7}  198.51.100.25   pass  pass  mail01.@{dom}
@{n|>7}  203.0.113.80    @{red fail}  @{red fail}  out-3.billing-tool.example
@{int 600 990|>7}  192.0.2.141     pass  fail  relay.newsletter.example
@{int 60 190|>7}  203.0.113.81    @{red fail}  @{red fail}  out-4.billing-tool.example
     @{int 21 48}  198.51.100.77   fail  fail  copier.@{dom}
      @{int 3 9}  192.0.2.@{int 180 250}     fail  fail  -
%thought billing tool is new, @{n} invoices. the copier also mails, sweet. last one is somebody pretending
$ zgrep -h -A12 '203.0.113.80' dmarc/*.gz | grep -oE '<(begin|disposition)>[^<]*' | sort | uniq -c | head
     @{int 7 12} <disposition>quarantine
$ dig +short TXT k1._domainkey.@{dom}; dig +short CNAME k1._domainkey.@{dom}
%wait .1 .3
%thought no key of theirs in our dns. so finance switched to a new tool and nobody asked us
$ xdg-open 'https://help.billing-tool.example/custom-domain' 2>/dev/null
%think 25 50
$ curl -s https://api.billing-tool.example/v1/domains -H "Authorization: Bearer $(pass show billing/api)" -d domain=@{dom} | jq
%wait .8 2
{
  "domain": "@{dom}",
  "status": "pending",
  "records": [
    { "type": "CNAME", "name": "bt1._domainkey", "value": "bt1.@{hex 8}.dkim.billing-tool.example" },
    { "type": "CNAME", "name": "bt2._domainkey", "value": "bt2.@{hex 8}.dkim.billing-tool.example" },
    { "type": "CNAME", "name": "bounce", "value": "return.billing-tool.example" }
  ]
}
%thought two keys so that they can change them without us. and a bounce name in our own domain. good tool
%cd ~/src/dns
$ cd ~/src/dns && git pull -q && grep -n 'domainkey\|_dmarc' zones/@{dom}.zone
%wait .8 1.8
41:@{sel}._domainkey   IN TXT  ( "v=DKIM1; k=rsa; p=" "@{b64 40}..." )
44:_dmarc              IN TXT  "v=DMARC1; p=quarantine; rua=mailto:dmarc@@{dom}; adkim=s; aspf=s"
$ cat >> zones/@{dom}.zone
%+ ; invoices from the billing tool, asked for by @{p6}
%+ bt1._domainkey      IN CNAME bt1.@{hex 8}.dkim.billing-tool.example.
%+ bt2._domainkey      IN CNAME bt2.@{hex 8}.dkim.billing-tool.example.
%+ bounce              IN CNAME return.billing-tool.example.
%thought bounce.@{dom} is a subdomain, and aspf=s wants an exact match. relaxed is enough here
$ sed -i 's/adkim=s; aspf=s/adkim=s; aspf=r/' zones/@{dom}.zone && ./bump-serial zones/@{dom}.zone && named-checkzone @{dom} zones/@{dom}.zone
zone @{dom}/IN: loaded serial @{now %Y%m%d}01
OK
$ git commit -qam 'dns: dkim and bounce for the billing tool' && git push -q
%wait 2 4
$ until dig +short CNAME bt1._domainkey.@{dom} | grep .; do sleep 5; done
%wait 12 26
bt1.@{hex 8}.dkim.billing-tool.example.
%cd ~/work/@{org}-mail
$ cd - && curl -s -X POST https://api.billing-tool.example/v1/domains/@{dom}/verify -H "Authorization: Bearer $(pass show billing/api)" | jq -c
/home/@{me}/work/@{org}-mail
%wait .8 2
{"domain":"@{dom}","dkim":"valid","return_path":"valid","status":"active"}
$ curl -s https://api.billing-tool.example/v1/test -H "Authorization: Bearer $(pass show billing/api)" -d to=check@mailtest.example -o /dev/null && sleep 20 && curl -s https://mailtest.example/check.txt | grep -E 'spf|dkim|dmarc|score'
%wait 21 26
spf=pass    (bounce.@{dom}, relaxed: aligned)
dkim=pass   (@{dom}, bt1: aligned)
@{green dmarc=pass}
score 0.@{int 1 9} / 10 (lower is better)
%thought and the copier. it should go through mail01 like everything else
$ curl -s --netrc http://copier.@{dom}/api/smtp | jq -c; curl -s --netrc -X PUT http://copier.@{dom}/api/smtp -d '{"host":"mail01.@{dom}","port":587,"tls":true}' | jq -c
%wait .6 1.8
{"host":"direct","port":25,"tls":false}
{"host":"mail01.@{dom}","port":587,"tls":true}
%notes
invoices in spam: new billing tool sent as @{dom} without our dkim. dmarc did what we asked
three cname records added, test mail passes. @{n} invoices of last week probably unread!
copier now mails through mail01
tell @{first6}: resend the invoices of last week, and ask us before the next tool
%end
%shownotes
