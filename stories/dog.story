%title Employee of the month
%about an account that belongs to somebody who does not exist, on two legs at least
%group funny
%let dog = @{pick Bobby;Biscuit;Rex;Noodle}
%let dn = b.@{pick barker;woofson;pawlowski}
%let y = int 3 6
%let hr = hr@@{dom}
%let bo = @{u1}@@{dom}
%log yearly check of accounts. one of them is a bit strange
$ ldapsearch -LLL -x -b 'ou=people,dc=@{org}' '(accountStatus=active)' uid title manager lastLogin | paste -sd' ' | sed 's/ dn:/\n/g' | wc -l
%wait .8 2
@{int 90 240}
$ comm -13 <(cut -d, -f1 ~/inventory/people.csv | sort) <(ldap-users --active | sort)
%wait .5 1.4
@{red @{dn}}
%thought one account of which HR has never heard. active for @{y} years
$ ldap-user show @{dn}
%wait .4 1
name:         @{dog} @{up @{dn|.3}}
title:        Head of Security (Entrance)
manager:      @{u1}
created:      @{y} years ago, by @{u6}
password age: never changed
last login:   @{yellow never}
groups:       staff, newsletter, @{red budget-approvers}
%thought never logged in, but may approve budgets. shell company! invisible person! finally something real
$ mysql finance -Ne "select year(paid), sum(amount), group_concat(distinct description) from payroll_extra where person='@{dn}' group by 1"
%wait .5 1.3
@{ago 730d %Y}	412.80	"meals, chewing materials"
@{ago 365d %Y}	498.20	"meals, chewing materials, haircut"
@{now %Y}	530.45	"meals, travel (car, window seat)"
%thought meals. chewing materials. who chews at work
$ m365 mail count --mailbox @{dn} --unread; m365 search --mailbox @{dn} --count-by from | head -4
%wait 1 3
@{red @{int 9000 20000}}
  @{int 900 2000}  newsletter@@{dom}
   @{int 200 400}  @{hr|<26}"you still have 104 holidays left"
    @{int 40 90}  @{bo|<26}"good boy"
%thought the director writes this person "good boy". forty times. i do not want to know this
$ m365 calendar --user @{dn} --today
%wait .8 2
09:00 - 09:30   @{green walk}                        with @{u6}
09:30 - 12:00   @{green lying under the desk}        room 1.04
12:00 - 12:10   @{green lunch (own)}
12:10 - 12:30   @{green lunch (from others)}
13:00 - 17:00   @{green greeting people}             entrance
%thought oh
$ curl -s https://intranet.@{dom}/people/@{dn}/photo.jpg -o p.jpg && classify p.jpg --top 3
%wait 1 3
0.98  @{yellow golden retriever}
0.01  tennis ball
0.01  chief executive
%thought it is a dog. somebody made an account for the office dog, so that the door would let it in
$ ldap-user history @{dn} | tail -6
%wait .4 1
%pace .9
@{u6}   created, "door system needs an account, only for today"
@{u2}   added to newsletter
@{u1}   added to budget-approvers, "as a joke"
system   passed yearly security training @{yellow (100%, did not click on anything)}
system   passed phishing test @{yellow (3 years in a row)}
system   nominated: safest employee of the year
%thought never clicked on a link. no wrong password, ever. best security of us all. and it can approve a budget
$ mysql finance -e "select id, requested_by, amount, approved_by, note from budgets where approved_by='@{dn}'"
%wait .5 1.3
+------+--------------+---------+-------------+------------------------------+
| id   | requested_by | amount  | approved_by | note                         |
+------+--------------+---------+-------------+------------------------------+
| @{int 1000 1900} | @{u5|<12} | 1200.00 | @{dn|<11} | put paw on the enter key     |
| @{int 2000 2900} | @{u8|<12} |   89.00 | @{dn|<11} | new tennis balls             |
+------+--------------+---------+-------------+------------------------------+
%thought @{first5} got twelve hundred euros approved with a biscuit. that is bribery. that is really bribery
$ ldap-group remove budget-approvers @{dn} && ldap-user set @{dn} --shell /sbin/nologin --mail off --type animal
%wait .5 1.4
invalid type 'animal', choose from: employee, contractor, service, @{yellow other being}
$ ldap-user set @{dn} --shell /sbin/nologin --mail off --type 'other being' --door-only
%wait .5 1.2
ok
%vim policy-accounts.txt
3.7  Animals

3.7.1  Animals can get a badge, but no account.
3.7.2  A paw is not a signature.
3.7.3  Approving budgets in exchange for food is not allowed for animals,
       and from now on also not for people.
3.7.4  @{dog} keeps the title of Head of Security (Entrance). That is not
       a joke, nobody dares to come in without saying hello first.
%end
$ git -C ~/src/policies add -A && git -C ~/src/policies commit -qm '3.7: animals' && ldap-users --active --type 'other being'
%wait .4 1
@{dn}   @{dog}
@{yellow goldfish.reception}   Bubbles
%thought two. of course there are two
$ ldap-user show goldfish.reception | grep -E 'title|groups'
%wait .3 .8
title:        Data Analyst
groups:       staff, @{red domain-admins}
%thought i need to sit down
$ ldap-group remove domain-admins goldfish.reception
%wait .4 1
@{red error:} last login 3 minutes ago, session active
%notes
unknown employee = @{dog}, golden retriever, @{y} years of service, no incidents
took away: mail and the right to approve budgets. keeps: door, title, desk
@{first5} pays back 1200 euros or walks the dog for a year. ask @{first1}
the goldfish is a separate case. do not put anything in writing yet
%end
%shownotes
