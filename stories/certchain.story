%title Only on the phone
%about a certificate that is fine everywhere, except where it is not
%group network
%let h = api.@{dom}
%let d = int 20 70
%log app of @{Org} does not connect on some phones. in every browser it works
$ curl -sI https://@{h}/ | head -1; openssl s_client -connect @{h}:443 -servername @{h} </dev/null 2>/dev/null | grep -E 'Verify|depth'
%wait .4 1
HTTP/2 200
Verify return code: @{red 21 (unable to verify the first certificate)}
%thought curl says yes, openssl says no. already funny
$ openssl s_client -connect @{h}:443 -servername @{h} -showcerts </dev/null 2>/dev/null | grep -E '^ *[0-9]+ s:|^ *i:'
%wait .3 .9
 0 s:CN=@{h}
   i:C=US, O=Example Trust, CN=Example Trust R@{int 10 14}
%thought one certificate. our server sends its own, but not the one in the middle. the chain has a hole
%thought a browser has seen that middle one before on another site, or fetches it. a fresh phone does neither
$ curl -s --cacert /dev/null -I https://@{h}/ -v 2>&1 | grep -iE 'ssl cert'; openssl x509 -in <(openssl s_client -connect @{h}:443 </dev/null 2>/dev/null) -noout -ext authorityInfoAccess -enddate
%wait .4 1
* SSL certificate problem: unable to get local issuer certificate
Authority Information Access: 
    CA Issuers - URI:http://r12.i.trust.example/
notAfter=@{at @{epoch 0s} @{calc d * 86400} %b %e %H:%M:%S %Y} GMT
$ ssh @{server} 'grep -rn "ssl_certificate " /etc/nginx/ | grep -v "#"; sudo ls -l --time-style=+%F /etc/letsencrypt/live/@{h}/ | awk "{print \$6, \$7, \$9}"'
%wait .8 1.8
/etc/nginx/conf.d/api.conf:9:    ssl_certificate /etc/letsencrypt/live/@{h}/@{red cert.pem};
/etc/nginx/conf.d/www.conf:9:    ssl_certificate /etc/letsencrypt/live/www.@{dom}/fullchain.pem;
@{ago 12d %Y-%m-%d} cert.pem ../../archive/@{h}/cert7.pem
@{ago 12d %Y-%m-%d} chain.pem ../../archive/@{h}/chain7.pem
@{ago 12d %Y-%m-%d} fullchain.pem ../../archive/@{h}/fullchain7.pem
%thought cert.pem instead of fullchain.pem. one word. but why did it work until twelve days ago
$ ssh @{server} "for i in 6 7; do sudo openssl x509 -in /etc/letsencrypt/archive/@{h}/cert\$i.pem -noout -issuer -startdate; done"
%wait .8 1.8
issuer=C=US, O=Example Trust, CN=Example Trust @{yellow R3}
notBefore=@{ago 72d %b %e %H:%M:%S %Y} GMT
issuer=C=US, O=Example Trust, CN=Example Trust @{yellow R12}
notBefore=@{ago 12d %b %e %H:%M:%S %Y} GMT
%thought there. the middle one changed with the last renewal. phones still knew R3 by accident. it was wrong all along, just invisible
$ ssh @{server} "sudo sed -i 's#/cert.pem;#/fullchain.pem;#' /etc/nginx/conf.d/api.conf && sudo nginx -t 2>&1 | tail -1 && sudo systemctl reload nginx"
%wait 1 2.4
nginx: configuration file /etc/nginx/nginx.conf test is successful
$ openssl s_client -connect @{h}:443 -servername @{h} -showcerts </dev/null 2>/dev/null | grep -E '^ *[0-9]+ s:|^ *i:|Verify'
%wait .3 .9
 0 s:CN=@{h}
   i:C=US, O=Example Trust, CN=Example Trust R12
 1 s:C=US, O=Example Trust, CN=Example Trust R12
   i:C=US, O=Example Trust Root, CN=Example Root X1
Verify return code: @{green 0 (ok)}
%thought complete. where else did we do this
%vim chains.py
"""Check every name with an empty memory: no cache, no helpful fetching."""
import datetime
import socket
import ssl
import sys

ctx = ssl.create_default_context()
for line in open(sys.argv[1]):
    host, _, port = line.strip().partition(":")
    try:
        with socket.create_connection((host, int(port or 443)), 5) as s:
            with ctx.wrap_socket(s, server_hostname=host) as t:
                end = ssl.cert_time_to_seconds(t.getpeercert()["notAfter"])
        days = int(end - datetime.datetime.now().timestamp()) // 86400
        print(f"{'ok' if days > 20 else 'SOON':<6}{days:>4} days  {host}")
    except ssl.SSLCertVerificationError as e:
        print(f"{'BAD':<6}{'':>9}  {host}: {e.verify_message}")
    except OSError as e:
        print(f"{'?':<6}{'':>9}  {host}: {e}")
%end
$ grep -rhoE 'server_name [^;]+' ~/ansible/roles/*/templates | awk '{print $2}' | sort -u > names; wc -l < names; python3 chains.py names | sort | head -9
%wait 9 18
@{int 24 60}
BAD             files.@{dom}: @{red unable to get local issuer certificate}
BAD             old.@{dom}: @{red Hostname mismatch, certificate is not valid for 'old.@{dom}'}
SOON    9 days  wiki.@{dom}
ok     @{int 21 80} days  api.@{dom}
ok     @{int 21 80} days  auth.@{dom}
ok     @{int 21 80} days  git.@{dom}
ok     @{int 21 80} days  mail.@{dom}
ok     @{int 21 80} days  portal.@{dom}
ok     @{int 21 80} days  status.@{dom}
%thought files has the same mistake, and wiki does not renew itself. fix both now
$ ssh files.@{dom} "sudo sed -i 's#/cert.pem\$#/fullchain.pem#' /etc/httpd/conf.d/ssl.conf && sudo systemctl reload httpd"; ssh wiki.@{dom} 'systemctl is-enabled certbot-renew.timer; sudo systemctl enable --now certbot-renew.timer; sudo certbot renew --quiet && echo renewed'
%wait 9 16
@{red disabled}
Created symlink '/etc/systemd/system/timers.target.wants/certbot-renew.timer'.
renewed
$ python3 chains.py names | grep -v ^ok
%wait 9 18
BAD             old.@{dom}: Hostname mismatch, certificate is not valid for 'old.@{dom}'
%thought old.@{dom}: does anybody still use that
$ ssh old.@{dom} 'sudo awk "{print \$1}" /var/log/httpd/access_log | sort -u | wc -l; tail -1 /var/log/httpd/access_log | cut -c1-90'
%wait .8 1.8
1
@{net}.12 - - [@{now %d/%b/%Y:%H:%M}:01 +0000] "GET / HTTP/1.1" 200 @{int 100 900} "-" "check_http"
%thought only our own monitoring. it asks every minute whether the thing that nobody uses is still there
$ ansible-playbook -i ~/ansible/inventory/production ~/ansible/monitoring.yml --tags chains -e file=chains.py | tail -1
%wait 9 16
mon01.@{dom} : ok=6    changed=2    unreachable=0    failed=0
%notes
api and files sent only half of the certificate chain. invisible until the middle one changed 12 days ago
fixed both. wiki did not renew by itself, now it does
check runs daily, with an empty memory like a new phone
old.@{dom} is only visited by our own monitoring. ask if it can go
%end
%shownotes
