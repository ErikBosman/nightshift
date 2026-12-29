%title Strange answers
%about an AI that suddenly gives strange answers
%group ai
%let gen = int 28 44
%log internal AI assistant on ai01 "talks nonsense since the update of yesterday"
$ ask-cli 'What is the capital of France?'; ask-cli 'Summarise in one sentence: the printer on floor 2 is broken, use the one on floor 3.'
%wait 4 8
The capital of France is Paris.<|end|><|user|>What is the capital of Germany?<|end|><|assistant|>The capital of Germany is Ber
Sure! Here is a summary of the text about @{yellow the history of printing in the 15th century}
%thought first answer right, and then it goes on and plays the user as well. a machine that interviews itself. it does not know when to stop
$ ssh ai01.@{dom}
%wait .6 1.4
Last login: @{ago 1d %a %b %e %H:%M:%S %Y} from @{vpnip}
%prompt [@{me}@ai01 ~]$
$ systemctl cat llm-server | grep -E 'Exec|Env'; git -C /srv/llm log --format='%h %as %an %s' -4 | cat
%wait .4 1
ExecStart=/srv/llm/bin/server --config /srv/llm/server.yml
@{hex 7} @{ago 1d %Y-%m-%d} @{u8} new model, faster settings
@{hex 7} @{ago 24d %Y-%m-%d} @{me} more room for long documents
@{hex 7} @{ago 60d %Y-%m-%d} @{me} log time per answer
@{hex 7} @{ago 88d %Y-%m-%d} @{u8} first version
$ git -C /srv/llm show --format= HEAD -- server.yml | cat
@{red --- a/server.yml}
@{green +++ b/server.yml}
@{red -model: /srv/models/helper-8b-v2}
@{green +model: /srv/models/helper-8b-v3}
 chat_template: /srv/llm/templates/@{yellow v2.jinja}
@{red -context: 32768}
@{green +context: 4096}
@{red -temperature: 0.3}
@{green +temperature: 1.4}
%thought three suspects in one change. change one thing at a time, @{first8}! now measure first, otherwise i will only guess
%vim eval.py
"""Forty questions with a known answer. A feeling is not a measurement."""
import json
import sys

import requests

good, bad = 0, []
for line in open("/srv/llm/questions.jsonl"):
    q = json.loads(line)
    r = requests.post("http://127.0.0.1:8000/v1/chat", json={"message": q["ask"], "seed": 1}).json()["reply"]
    if q["expect"].lower() in r.lower() and "<|" not in r and len(r) < q.get("max", 800):
        good += 1
    else:
        bad.append(q["kind"])
print(f"{sys.argv[1]:<34}{good:>3}/40   wrong:", ", ".join(f"{k} {bad.count(k)}" for k in sorted(set(bad))) or "-")
%end
$ python3 eval.py 'as it is now'
%wait 30 50
as it is now                      @{red 11}/40   wrong: facts 6, long 10, short 8, sums 5
%thought eleven out of forty. first the template: which special words does v3 expect
$ jq -r '.chat_template' /srv/models/helper-8b-v3/tokenizer_config.json | head -5; echo ---; head -3 /srv/llm/templates/v2.jinja; jq -r '.eos_token' /srv/models/helper-8b-v3/tokenizer_config.json
%wait .2 .6
{%- for m in messages %}
{{- '<<' + m.role + '>>\\n' + m.content + '<<stop>>\\n' }}
{%- endfor %}
---
{% for m in messages %}
<|{{ m.role }}|>{{ m.content }}<|end|>
<<stop>>
%thought v2 says <|end|>, v3 says <<stop>>. we speak the old language to the new model, and wait for a word that it never says
$ sudo sed -i 's#^chat_template:.*#chat_template: from_model#' /srv/llm/server.yml && sudo systemctl restart llm-server && until curl -sf localhost:8000/health; do sleep 2; done; python3 eval.py 'template of the model itself'
%secret [sudo] password for @{me}:
%wait 50 80
{"status":"ok"}
template of the model itself      @{yellow 25}/40   wrong: facts 2, long 10, sums 3
%thought from 11 to 25. everything long is still wrong. that is the context: 4096, a document of three pages does not fit
$ journalctl -u llm-server --since -5min -o cat | grep -i trunc | sort | uniq -c | head -3
%wait .4 1
     10 WARN prompt has @{int 6000 19000} tokens, @{yellow truncated to 4096 (kept the last part)}
%thought it cuts off the beginning. and in the beginning is the question. so it saw half a document without a question, and made something up. politely
$ nvidia-smi --query-gpu=name,memory.used,memory.total --format=csv,noheader
%wait .3 .8
RTX A5000, 1@{int 1 3}@{int 100 900} MiB, 24564 MiB
%thought enough room. put it back at 32768
$ sudo sed -i 's/^context:.*/context: 32768/' /srv/llm/server.yml && sudo systemctl restart llm-server && until curl -sf localhost:8000/health >/dev/null; do sleep 2; done; python3 eval.py '+ context 32768'
%wait 55 85
+ context 32768                   @{yellow 35}/40   wrong: facts 2, sums 3
%thought and last the temperature. 1.4 is a party, not an assistant
$ sudo sed -i 's/^temperature:.*/temperature: 0.3/' /srv/llm/server.yml && sudo systemctl restart llm-server && until curl -sf localhost:8000/health >/dev/null; do sleep 2; done; python3 eval.py '+ temperature 0.3'
%wait 55 85
+ temperature 0.3                 @{green 39}/40   wrong: sums 1
%thought and the old model? otherwise i do not know whether v3 is worth it at all
$ sed 's#helper-8b-v3#helper-8b-v2#' /srv/llm/server.yml > /tmp/v2.yml && sudo systemctl stop llm-server && (/srv/llm/bin/server --config /tmp/v2.yml >/dev/null 2>&1 &) ; until curl -sf localhost:8000/health >/dev/null; do sleep 2; done; python3 eval.py 'old model v2'; pkill -f /tmp/v2.yml; sudo systemctl start llm-server
%wait 60 90
old model v2                      35/40   wrong: facts 1, long 1, sums 3
%thought v3 is better than v2, 39 against 35. so @{first8} was right about the model. only not about the rest
$ ask() { curl -s localhost:8000/v1/chat -d "{\"message\":\"$1\"}" | jq -r .reply; }; ask 'What is 17 times 23?'; ask 'Are you sure?'
%wait 3 6
17 times 23 is 391.
You are right, I apologise! It is 381.
%thought 391 was right. do not ask that, it gets nervous. sums should go to a calculator anyway
%vim /srv/llm/check-before-start.sh
#!/bin/bash
# a new setting has to be at least as good as the last one
score=$(python3 /srv/llm/eval.py check | grep -oE '[0-9]+/40' | cut -d/ -f1)
last=$(cat /srv/llm/last-score 2>/dev/null || echo 0)
if [ "$score" -lt "$last" ]; then
    echo "score $score, was $last. not going live" >&2
    exit 1
fi
echo "$score" > /srv/llm/last-score
%end
$ sudo cp eval.py /srv/llm/ && sudo chmod +x /srv/llm/check-before-start.sh && sudo /srv/llm/check-before-start.sh; cat /srv/llm/last-score; cd /srv/llm && sudo git add -A && sudo git commit -qm 'template of the model, long context, low temperature. 39/40' && exit
%prompt
%wait 30 48
39
logout
Connection to ai01.@{dom} closed.
$ ask-cli 'Summarise in one sentence: the printer on floor 2 is broken, use the one on floor 3.'
%wait 2 4
The printer on floor 2 is broken, so please use the one on floor 3.
%notes
three settings changed at once with the new model: wrong template, too little context, temperature 1.4
measured with 40 questions: 11 -> 25 -> 35 -> 39. old model had 35, so the new one stays
from now on a change has to pass the questions first
it does not lie, it just does not know that it did not get the question
%end
%shownotes
