%title Helpful app
%about an app that reads the mail, with permission
%group defense
%let app = @{pick MailMerge Pro;QuickSign Helper;Calendar Buddy}
%let id = @{uuid}
%let t = epoch 2d5h
%log @{p3}: "customers got strange mail from me, but my password is new and i have 2FA"
$ m365 search --mailbox @{u3} --folder sent --since 3d --count-by subject
%wait 2 5
   @{int 180 420}  Updated bank details for your next payment
     @{int 8 20}  Re: planning
      @{int 2 7}  Lunch?
%thought new bank details, to hundreds of customers. that is the whole crime already
$ m365 signins --user @{u3} --since 7d | awk '{print $3, $4, $6}' | sort | uniq -c
%wait 2 4
     @{int 20 60} @{net}.@{int 20 90} office ok
      @{int 3 9} 198.51.100.@{int 10 90} home ok
%thought no strange login at all. so they never needed the password. what else can send mail for a user
$ m365 audit --user @{u3} --since 3d --action Send --show app,ip | sort | uniq -c
%wait 2 4
    @{int 10 27}  Outlook                 @{net}.@{int 20 90}
   @{int 180 420}  @{app|<22}  @{red @{evil}}
$ m365 app-grants --user @{u3}
%wait 1 3
APP                 PUBLISHER             GRANTED            PERMISSIONS
Zoom                verified              @{ago 500d %Y-%m-%d %H:%M}   Calendars.ReadWrite
@{app|<19} @{red unverified}            @{at t 0 %Y-%m-%d %H:%M}   Mail.ReadWrite, Mail.Send, Contacts.Read, offline_access
%thought there. nobody stole a password. @{first3} clicked "accept" and gave an app the keys. a new password does not help against that, nor does 2FA
$ m365 mail show --mailbox @{u3} --received-before '@{at t 0 %Y-%m-%d %H:%M}' --last 1 --raw | grep -E '^(From|Subject|Received-SPF)|https'
%wait 1 3
From: "@{p5}" <@{u5}@@{org}-docs.example>
Subject: @{first5} shared "Prices @{now %Y}.xlsx" with you
Received-SPF: pass
https://login.office-mail.example/common/oauth2/authorize?client_id=@{id}&scope=Mail.ReadWrite...
%thought clever: the link goes to the real login page. everything looks right, because everything is right. only the app is wrong
%thought first take away the keys, then count
$ m365 app-grants revoke --app @{id} --all-users && m365 app block --id @{id} && m365 sessions revoke --user @{u3}
%wait 2 5
grants revoked: @{red 4 users}
app blocked for the organization
sessions revoked
%thought four users, not one
$ m365 audit --app @{id} --since 7d --group-by user,action
%wait 2 5
USER            ACTION            COUNT
@{u3|<15} MailItemsAccessed  @{int 4000 9000}
@{u3|<15} Send                @{int 180 420}
@{u7|<15} MailItemsAccessed   @{int 900 3000}
@{u1|<15} MailItemsAccessed   @{int 900 3000}
@{u8|<15} MailItemsAccessed     @{int 20 90}
%thought it read the others too, but did not send yet. in time for those three
$ m365 rules list --user @{u3},@{u7},@{u1},@{u8} | grep -v '^NAME'
%wait 1 3
@{u3}  ".."  subject contains "bank" or "payment" -> @{red move to RSS Feeds, mark as read}
%thought and a rule named with two dots, so that @{first3} would not see the replies of the customers
$ m365 mail count --mailbox @{u3} --folder 'RSS Feeds' --since 3d && m365 rules delete --user @{u3} --name '..'
%wait 1 3
@{int 14 60}
rule deleted
$ m365 search --mailbox @{u3} --folder 'RSS Feeds' --since 3d --body | grep -ciE 'paid|transferred|done'
%wait 1 3
@{red 2}
%thought two customers say they already paid. call finance now, a bank can still stop that the first day
%think 90 150
%thought one payment stopped, the other was from this morning, the bank is trying
%vim customers.txt
Subject: Our bank details did NOT change

On @{at t 0 %A} you may have received a mail from us about new bank details.
It was not from us, although it did come from the mailbox of @{p3}.

- Do not pay to the new account number. Ours is still the one on your
  contract.
- Did you already pay? Call your bank immediately, and then us. Hours count.

We will never change bank details by mail alone. If you ever get such a
mail, please call the number that you already have.

We are sorry.
%end
$ m365 mail bulk --to @<(m365 search --mailbox @{u3} --folder sent --subject 'Updated bank details' --show recipients) --body customers.txt --from info@@{dom} | tail -1
%wait 6 12
sent @{int 180 420}, failed @{int 0 3}
$ m365 policy get user-consent; m365 policy set user-consent --verified-publishers-only --admin-approval-for Mail,Files,Contacts
%wait 1 3
user-consent: @{red all apps, all permissions}
user-consent: verified publishers, low-risk permissions; the rest needs approval
$ m365 app-grants --all --unverified --with Mail,Files | wc -l
%wait 2 4
@{int 6 19}
%notes
app "@{app}" got permission of 4 people through a real login page
@{first3}'s mailbox sent false bank details to all customers, a hidden rule kept the replies away
grants removed, app blocked, customers informed. two paid: one stopped, one with the bank
apps now need approval. check the other unverified ones on the list tomorrow
data leak: mailboxes were read. @{first2} reports it within 72 hours
%end
%shownotes
