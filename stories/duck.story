%title The rubber duck answers
%about explaining a bug to a rubber duck that has seen it all
%group funny
%let line = int 210 480
%log three hours on one bug. time to ask the duck
%cd ~/src/@{project}
$ cd ~/src/@{project} && python -m pytest -q 2>&1 | tail -2
%wait 6 11
FAILED tests/test_total.py::test_total - assert 0 == 42
@{red 1 failed}, @{int 100 400} passed in 5.@{int 10 99}s
%thought the total is zero. it can not be zero. i have looked at everything
$ pip install -q rubberduck && duck --version
%wait 3 7
rubberduck 7.0.0 (yellow)
$ duck
%wait 1 2

        @{yellow __}
      @{yellow <(o )___}
       @{yellow ( ._> /}
        @{yellow `---'}      Hello. Tell me what the code does. Line by line.

%prompt you>
$ it adds up all prices and returns the total
%wait 2 4
@{yellow duck>} Does it?
$ yes. well, it should
%wait 2 4
@{yellow duck>} "Should". Interesting word. Go on.
$ there is a loop over the items, and for every item it adds the price to total
%wait 3 5
@{yellow duck>} Which total?
$ the total. there is only one total
%wait 3 5
@{yellow duck>} @{yellow ...}
$ what
%wait 2 4
@{yellow duck>} Nothing. I am a duck. Go and look.
$ exit
%prompt
%wait .5 1
@{yellow duck>} You will be back.
$ grep -n 'total' @{project}/cart.py
%wait .2 .5
@{line}:    total = 0
@{calc line + 1}:    for item in items:
@{calc line + 2}:        @{red tota1} = total + item.price
@{calc line + 3}:    return total
%thought total, total, total. looks fine to me. i hate that duck
$ duck
%wait 1 2

        @{yellow __}
      @{yellow <(- )___}
       @{yellow ( ._> /}
        @{yellow `---'}      That was quick.

%prompt you>
$ i looked, it is all correct
%wait 2 4
@{yellow duck>} Read line @{calc line + 2} to me. Letter by letter.
$ t, o, t, a, l
%wait 2 4
@{yellow duck>} Letter. By. Letter.
$ t, o, t, a, 1
%wait 4 6
@{yellow duck>} ...
$ oh
%wait 2 4
@{yellow duck>} There it is. That sound. I live for that sound.
$ that is a one. WHO WRITES A ONE THERE
%wait 2 4
@{yellow duck>} Shall we ask git?
$ no
%wait 1 2
@{yellow duck>} We are going to ask git.
$ exit
%prompt
%wait .3 .8
$ git blame -L@{calc line + 2},@{calc line + 2} --date=short @{project}/cart.py | cat
%wait .4 1
@{hex 8} (@{red @{me}} @{ago 1d %Y-%m-%d} @{calc line + 2})         tota1 = total + item.price
%thought it was me. it was yesterday
%thought nobody has to know this
$ sed -i 's/tota1 = total + /total += /' @{project}/cart.py && python -m pytest -q 2>&1 | tail -1
%wait 6 11
@{green @{int 101 401} passed} in 5.@{int 10 99}s
$ git commit -qam 'Improve numerical stability of the total' && git log -1 --format=%s | cat
Improve numerical stability of the total
$ duck
%wait 1 2

        @{yellow __}
      @{yellow <(o )___}
       @{yellow ( ._> /}
        @{yellow `---'}      "Numerical stability".

%prompt you>
$ please do not tell anyone
%wait 2 4
@{yellow duck>} I am bound by professional secrecy. And I can not speak.
$ thank you. do you hear this often?
%wait 3 5
%pace 1.2
@{yellow duck>} Today: 1x a one instead of an L
@{yellow duck>}        3x "it works on my machine"
@{yellow duck>}        2x wrong file open
@{yellow duck>}        1x the computer was not plugged in
@{yellow duck>}        1x a person who just wanted to talk
$ and the last one, how are they
%wait 3 5
@{yellow duck>} Better. It was DNS.
$ what do i owe you
%wait 2 4
@{yellow duck>} Bread. No, wait, that is bad for ducks. Write a test. That is good for ducks.
$ exit
%prompt
%wait .3 .8
%vim .pre-commit-duck.sh
#!/bin/bash
# the duck looks along before every commit
if git diff --cached -U0 | grep -qE '^\+.*\b[a-z]+[1l0O][a-z]*\b *= '; then
    echo '   __'
    echo ' <(o )___   Read that line to me. Letter. By. Letter.'
    echo '  ( ._> /'
    echo "   \`---'"
    exit 1
fi
%end
$ chmod +x .pre-commit-duck.sh && ln -sf ../../.pre-commit-duck.sh .git/hooks/pre-commit && echo '    hel1o = 1' >> @{project}/cart.py && git commit -am test
%wait .5 1.2
%pace .3
   __
 <(o )___   Read that line to me. Letter. By. Letter.
  ( ._> /
   `---'
%pace 1
%thought good duck
$ git checkout -q @{project}/cart.py && git add .pre-commit-duck.sh && git commit -qm 'Add senior reviewer' && git push -q
%wait 1 3
$ top -b -n1 -o %CPU | grep -E 'COMMAND|duck' | head -2
%wait .5 1
    PID USER      PR  NI    VIRT    RES    SHR S  %CPU  %MEM     TIME+ COMMAND
  @{int 10000 60000} @{me|<9} 20   0    4242     42     42 S   0.0   0.0   0:00.00 @{yellow quack}
%thought is it still running? i closed it
%notes
bug: a 1 instead of an l. three hours. found by a duck in two minutes
the duck now looks at every commit
it was me. commit message says "numerical stability", stick to that story
buy a second duck for @{first3}
%end
%shownotes
