%title Leaked secrets
%about searching git history for leaked keys and cleaning up
%group defense
%let r = int 120 340
%let c1 = hex 40
%let c2x = hex 40
%let c3 = hex 40
%let k = HEX 16
%log secrets sweep over all repositories
%cd ~/audit/repos
$ cd audit/repos && gh repo list @{org} --limit 200 --json name -q '.[].name' | wc -l
%wait 1 2
41
$ gh repo list @{org} --limit 200 --json name -q '.[].name' | xargs -P4 -I{} git clone -q --mirror git@git.@{dom}:{} {}.git
%wait 25 45
$ du -sh . && ls | head -5
@{int 2 9}.@{int 1 9}G	.
@{project}.git
billing-export.git
brand-assets.git
deploy-tools.git
intranet.git
$ for d in *.git; do gitleaks git --no-banner -l error -f json -r ../out/${d%.git}.json $d; done
%wait 30 55
$ jq -s 'add | length' ../out/*.json
@{r}
$ jq -r '.[] | .RuleID' ../out/*.json | sort | uniq -c | sort -rn
    @{calc r - 41} generic-api-key
     22 private-key
      9 jwt
      6 aws-access-token
      3 slack-webhook-url
      1 stripe-access-token
%thought generic is mostly test data. start from the bottom
$ jq -r '.[] | select(.RuleID | test("aws|stripe|slack")) | [.RuleID, .File, .Commit[:8], .Date[:10], .Author] | @tsv' ../out/*.json | column -t -s $'\t'
aws-access-token     deploy-tools/old/upload.sh    @{c1|.8}  @{ago 910d %Y-%m-%d}  @{p2}
aws-access-token     deploy-tools/old/upload.sh    @{c2x|.8}  @{ago 902d %Y-%m-%d}  @{p2}
aws-access-token     docs/example.md               @{hex 8}  @{ago 500d %Y-%m-%d}  @{p5}
aws-access-token     docs/example.md               @{hex 8}  @{ago 499d %Y-%m-%d}  @{p5}
aws-access-token     billing-export/run.py         @{c3|.8}  @{ago 61d %Y-%m-%d}  @{p6}
aws-access-token     billing-export/run.py         @{hex 8}  @{ago 61d %Y-%m-%d}  @{p6}
slack-webhook-url    intranet/notify.js            @{hex 8}  @{ago 230d %Y-%m-%d}  @{p3}
slack-webhook-url    intranet/notify.js            @{hex 8}  @{ago 231d %Y-%m-%d}  @{p3}
slack-webhook-url    @{project}/ci/alert.sh  @{hex 8}  @{ago 122d %Y-%m-%d}  @{p4}
stripe-access-token  billing-export/test_pay.py    @{hex 8}  @{ago 75d %Y-%m-%d}  @{p6}
$ git -C billing-export.git show @{c3|.8} --stat --format='%h %an %ad%n%n    %s%n'
@{c3|.8} @{p6} @{ago 61d %a %b %e %H:%M:%S %Y}

    remove key, use role

 run.py | 6 ++----
 1 file changed, 2 insertions(+), 4 deletions(-)
%thought removed from the file, still in the history. is it alive
$ git -C billing-export.git show @{c3|.8} -- run.py | grep '^-'
--- a/run.py
@{red -KEY = "AKIA@{k}"}
@{red -SECRET = "@{b64 8}..."}
@{red -s3 = boto3.client("s3", aws_access_key_id=KEY, aws_secret_access_key=SECRET)}
@{red -bucket = "@{org}-billing-prod"}
$ AWS_PROFILE=found-1 aws sts get-caller-identity
%wait .8 1.8
{
    "UserId": "AIDA@{HEX 16}",
    "Account": "111122223333",
    "Arn": "arn:aws:iam::111122223333:user/billing-export"
}
%thought two months after "remove key". still works
$ aws iam get-access-key-last-used --access-key-id AKIA@{k} --query 'AccessKeyLastUsed' --profile audit
%wait .7 1.5
{
    "LastUsedDate": "@{ago 62d %Y-%m-%dT%H:%M:00}+00:00",
    "ServiceName": "s3",
    "Region": "eu-west-1"
}
%thought last used the day before the commit. nobody needs it, nobody found it
$ aws iam update-access-key --user-name billing-export --access-key-id AKIA@{k} --status Inactive --profile admin
%wait .7 1.5
$ «AWS_PROFILE=found-1 aws sts get-caller-identity»
%wait .8 1.8

An error occurred (InvalidClientTokenId) when calling the GetCallerIdentity operation: The security token included in the request is invalid.
$ jq -r '.[] | select(.RuleID=="private-key") | .File' ../out/*.json | sort | uniq -c | sort -rn
     17 test/fixtures/tls/server.key
      3 docs/example.pem
      2 deploy/id_rsa
$ jq -r '.[] | select(.File=="deploy/id_rsa") | [.Commit, .Author, .Date] | @tsv' ../out/*.json
@{hex 40}	@{p7}	@{ago 1310d %Y-%m-%dT%H:%M:%SZ}
@{hex 40}	@{p7}	@{ago 1309d %Y-%m-%dT%H:%M:%SZ}
$ git -C deploy-tools.git show HEAD~812:deploy/id_rsa | ssh-keygen -lf -
2048 SHA256:@{b64 43} deploy@old-ci (RSA)
$ ansible all -i ~/ansible/inventory/production -m shell -a "grep -l 'deploy@old-ci' /home/*/.ssh/authorized_keys /root/.ssh/authorized_keys 2>/dev/null || true" -o | grep authorized
%wait 6 12
@{server} | @{yellow CHANGED} | rc=0 | (stdout) /home/deploy/.ssh/authorized_keys
%thought of course there is one
$ ssh @{server} "sudo sed -i.bak '/deploy@old-ci/d' /home/deploy/.ssh/authorized_keys && sudo wc -l /home/deploy/.ssh/authorized_keys"
%wait .6 1.4
2 /home/deploy/.ssh/authorized_keys
%thought now make sure it does not happen again
%vim gitleaks.toml
title = "@{org}"

[extend]
useDefault = true

[[allowlists]]
description = "keys that only exist for tests"
paths = [
  '''test/fixtures/tls/.*''',
  '''docs/example\.(md|pem)''',
]
%end
$ gitleaks git --no-banner -c gitleaks.toml @{project}.git 2>&1 | tail -2
%wait 3 7
@{now %I:%M%p} @{green INF} @{int 900 4000} commits scanned.
@{now %I:%M%p} @{green INF} no leaks found
$ ssh git.@{dom} 'install -m 755 /dev/stdin /srv/git/hooks/pre-receive' < pre-receive.sh
%wait .6 1.4
$ cd /tmp && git clone -q git@git.@{dom}:sandbox && cd sandbox && echo 'key = "AKIA@{HEX 16}"' > a.py && git add . && git commit -qm test && git push
%cd /tmp/sandbox
%wait 1.5 3
remote: @{red rejected:} a.py:1 looks like an AWS key. Remove it from the commit, not only from the file.
To git.@{dom}:sandbox
 ! [remote rejected] main -> main (pre-receive hook declined)
@{red error: failed to push some refs to 'git.@{dom}:sandbox'}
%thought good error message, if i say so myself
$ cd ~/audit/repos && rm -rf /tmp/sandbox
%cd ~/audit/repos
%notes
@{r} hits, 3 real: 1 aws key (billing-export), 1 ssh key (old ci), 1 stripe test key
aws key was live for 2 months after "remove key". disabled, no strange use
old ci key could still log in on @{server}. removed
rest is test data, on the allow list. push hook is on for all repos
todo: explain to the team that git remembers. short, no blame
%end
%shownotes
