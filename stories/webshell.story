%title A file too many
%about a strange file between the pictures of a website
%group defense
%let f = @{pick thumb;cache;img}_@{hex 6}.php
%let ip = @{ext}
%let t = epoch 6d2h
%log monitoring: @{server} sends mail, and it should not
$ ssh @{server}
%wait .5 1.3
Last login: @{ago 9d %a %b %e %H:%M:%S %Y} from @{vpnip}
%prompt [root@@{server} ~]#
$ find /var/www -name '*.php' -newermt '-30 days' -printf '%TY-%Tm-%Td %TH:%TM %u %s %p\n' | sort
%wait 1 3
@{at t 0 %Y-%m-%d %H:%M} apache @{int 1200 4000} @{red /var/www/site/uploads/@{ago 6d %Y/%m}/@{f}}
@{at t 900 %Y-%m-%d %H:%M} apache @{int 40000 80000} @{red /var/www/site/wp-includes/class-wp-cron-util.php}
%thought php in the uploads directory. there should only be pictures in there. and a second one that hides between real files
$ mkdir -p /root/case && cp -p /var/www/site/uploads/@{ago 6d %Y/%m}/@{f} /var/www/site/wp-includes/class-wp-cron-util.php /root/case/ && sha256sum /root/case/* | cut -c1-90
@{hex 64}  /root/case/@{f|.20}
@{hex 64}  /root/case/class-wp-cron-util.php
$ head -c 300 /root/case/@{f} | cat -v; echo; grep -oE '(eval|base64_decode|gzinflate|system|assert|move_uploaded_file)\b' /root/case/*.php | sort | uniq -c
<?php /* image cache helper */ $k = "@{hex 32}"; if (md5($_COOKIE["s"]) !== $k) { http_response_code(404); exit; }
      1 /root/case/@{f}:base64_decode
      1 /root/case/@{f}:gzinflate
     @{int 4 9} /root/case/class-wp-cron-util.php:base64_decode
      1 /root/case/class-wp-cron-util.php:move_uploaded_file
%thought gives a 404 to everybody without the right cookie. so a scanner sees nothing. but the access log does
$ zgrep -hF '@{f}' /var/log/httpd/site-access* | awk '{print $1, $4, $6, $9, $10}' | sort -k2 | head -5; zgrep -hF '@{f}' /var/log/httpd/site-access* | wc -l
%wait 2 5
@{ip} [@{at t 4 %d/%b/%Y:%H:%M:%S} "GET 404 0
@{ip} [@{at t 9 %d/%b/%Y:%H:%M:%S} "POST 200 @{int 200 900}
@{ip} [@{at t 40 %d/%b/%Y:%H:%M:%S} "POST 200 @{int 200 900}
@{ip} [@{at t 71 %d/%b/%Y:%H:%M:%S} "POST 200 @{int 2000 9000}
@{ip} [@{at t 900 %d/%b/%Y:%H:%M:%S} "POST 200 @{int 200 900}
@{int 40 90}
%thought a 404 from a script is suspicious enough: size 0, while our own 404 page is 9 kB. remember that trick
%thought how did it get in. look at the minutes before
$ zgrep -hF '@{ip}' /var/log/httpd/site-access* | awk '{print $4, $6, $7, $9}' | sort | head -6
%wait 2 5
[@{at t -310 %d/%b/%Y:%H:%M:%S} "GET /wp-content/plugins/gallery-plus/readme.txt 200
[@{at t -302 %d/%b/%Y:%H:%M:%S} "GET /wp-login.php 200
[@{at t -6 %d/%b/%Y:%H:%M:%S} "POST /wp-admin/admin-ajax.php?action=gp_upload @{red 200}
[@{at t 4 %d/%b/%Y:%H:%M:%S} "GET /uploads/@{ago 6d %Y/%m}/@{f} 404
[@{at t 9 %d/%b/%Y:%H:%M:%S} "POST /uploads/@{ago 6d %Y/%m}/@{f} 200
[@{at t 40 %d/%b/%Y:%H:%M:%S} "POST /uploads/@{ago 6d %Y/%m}/@{f} 200
%thought gallery-plus. reads the version, uploads through the plugin, done. five minutes
$ grep -m1 -i 'stable tag' /var/www/site/wp-content/plugins/gallery-plus/readme.txt; wp --path=/var/www/site --allow-root plugin list --fields=name,version,update_version | grep gallery
%wait 1 3
Stable tag: 3.2.@{int 0 4}
gallery-plus	3.2.@{int 0 4}	3.2.9
%thought fixed two months ago. nobody updated. what did it send
$ postqueue -p | tail -1; grep -c 'from=<www@' /var/log/maillog; ls -la /tmp /dev/shm /var/tmp | grep apache; crontab -u apache -l
%wait .5 1.5
-- @{int 900 4000} Kbytes in @{red @{int 2000 9000}} Requests.
@{int 9000 40000}
no crontab for apache
$ systemctl stop postfix httpd && postsuper -d ALL 2>&1 | tail -1
%wait 2 4
postsuper: Deleted: @{int 2000 9000} messages
%thought site is off. now not "clean", because i will miss one. build it again from the source, and only take the data along
$ wp --path=/var/www/site --allow-root core verify-checksums 2>&1 | tail -3; wp --path=/var/www/site --allow-root plugin verify-checksums --all 2>&1 | tail -2
%wait 6 12
@{yellow Warning:} File should not exist: wp-includes/class-wp-cron-util.php
@{yellow Warning:} File doesn't verify against checksum: @{red wp-includes/load.php}
Error: WordPress installation doesn't verify against checksums.
%thought load.php as well, i had missed that one. exactly why
$ mv /var/www/site /root/case/site-old && git clone -q https://git.@{dom}/web/site.git /var/www/site && rsync -a --exclude='*.php*' --exclude='*.phtml' --exclude=.htaccess /root/case/site-old/uploads/ /var/www/site/uploads/ && find /var/www/site/uploads -name '*.ph*' | wc -l
%wait 12 25
0
$ wp --path=/var/www/site --allow-root user list --role=administrator --fields=user_login,user_registered
%wait .8 2
user_login	user_registered
@{u2}	@{ago 900d %Y-%m-%d %H:%M:%S}
@{red wp_support}	@{at t 1100 %Y-%m-%d %H:%M:%S}
$ wp --path=/var/www/site --allow-root user delete wp_support --reassign=1 && wp --path=/var/www/site --allow-root config shuffle-salts && wp --path=/var/www/site --allow-root user reset-password @{u2}
%wait 2 4
Success: Removed user 4 from site.
Success: Shuffled the salt keys.
Success: Password reset for 1 user.
%vim /etc/httpd/conf.d/uploads.conf
# pictures are pictures. nothing in here is ever a program
<Directory "/var/www/site/uploads">
    php_admin_flag engine off
    <FilesMatch "\.(php|phtml|phar|cgi|pl|py)">
        Require all denied
    </FilesMatch>
    AllowOverride None
    Options -ExecCGI -Indexes
</Directory>
%end
$ chown -R root:apache /var/www/site && chown -R apache /var/www/site/uploads && httpd -t && systemctl start httpd postfix && curl -s -o /dev/null -w '%{http_code}\n' https://www.@{dom}/
%wait 2 4
Syntax OK
200
$ wp --path=/var/www/site --allow-root plugin update gallery-plus && wp --path=/var/www/site --allow-root plugin auto-updates enable --all | tail -1
%wait 5 10
Success: Updated 1 of 1 plugins.
Success: Enabled @{int 6 14} of @{int 6 14} plugin auto-updates.
$ exit
%prompt
%wait .1 .3
logout
Connection to @{server} closed.
%notes
@{server}: in through an old gallery plugin on @{at t 0 %a %e %b %H:%M}, two extra php files + a changed one + an admin account
used for spam. customer data: no database dump in the logs, but it could. tell @{first2}
site rebuilt from git, old one kept in /root/case. uploads can never run code again
password of the database is still the old one! change tomorrow with @{first4}
%end
%shownotes
