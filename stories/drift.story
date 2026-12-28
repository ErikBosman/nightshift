%title Drift
%about what is really running, compared with what we wrote down
%group systems
%let sg = sg-0@{hex 16}
%let ami = ami-0@{hex 16}
%let n = int 210 480
%log infrastructure check: does the code still match the cloud?
%cd ~/src/infra
$ cd src/infra && git pull -q && ls
%wait .8 1.8
README.md  backend.tf  dns.tf  main.tf  modules  network.tf  prod.tfvars  storage.tf
$ export AWS_PROFILE=audit && tofu init -input=false | tail -1
%wait 4 9
commands will detect it and remind you to do so if necessary.
$ tofu plan -var-file=prod.tfvars -out=plan.bin -no-color > plan.txt; tail -3 plan.txt
%wait 40 70

@{bold Plan:} 1 to add, 6 to change, @{red 1 to destroy}.
%thought eight differences, and nobody changed the code. so somebody clicked
$ grep -E '^  # ' plan.txt
  # aws_db_instance.shop will be updated in-place
  # aws_instance.report @{red must be replaced}
  # aws_route53_record.portal will be updated in-place
  # aws_s3_bucket_public_access_block.uploads will be updated in-place
  # aws_security_group.web will be updated in-place
  # aws_security_group_rule.office will be updated in-place
  # aws_autoscaling_group.web will be updated in-place
%thought never just say "apply" now. every one of these has a reason, good or bad
$ grep -A16 'aws_security_group.web will' plan.txt
  # aws_security_group.web will be updated in-place
  ~ resource "aws_security_group" "web" {
        id      = "@{sg}"
        name    = "web"
      ~ ingress = [
          - {
              - cidr_blocks = [
                  - "0.0.0.0/0",
                ]
              - description = "@{red temp test @{first5}}"
              - from_port   = 9200
              - protocol    = "tcp"
              - to_port     = 9200
            },
            # (2 unchanged elements hidden)
        ]
%thought port 9200, search database, open to the whole world. "temp"
$ aws cloudtrail lookup-events --lookup-attributes AttributeKey=ResourceName,AttributeValue=@{sg} --max-results 3 --query 'Events[].[EventTime,EventName,Username]' --output text
%wait 1 2.5
@{ago 33d %Y-%m-%dT%H:%M:%S}+00:00	AuthorizeSecurityGroupIngress	@{u5}
@{ago 200d %Y-%m-%dT%H:%M:%S}+00:00	CreateSecurityGroup	deploy
$ curl -sm 4 http://search.@{dom}:9200/_cat/indices?h=index,docs.count
%wait .3 .9
products @{int 10000 90000}
logs-web @{int 1000000 9000000}
%thought product names and web logs. logs have addresses of visitors. a month long, for everyone. close it, and look who came by
$ tofu apply -var-file=prod.tfvars -target=aws_security_group.web -auto-approve | tail -2
%wait 6 12

@{green Apply complete! Resources: 0 added, 1 changed, 0 destroyed.}
$ «curl -sm 4 http://search.@{dom}:9200/_cat/indices»; echo "exit $?"
%wait 4 4.2
exit 28
$ aws athena start-query-execution --work-group audit --query-string "select srcaddr, sum(bytes) b, count(*) n from flow where dstport=9200 and action='ACCEPT' and not srcaddr like '10.%' group by 1 order by 2 desc limit 5" --query QueryExecutionId --output text > q && sleep 25 && aws athena get-query-results --query-execution-id $(cat q) --query 'ResultSet.Rows[1:].Data[].VarCharValue' --output text | xargs -n3
%wait 26 31
@{ext} @{int 40000 90000} @{int 100 400}
@{ext} @{int 9000 39000} @{int 20 99}
@{ext} @{int 1000 8000} @{int 5 19}
@{ext} @{int 400 900} 2
@{ext} @{int 400 900} 1
%thought scanners that asked "who are you" and left. at most 90 kB, the logs are gigabytes. lucky again
$ grep -A12 'aws_instance.report must' plan.txt
  # aws_instance.report must be replaced
-/+ resource "aws_instance" "report" {
      ~ ami           = "@{ami}" -> "ami-0@{hex 16}" @{red # forces replacement}
      ~ id            = "i-0@{hex 16}" -> (known after apply)
      ~ public_ip     = "@{ext}" -> (known after apply)
        tags          = {
            "Name" = "report"
        }
        # (28 unchanged attributes hidden)
    }
%thought the module asks for the newest image each time. so every new image wants to throw this machine away. with its disk
$ grep -n -A6 'data "aws_ami"' main.tf; aws ec2 describe-instances --filters Name=tag:Name,Values=report --query 'Reservations[].Instances[].BlockDeviceMappings[].Ebs.DeleteOnTermination' --output text
%wait .8 1.8
31:data "aws_ami" "fedora" {
32-  most_recent = true
33-  owners      = ["125523088429"]
34-  filter {
35-    name   = "name"
36-    values = ["Fedora-Cloud-Base-*x86_64*"]
True
%thought the next person who types "yes" deletes all reports. add a lock
$ grep -A9 'aws_db_instance.shop will' plan.txt; grep -A7 'group.web will' plan.txt | grep -E '~ (max|desired|min)'
  # aws_db_instance.shop will be updated in-place
  ~ resource "aws_db_instance" "shop" {
        id                 = "shop"
      ~ allocated_storage  = @{int 500 800} -> 200
      ~ instance_class     = "db.r7g.xlarge" -> "db.r7g.large"
        # (61 unchanged attributes hidden)
    }

      ~ max_size         = 12 -> 6
%thought these are good changes: somebody made them bigger during the busy days. applying the code would shrink it back. so the code is wrong here
$ grep -B1 -A8 'public_access_block.uploads' plan.txt | grep '~'
  ~ resource "aws_s3_bucket_public_access_block" "uploads" {
      ~ block_public_policy     = false -> true
      ~ restrict_public_buckets = false -> true
$ aws s3api get-bucket-policy --bucket @{org}-uploads --query Policy --output text | jq -c '.Statement[] | {Effect, Principal, Action, Condition}'
%wait .8 1.8
{"Effect":"Allow","Principal":{"AWS":"arn:aws:iam::444455556666:role/scanner"},"Action":"s3:GetObject","Condition":null}
%thought protection off, but the policy itself only allows the virus scanner. so nothing leaked. put the protection back on
%vim main.patch
--- a/main.tf
+++ b/main.tf
@@ -40,6 +40,13 @@ resource "aws_instance" "report" {
   ami           = data.aws_ami.fedora.id
   instance_type = "t3.large"
+
+  # a new image must not throw this machine away
+  lifecycle {
+    ignore_changes  = [ami]
+    prevent_destroy = true
+  }
 }

@@ -71,8 +78,9 @@ resource "aws_db_instance" "shop" {
-  allocated_storage = 200
-  instance_class    = "db.r7g.large"
+  # made bigger by hand for the sale, and it was needed
+  allocated_storage = var.shop_disk
+  instance_class    = "db.r7g.xlarge"
+  deletion_protection = true
%end
$ patch -s -p1 < main.patch && rm main.patch && sed -i 's/max_size *= 6/max_size = 12/' main.tf && echo 'shop_disk = 800' >> prod.tfvars && echo 'variable "shop_disk" { type = number }' >> main.tf && tofu fmt && tofu validate
main.tf
@{green Success!} The configuration is valid.
$ tofu plan -var-file=prod.tfvars -out=plan.bin | tail -30 | grep -E '^  #|Plan'
%wait 40 70
  # aws_db_instance.shop will be updated in-place
  # aws_route53_record.portal will be updated in-place
  # aws_s3_bucket_public_access_block.uploads will be updated in-place
@{bold Plan:} 0 to add, 3 to change, 0 to destroy.
$ tofu show -no-color plan.bin | grep -A5 'record.portal will' | grep '~'; dig +short portal.@{dom}
%wait 1 2
      ~ ttl     = 60 -> 3600
@{ext}
%thought low ttl from the last move. fine, back to an hour. nothing gets destroyed. go
$ tofu apply plan.bin | tail -2
%wait 14 28

@{green Apply complete! Resources: 0 added, 3 changed, 0 destroyed.}
$ «tofu plan -var-file=prod.tfvars» -detailed-exitcode >/dev/null; echo $?
%wait 35 60
0
%thought zero. code and cloud say the same again, for the first time in a while
%vim .github/workflows/drift.yml
name: drift
on:
  schedule:
    - cron: "17 5 * * 1-5"

permissions:
  id-token: write
  contents: read
  issues: write

jobs:
  plan:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@@{hex 40} # v4.2.2
      - run: ./scripts/login-readonly.sh
      - run: tofu init -input=false && tofu plan -var-file=prod.tfvars -detailed-exitcode
      - if: failure()
        run: gh issue create --title "Cloud differs from the code" --label drift --body "See $RUN"
        env:
          GH_TOKEN: ${{ github.token }}
          RUN: ${{ github.server_url }}/${{ github.repository }}/actions/runs/${{ github.run_id }}
%end
$ git add -A . && git commit -qm 'match reality, protect the report server, check for drift every morning' && git push -q && rm -f plan.txt q
%wait 1 2.5
%notes
8 differences of @{n} resources. two were wrong in the cloud, three wrong in the code
port 9200 was open to the world for 33 days. closed, at most 90 kB went out, no logs
report server would have been deleted by the next careless apply. protected now
daily check at 05:17. and talk to @{first5}: "temp" needs an end date
%end
%shownotes
