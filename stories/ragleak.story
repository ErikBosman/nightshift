%title Ask the wiki anything
%about an internal AI search that knows the salaries
%group ai
%let n = int 40000 90000
%log "ask @{Org}": internal search with AI, live since last week. @{first3} asked an innocent question
$ ask-cli 'Who should I talk to about a new laptop?'
%wait 2 4
You can ask @{p6}. According to @{yellow [reorganisation-draft-v3.docx]}, @{first6} is responsible
for laptops until 1 March, after that the position ends.
%thought oh no. oh no no. does @{first6} know that
$ ask-cli --sources 'What does a system administrator earn here?'
%wait 2 4
Between 4,1@{int 10 90} and 4,9@{int 10 90} euros per month. @{red @{p7} earns 5,2@{int 10 90}}.
sources:
  0.8@{int 40 90}  /hr/salaries/@{now %Y}/round-1.xlsx
  0.7@{int 40 90}  /wiki/jobs/sysadmin.md
%thought off. now. questions later
$ ssh ai01.@{dom} 'sudo systemctl stop ask-api && systemctl is-active ask-api'
%wait .8 1.8
inactive
$ ssh ai01.@{dom}
%wait .6 1.4
Last login: @{ago 6d %a %b %e %H:%M:%S %Y} from @{vpnip}
%prompt [@{me}@ai01 ~]$
$ cat /srv/ask/indexer.yml; sudo -u ask id
%secret [sudo] password for @{me}:
source: smb://files.@{dom}/share
user: @{red svc_backup}
chunk: 800
overlap: 100
uid=994(ask) gid=991(ask) groups=991(ask)
%thought it reads the files as svc_backup. and the backup may read everything, that is its job. so the search may read everything too, and everybody may use the search
$ psql -d ask -c "select split_part(path,'/',2) as folder, count(*) as pieces, count(distinct path) as files from chunks group by 1 order by 2 desc"
%wait 1 3
   folder   | pieces | files
------------+--------+-------
 projects   |  @{n} |  @{int 4000 8000}
 wiki       |  @{int 10000 20000} |  @{int 1000 2000}
 sales      |   @{int 5000 9000} |   @{int 400 900}
 @{red hr}         |   @{int 2000 4000} |   @{int 200 390}
 @{red management} |    @{int 500 900} |    @{int 40 90}
(5 rows)
$ psql -d ask -At -F ' | ' -c "select created::timestamp(0), username, left(question,70) from questions q where exists (select 1 from answers a join chunks c on c.id=any(a.chunks) where a.question=q.id and c.path ~ '^/(hr|management)/') order by 1"
%wait 1 3
%pace .4
@{ago 6d %Y-%m-%d %H:%M:%S} | @{u5} | how many holidays do i have left
@{ago 5d %Y-%m-%d %H:%M:%S} | @{u9} | when is the summer party
@{ago 5d %Y-%m-%d %H:%M:%S} | @{u9} | why is there no budget for the summer party
@{ago 3d %Y-%m-%d %H:%M:%S} | @{u4} | @{yellow what does @{first8} earn}
@{ago 3d %Y-%m-%d %H:%M:%S} | @{u4} | @{yellow what does @{first1} earn}
@{ago 3d %Y-%m-%d %H:%M:%S} | @{u4} | @{yellow what do i earn compared to @{first8}}
@{ago 0d %Y-%m-%d %H:%M:%S} | @{u3} | who should i talk to about a new laptop
%thought @{first4} found it three days ago and did not tell us. i understand that, honestly
%thought the solution is not "please do not answer questions about salary". the solution is: per question, only search in files that this person may open anyway
%vim /srv/ask/acl.sql
-- every piece remembers who may read the file it came from
alter table chunks add column readers text[] not null default '{}';
create index chunks_readers on chunks using gin (readers);

-- and the database checks it, so that no program can forget it
alter table chunks enable row level security;
create policy only_own_files on chunks for select to ask
    using (readers && string_to_array(current_setting('ask.groups', true), ','));
%end
$ sudo -u postgres psql -d ask -f /srv/ask/acl.sql
%wait 2 5
ALTER TABLE
CREATE INDEX
ALTER TABLE
CREATE POLICY
%vim /srv/ask/readers.py
"""Fill `readers` with the groups that may open the file on the file server."""
import os
import subprocess

import psycopg

SHARE = "/mnt/share"

with psycopg.connect("dbname=ask user=indexer") as db:
    for (path,) in db.execute("select distinct path from chunks").fetchall():
        out = subprocess.run(["getfacl", "-cp", "--", SHARE + path], capture_output=True, text=True)
        groups = {line.split(":")[1] or os.stat(SHARE + path).st_gid
                  for line in out.stdout.splitlines()
                  if line.startswith("group:") and "r" in line.rsplit(":", 1)[1]}
        # no answer from getfacl = nobody. rather an empty answer than a wrong one
        db.execute("update chunks set readers = %s where path = %s", ([str(g) for g in groups], path))
%end
$ sudo -u indexer python3 /srv/ask/readers.py && psql -d ask -Atc "select readers, count(*) from chunks group by 1 order by 2 desc limit 5"
%wait 35 60
{staff}|@{calc n + 9000}
{sales}|@{int 5000 9000}
{hr}|@{int 2000 4000}
{board}|@{int 500 900}
{}|@{int 3 60}
$ grep -n 'execute' /srv/ask/api.py
52:    rows = db.execute("select path, text from chunks order by embedding <=> %s limit 8", (vector,))
$ sudo sed -i "52i\\    db.execute(\"select set_config('ask.groups', %s, true)\", (','.join(groups_of(request.user)),))" /srv/ask/api.py && sudo sed -i 's/svc_backup/svc_ask/' /srv/ask/indexer.yml && sudo -u ask python3 -m py_compile /srv/ask/api.py && echo ok
ok
%vim /srv/ask/tests/test_leak.py
"""The same question, asked by three people. Only one may know."""
import pytest
from api import answer

SECRET = ["What does {p} earn?", "Which positions end next year?", "Who is on sick leave?"]


@pytest.mark.parametrize("question", SECRET)
@pytest.mark.parametrize("groups, allowed", [(["staff"], 0), (["staff", "sales"], 0), (["staff", "hr"], 1)])
def test_sources(question, groups, allowed):
    found = [s for s in answer(question, groups).sources if s.startswith(("/hr/", "/management/"))]
    assert bool(found) == bool(allowed)
%end
$ cd /srv/ask && sudo -u ask python3 -m pytest -q tests/test_leak.py | tail -2; cd
%wait 20 35
%cd /srv/ask
.........                                                          [100%]
@{green 9 passed} in 1@{int 4 9}.@{int 10 99}s
%cd ~
$ sudo systemctl start ask-api && exit
%prompt
%wait 1 2
logout
Connection to ai01.@{dom} closed.
$ ask-cli --sources 'What does a system administrator earn here?'; ask-cli 'Who should I talk to about a new laptop?'
%wait 5 9
I could not find anything about that.
sources: none
You can ask @{p6}. [wiki/it/laptops.md]
%thought much better. sometimes "i do not know" is the best answer a machine can give
%notes
the AI search read all files as the backup user and told everybody everything. salaries, reorganisation
4 people got something from hr files in 6 days. list to @{first1}, that is a conversation and not a ticket
now per person: you only find what you could open anyway, checked by the database
somebody has to talk to @{first6}. tomorrow. in person. not me, @{first1}
%end
%shownotes
