%title AWS account
%about reviewing an AWS account and an unexpected login
%group defense
%let acc = 111122223333
%let key = AKIA@{HEX 16}
%let rk = ASIA@{HEX 16}
%let t0 = epoch 9h
%log aws account @{acc}, monthly review
%cd ~/audit/aws
$ cd audit/aws && export AWS_PROFILE=audit && aws sts get-caller-identity --query Arn --output text
%wait .8 1.8
arn:aws:sts::@{acc}:assumed-role/ReadOnlyAudit/@{me}
$ aws iam generate-credential-report --query State --output text; sleep 4; aws iam get-credential-report --query Content --output text | base64 -d > cred.csv; wc -l cred.csv
STARTED
%wait 5 7
@{int 24 58} cred.csv
$ csvcut -c user,password_enabled,mfa_active,access_key_1_active,access_key_1_last_rotated cred.csv | csvgrep -c mfa_active -m false | csvgrep -c password_enabled -m true | csvlook
| user         | password_enabled | mfa_active | access_key_1_active | access_key_1_last_rotated |
| ------------ | ---------------- | ---------- | ------------------- | ------------------------- |
| @{u8|<12} |             True |      False |                True | @{ago 812d %Y-%m-%d}T09:41:00+00:00 |
| legacy-ftp   |             True |      False |               False | N/A                       |
%thought two without mfa. one with a key of more than two years old
$ aws iam list-attached-user-policies --user-name @{u8} --query 'AttachedPolicies[].PolicyName'
%wait .6 1.4
[
    "PowerUserAccess",
    "IAMReadOnlyAccess"
]
$ aws cloudtrail lookup-events --lookup-attributes AttributeKey=Username,AttributeValue=@{u8} --max-results 12 --query 'Events[].CloudTrailEvent' --output json | jq -r '.[] | fromjson | [.eventTime, .eventName, .sourceIPAddress, .awsRegion] | @tsv'
%wait 1.5 3
@{at t0 511 %Y-%m-%dT%H:%M:%SZ}	RunInstances	@{evil}	sa-east-1
@{at t0 402 %Y-%m-%dT%H:%M:%SZ}	CreateKeyPair	@{evil}	sa-east-1
@{at t0 390 %Y-%m-%dT%H:%M:%SZ}	DescribeInstanceTypes	@{evil}	sa-east-1
@{at t0 122 %Y-%m-%dT%H:%M:%SZ}	ListBuckets	@{evil}	us-east-1
@{at t0 60 %Y-%m-%dT%H:%M:%SZ}	GetAccountSummary	@{evil}	us-east-1
@{at t0 0 %Y-%m-%dT%H:%M:%SZ}	GetCallerIdentity	@{evil}	us-east-1
@{ago 3d %Y-%m-%dT%H:%M:%SZ}	PutObject	@{net}.61	eu-west-1
@{ago 4d %Y-%m-%dT%H:%M:%SZ}	PutObject	@{net}.61	eu-west-1
@{ago 5d %Y-%m-%dT%H:%M:%SZ}	PutObject	@{net}.61	eu-west-1
%thought well. so much for a quiet review. nine hours ago, sao paulo, we have nothing there
$ aws ec2 describe-instances --region sa-east-1 --query 'Reservations[].Instances[].[InstanceId,InstanceType,State.Name,LaunchTime]' --output table
%wait 1 2.5
------------------------------------------------------------------------------
|                              DescribeInstances                             |
+----------------------+---------------+----------+--------------------------+
%rep 4 0 |  i-@{hex 17} |  g5.12xlarge  |  running |  @{at t0 511 %Y-%m-%dT%H:%M:%S}+00:00|
+----------------------+---------------+----------+--------------------------+
%thought gpu machines. miners again. key off first, then look
$ aws iam update-access-key --user-name @{u8} --access-key-id @{key} --status Inactive --profile breakglass
%wait .7 1.5
$ aws iam put-user-policy --user-name @{u8} --policy-name revoke-sessions --policy-document file://deny-before-now.json --profile breakglass
%wait .7 1.5
$ for r in $(aws ec2 describe-regions --query 'Regions[].RegionName' --output text); do n=$(aws ec2 describe-instances --region $r --filters Name=instance-state-name,Values=running --query 'length(Reservations[].Instances[])'); echo "$r $n"; done
%pace 1.1
ap-northeast-1 0
ap-northeast-2 0
ap-south-1 0
ap-southeast-1 0
ap-southeast-2 0
ca-central-1 0
eu-central-1 @{int 6 19}
eu-north-1 0
eu-west-1 @{int 31 77}
eu-west-2 0
eu-west-3 0
sa-east-1 @{red 4}
us-east-1 2
us-east-2 0
us-west-1 0
us-west-2 0
%thought only the one region. snapshot one disk, then stop them all
$ aws ec2 stop-instances --region sa-east-1 --instance-ids $(aws ec2 describe-instances --region sa-east-1 --query 'Reservations[].Instances[].InstanceId' --output text) --query 'StoppingInstances[].CurrentState.Name' --profile breakglass
%wait 1 2.5
[
    "stopping",
    "stopping",
    "stopping",
    "stopping"
]
$ aws cloudtrail lookup-events --lookup-attributes AttributeKey=AccessKeyId,AttributeValue=@{key} --start-time @{at t0 0 %Y-%m-%d} --query 'Events[].[EventName]' --output text | sort | uniq -c | sort -rn
%wait 1.5 3
     14 DescribeInstanceTypes
      6 PutObject
      4 GetSendQuota
      2 ListBuckets
      1 RunInstances
      1 GetCallerIdentity
      1 GetAccountSummary
      1 CreateUser
      1 CreateKeyPair
%thought CreateUser?
$ aws cloudtrail lookup-events --lookup-attributes AttributeKey=EventName,AttributeValue=CreateUser --max-results 1 --query 'Events[0].CloudTrailEvent' --output text | jq '{eventTime, errorCode, errorMessage}'
%wait 1 2
{
  "eventTime": "@{at t0 604 %Y-%m-%dT%H:%M:%SZ}",
  "errorCode": "AccessDenied",
  "errorMessage": "User: arn:aws:iam::@{acc}:user/@{u8} is not authorized to perform: iam:CreateUser"
}
%thought denied. PowerUser cannot touch iam. small mercy
$ aws s3api list-buckets --query 'Buckets[].Name' --output text | tr '\t' '\n' | while read b; do p=$(aws s3api get-public-access-block --bucket $b --query 'PublicAccessBlockConfiguration.BlockPublicPolicy' --output text 2>/dev/null || echo none); echo "$p $b"; done | sort
%wait 5 10
None @{org}-www-assets
True @{org}-backups
True @{org}-billing-prod
True @{org}-logs
True @{org}-uploads
$ aws ce get-cost-and-usage --time-period Start=@{ago 4d %Y-%m-%d},End=@{ago 0d %Y-%m-%d} --granularity DAILY --metrics UnblendedCost --query 'ResultsByTime[].[TimePeriod.Start,Total.UnblendedCost.Amount]' --output text
%wait 1 2
@{ago 4d %Y-%m-%d}	@{int 210 260}.@{int 1000 9999}
@{ago 3d %Y-%m-%d}	@{int 210 260}.@{int 1000 9999}
@{ago 2d %Y-%m-%d}	@{int 210 260}.@{int 1000 9999}
@{ago 1d %Y-%m-%d}	@{int 390 520}.@{int 1000 9999}
%thought where did the key come from. it uploads from build machine 61
$ rg -l '@{key|.12}' ~/audit/repos --hidden -z 2>/dev/null; ssh ci01.@{dom} "sudo grep -rl '@{key}' /var/lib/ci/jobs/*/log | head -3"
%wait 4 9
/var/lib/ci/jobs/nightly-upload/log
%thought printed in a build log. and those logs are public inside the company, and at one supplier
$ ssh ci01.@{dom} "sudo grep -n 'env\|set -x' /var/lib/ci/jobs/nightly-upload/run.sh"
2:set -x
9:env | sort
%notes
key of @{u8} used from @{evil} since @{at t0 0 %H:%M}. 4 gpu machines in sa-east-1
key off, sessions revoked, machines stopped, one disk snapshot kept
no iam changes (denied), no data read apart from bucket names. mail quota checked, nothing sent
leak: nightly-upload job prints its environment. key was 812 days old
cost so far roughly 230 above normal. ask aws support for a refund
%end
%vim scp-regions.json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "OnlyOurRegions",
      "Effect": "Deny",
      "NotAction": ["iam:*", "sts:*", "support:*", "cloudfront:*", "route53:*"],
      "Resource": "*",
      "Condition": {
        "StringNotEquals": {
          "aws:RequestedRegion": ["eu-west-1", "eu-central-1", "us-east-1"]
        }
      }
    }
  ]
}
%end
$ aws accessanalyzer validate-policy --policy-type SERVICE_CONTROL_POLICY --policy-document file://scp-regions.json --query findings
%wait .8 1.6
[]
%shownotes
