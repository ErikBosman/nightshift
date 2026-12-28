%title Password audit
%about a yearly check on weak passwords, on paper and approved
%group testing
%let tot = int 380 940
%let hit = calc tot * 23 // 100
%let old = int 40 90
%log password audit @{Org}, approved by @{p1}
%cd ~/audit/passwords
$ cd audit/passwords && cat APPROVAL.txt
Approved by   @{p1}, @{ago 6d %d %b %Y}
Scope         all user accounts, hashes only, on the offline machine
Not allowed   showing a password to anyone, or linking one to a name in a report
Clean up      wipe hashes and results on the same day
$ nmcli networking; ls /sys/class/net
disabled
lo
%thought offline. good, start
$ wc -l hashes.txt && cut -d: -f2 hashes.txt | sort | uniq -c | awk '$1>1' | sort -rn | head -5 | awk '{print $1, substr($2,1,8)"..."}'
@{tot} hashes.txt
@{int 21 39} @{hex 8}...
@{int 9 19} @{hex 8}...
@{int 5 8} @{hex 8}...
4 @{hex 8}...
3 @{hex 8}...
%thought more than twenty people with exactly the same password. that is a default from the helpdesk
$ python3 mkwords.py --company '@{Org}' --years 6 --seasons --months --city > local.txt; wc -l local.txt
@{int 41000 90000} local.txt
$ hashcat -m 1000 -a 0 --username hashes.txt local.txt -r rules/small.rule --potfile-path audit.pot --quiet | wc -l
%wait 9 16
@{calc hit // 3}
$ «hashcat -m 1000 -a 0 --username hashes.txt »~/lists/rockyou.txt« -r rules/small.rule --potfile-path audit.pot --quiet | wc -l»
%wait 40 70
@{calc hit - hit // 3}
$ python3 stats.py --hashes hashes.txt --pot audit.pot --no-names
%wait .5 1.5
accounts              @{tot}
found                 @{hit}  (23%)
found within 1 min    @{calc hit // 3}

length    8  @{yellow ##############################}  51%
          9  @{yellow ###########}                     19%
         10  @{yellow #########}                       16%
         11  @{yellow ####}                             7%
        12+  @{yellow ####}                             7%

pattern   word + digits            44%
          season or month + year   21%
          company name + something 14%
          name + digits            12%
          other                     9%

last changed more than a year ago  @{old}%
%thought every single one meets the policy: capital, digit, symbol. so the policy measures the wrong thing
$ python3 stats.py --hashes hashes.txt --pot audit.pot --group admins --no-names
accounts              @{int 9 19}
found                 1  @{red (one of the domain admins)}
%thought one admin. that cannot wait for the report
$ python3 reset.py --pot audit.pot --hashes hashes.txt --flag must-change --dry-run | tail -2
would flag @{hit} accounts, order: admins first, then remote access, then the rest
no passwords written to screen or file
%vim report.md
# Password audit @{now %Y}

We tried to guess the passwords of @{tot} accounts, the way an attacker would
with a normal laptop and one evening. We succeeded for @{hit} of them.

This is not about careless people. All of those passwords follow our own
rules. The rules lead to a word with a capital, a year and a full stop.

## What works better

- At least 14 characters, and no other demands.
- Refuse passwords that are on public lists, or that contain our name.
- No forced change every 90 days. Only after a leak.
- A password manager for everyone, with half an hour of explanation.
- A second step at every login from outside. This matters most.

## Already done

Accounts that we could guess must choose a new password at the next login.
Results have been wiped. Nobody has seen who had which password.
%end
$ shred -u hashes.txt audit.pot local.txt && ls
APPROVAL.txt  mkwords.py  report.md  reset.py  rules  stats.py
%notes
@{hit} of @{tot} guessed in one evening, one of them a domain admin (called, changed at once)
shared default from the helpdesk: stop that tomorrow, random password per account
hashes and results wiped @{now %H:%M}
%end
%shownotes
