%title Certificates
%about an expired certificate and a check of all the others
%group systems
%let site = portal.@{dom}
%let sip = ip
%let ser = HEX 32
%log certificate alarm @{site}
$ curl -I https://@{site}/
%wait .2 .5
curl: (60) SSL certificate problem: certificate has expired
More details here: https://curl.se/docs/sslcerts.html

curl failed to verify the legitimacy of the server and therefore could not
establish a secure connection to it. To learn more about this situation and
how to fix it, please visit the webpage mentioned above.
$ openssl s_client -connect @{site}:443 -servername @{site} </dev/null 2>/dev/null | openssl x509 -noout -subject -issuer -dates -serial -ext subjectAltName
%wait .2 .5
subject=CN=@{site}
issuer=O=@{Org}, CN=@{Org} Issuing CA 2
notBefore=@{ago 90d1h %b %e %H:%M:%S %Y} GMT
notAfter=@{ago 1h %b %e %H:%M:%S %Y} GMT
serial=@{ser}
X509v3 Subject Alternative Name:
    DNS:@{site}, DNS:www.@{site}
%thought an hour ago. renewal should have run two weeks ago
$ ssh lb01.@{dom}
%wait .5 1.2
Last login: @{ago 33d %a %b %e %H:%M:%S %Y} from @{vpnip}
%prompt @{me}@lb01:~$
$ systemctl list-timers certbot.timer --no-pager
NEXT                         LEFT     LAST                         PASSED  UNIT          ACTIVATES
@{ago 0h %a %Y-%m-%d} 23:41:10 UTC  @{int 1 9}h left  @{ago 9h %a %Y-%m-%d %H:%M:%S} UTC  9h ago  certbot.timer certbot.service

1 timers listed.
$ journalctl -u certbot -n 9 --no-pager -o cat
Processing /etc/letsencrypt/renewal/@{site}.conf
Renewing an existing certificate for @{site} and www.@{site}
Certbot failed to authenticate some domains (authenticator: webroot). The CA reported these problems:
  Domain: www.@{site}
  Type:   dns
  Detail: DNS problem: NXDOMAIN looking up A for www.@{site}
Failed to renew certificate @{site} with error: Some challenges have failed.
1 renew failure(s), 0 parse failure(s)
certbot.service: Main process exited, code=exited, status=1/FAILURE
$ journalctl -u certbot --since -40d --no-pager -o cat | grep -c 'Failed to renew'
@{int 28 44}
%thought it has failed twice a day for two weeks. nobody looked
$ dig +short www.@{site}; dig +short @{site}
@{sip}
%thought somebody cleaned up the www record. nothing uses it, so drop the name
$ sudo certbot certonly --cert-name @{site} -d @{site} --webroot -w /var/www/acme --force-renewal
%secret [sudo] password for @{me}:
Saving debug log to /var/log/letsencrypt/letsencrypt.log
%wait 3 8
Renewing an existing certificate for @{site}

Successfully received certificate.
Certificate is saved at: /etc/letsencrypt/live/@{site}/fullchain.pem
Key is saved at:         /etc/letsencrypt/live/@{site}/privkey.pem
This certificate expires on @{ago 0d %Y}-@{int 10 12}-@{int 10 28}.
These files will be updated when the certificate renews.
Certbot has set up a scheduled task to automatically renew this certificate in the background.
$ sudo haproxy -c -f /etc/haproxy/haproxy.cfg && sudo systemctl reload haproxy
Configuration file is valid
$ curl -sI https://@{site}/ | head -1
HTTP/2 200
%thought back. one hour and @{int 10 50} minutes in total
$ sudo certbot certificates 2>/dev/null | grep -E 'Name|Expiry'
  Certificate Name: @{site}
    Expiry Date: (VALID: 89 days)
  Certificate Name: git.@{dom}
    Expiry Date: (VALID: 61 days)
  Certificate Name: mail.@{dom}
    Expiry Date: (VALID: @{yellow 12 days})
%thought mail has 12 days left, so that one fails as well. renewal starts at 30
$ sudo certbot renew --cert-name mail.@{dom} --dry-run 2>&1 | grep -E 'Detail|Type|success|fail'
%wait 4 9
  Type:   unauthorized
  Detail: @{sip}: Invalid response from http://mail.@{dom}/.well-known/acme-challenge/@{b64 24}: 403
$ grep -rn -B1 -A4 'well-known' /etc/nginx/conf.d/mail.conf
22-    location ~ /\. {
23:        # protects .git, .env and so on, but also .well-known
24-        deny all;
25-    }
$ sudo sed -i 's|location ~ /\\\\.|location ~ /\\\\.(?!well-known)|' /etc/nginx/conf.d/mail.conf && sudo nginx -t && sudo systemctl reload nginx
nginx: the configuration file /etc/nginx/nginx.conf syntax is ok
nginx: configuration file /etc/nginx/nginx.conf test is successful
$ «sudo certbot renew --cert-name mail.@{dom}» 2>&1 | tail -3
%wait 4 9
Congratulations, all renewals succeeded:
  /etc/letsencrypt/live/mail.@{dom}/fullchain.pem (success)
- - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
$ exit
logout
Connection to lb01.@{dom} closed.
%prompt
%thought now everything else. do not trust the list, ask the network
%cd ~/scripts
$ cd scripts
%vim certs.py
"""Ask every host for its certificate and print the days that are left."""
import concurrent.futures
import datetime
import socket
import ssl
import sys


def days(host):
    ctx = ssl.create_default_context()
    try:
        with socket.create_connection((host, 443), timeout=4) as raw:
            with ctx.wrap_socket(raw, server_hostname=host) as s:
                end = ssl.cert_time_to_seconds(s.getpeercert()["notAfter"])
    except ssl.SSLCertVerificationError as e:
        return -1, e.verify_message
    except OSError as e:
        return 999, str(e)
    now = datetime.datetime.now().timestamp()
    return int((end - now) / 86400), "ok"


hosts = sys.stdin.read().split()
with concurrent.futures.ThreadPoolExecutor(20) as pool:
    rows = sorted(zip(pool.map(days, hosts), hosts))
for (left, why), host in rows:
    print(f"{left:>5}  {host:<34}{why}")
%end
$ dig +noall +answer AXFR @{dom} @dns01.@{dom} | awk '$4=="A"{sub(/\.$/,"",$1); print $1}' | sort -u > hosts.txt; wc -l < hosts.txt
%wait .5 1.2
@{int 60 140}
$ python3 certs.py < hosts.txt | grep -v refused | head -14
%wait 6 12
   -1  old-intranet.@{dom|<21}certificate has expired
   -1  printer-2.@{dom|<24}self-signed certificate
   -1  nas.@{dom|<30}IP address mismatch
    9  @{pick vpn;wiki;crm}.@{dom|<30}ok
   34  grafana.@{dom|<26}ok
   61  git.@{dom|<30}ok
   77  registry.@{dom|<25}ok
   89  mail.@{dom|<29}ok
   89  portal.@{dom|<27}ok
  211  idp.@{dom|<30}ok
$ testssl --quiet --color 0 -p -U https://portal.@{dom} | grep -E 'offered|VULN|not vulnerable' | cut -c1-90
%wait 25 40
 SSLv2      not offered (OK)
 SSLv3      not offered (OK)
 TLS 1      not offered
 TLS 1.1    not offered
 TLS 1.2    offered (OK)
 TLS 1.3    offered (OK): final
 Heartbleed (CVE-2014-0160)                not vulnerable (OK), no heartbeat extension
 CCS (CVE-2014-0224)                       not vulnerable (OK)
 ROBOT                                     not vulnerable (OK)
 LOGJAM (CVE-2015-4000), experimental      not vulnerable (OK): no DH EXPORT ciphers
%notes
@{site} was down for an hour: www record gone, so renewal failed for two weeks
mail would have been next, 403 on .well-known. both fixed
the real problem: nobody sees a failed renewal. certs.py now runs daily, alarm at 21 days
leftover: old-intranet (switch off?), one at 9 days, owner is @{p5}
%end
$ systemctl --user enable --now certs.timer && systemctl --user list-timers --no-pager | head -2
Created symlink '/home/@{me}/.config/systemd/user/timers.target.wants/certs.timer' → '/home/@{me}/.config/systemd/user/certs.timer'.
NEXT                            LEFT LAST PASSED UNIT        ACTIVATES
@{ago 0h %a %Y-%m-%d} 06:30:00 @{now %Z}    @{int 2 6}h -         - certs.timer certs.service
%shownotes
