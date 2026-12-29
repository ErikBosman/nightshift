%title Forgotten names
%about looking for DNS names that point to nothing
%group testing
%let old = @{pick promo;event;jobs}-@{ago 900d %Y}
%let b = @{old}-@{org}
%log dns names of @{dom} that nobody looks after any more
%cd ~/audit/dns
$ mkdir -p audit/dns && cd $_
$ dig axfr @{dom} @@{dc} | awk '$4=="CNAME" || $4=="A" {print $1, $4, $5}' > names; wc -l < names; grep -c CNAME names
%wait .5 1.4
@{int 210 460}
@{int 42 88}
$ awk '$2=="CNAME"{print $3}' names | grep -v '@{dom}' | awk -F. '{print $(NF-2)"."$(NF-1)}' | sort | uniq -c | sort -rn
     @{int 14 30} cloudhost.example
      @{int 6 12} pages.example
      @{int 3 5} mailer.example
      2 shop-platform.example
%thought those point to somebody else's house. is there still someone home
%vim check.sh
#!/bin/bash
# prints every alias of which the target is gone
while read -r name type target; do
    [ "$type" = CNAME ] || continue
    if [ -z "$(dig +short "$target")" ]; then
        echo "$name  NXDOMAIN  $target"
    else
        body=$(curl -skm 6 "https://${name%.}/" | head -c 400)
        grep -qiE 'no such (app|site|bucket)|not configured' <<< "$body" &&
            echo "$name  UNCLAIMED  $target"
    fi
done < names
%end
$ bash check.sh | tee gone
%wait 40 75
%pace 1.5
@{old}.@{dom}.  @{red UNCLAIMED}  @{b}.cloudhost.example.
docs-old.@{dom}.  @{yellow NXDOMAIN}  @{org}-docs.pages.example.
beta.@{dom}.  @{yellow NXDOMAIN}  beta-@{int 100 900}.shop-platform.example.
%thought three. the first is the interesting one: the name at cloudhost is free, anybody can register it
$ curl -sk https://@{old}.@{dom}/ | head -3
<h1>No such app</h1>
<p>There is no app with the name <b>@{b}</b>. Is it yours?
<a href="/new">Create it</a>.</p>
%thought "is it yours? create it". friendly. then the page of a stranger lives under our name, with a valid certificate
$ git -C ~/src/dns log --format='%as %an  %s' -S'@{old}' -- zones/@{dom} | cat
@{ago 930d %Y-%m-%d} @{p4}  campaign site
$ curl -sI https://www.@{dom}/login | grep -iE 'set-cookie|content-security'
%wait .2 .6
set-cookie: session=@{hex 24}; Domain=.@{dom}; Path=/; Secure
%thought and the session cookie is valid for all of *.@{dom}. so such a page could also read who is logged in. worse than it looked
$ curl -s 'https://crt.example/?q=%25.@{dom}&output=json' | jq -r '.[].name_value' | sort -u | comm -23 - <(awk '{print $1}' names | sed 's/\.$//' | sort -u) | head -5
%wait 3 7
@{int 1 9}.staging.@{dom}
%thought no certificate for @{old} since @{ago 700d %Y}. so nobody took it yet. claim it myself, then remove it
$ cloudhost apps create @{b} --note 'parked by @{u1}, do not delete before dns is clean'
%wait 2 4
Created @{b} (free plan)
%cd ~/src/dns
$ cd ~/src/dns && sed -i '/^@{old}\b/d; /^docs-old\b/d; /^beta\b/d' zones/@{dom} && git diff --stat | cat
 zones/@{dom} | 3 ---
 1 file changed, 3 deletions(-)
$ named-checkzone @{dom} zones/@{dom} | tail -1 && git commit -qam 'remove three names that point to nothing' && git push -q && sleep 60; dig +short @{old}.@{dom} | wc -l
%wait 62 66
OK
0
%vim .github/workflows/dangling.yml
name: dangling names
on:
  schedule:
    - cron: "40 4 * * 1"
jobs:
  check:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@@{hex 40} # v4.2.2
      - run: ./scripts/names.sh > names && ./scripts/check.sh | tee gone
      - run: test ! -s gone
%end
$ cp ~/audit/dns/check.sh scripts/ && git add -A && git commit -qm 'weekly check for dangling names' && git push -q
%wait 1 3
%notes
three names pointed to services that we stopped using
@{old}.@{dom} could be claimed by anybody. parked it myself, then removed the name
cookie is valid for all subdomains, ask @{first2} to narrow that down
rule for the wiki: first remove the name, then the service. never the other way around
%end
%shownotes
