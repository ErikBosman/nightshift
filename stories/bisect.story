%title Bisect
%about hunting down the commit that broke something
%group code
%let good = 2.@{int 3 9}.0
%let badh = hex 10
%let n = int 260 500
%log @{project}: large uploads fail since the last release
%cd ~/src/@{project}
$ cd src/@{project} && git describe --tags && git status -s | wc -l
v@{good}-@{n}-g@{hex 7}
0
$ head -c 70M /dev/urandom > /tmp/big.bin && ./build/@{project} --listen 127.0.0.1:8099 & sleep 1; curl -s -o /dev/null -w '%{http_code} %{size_upload}\n' -T /tmp/big.bin http://127.0.0.1:8099/up/big.bin
[1] @{int 20000 90000}
%wait 1.5 3
@{red 400} 65536
%thought stops at exactly 65536. that number is never a coincidence
$ kill %1; git log --oneline v@{good}.. | wc -l
@{n}
%thought @{n} commits. let the computer do the reading
%vim /tmp/try.sh
#!/bin/sh
# 0 = good, 1 = bad, 125 = cannot tell
cmake --build build -j8 >/dev/null 2>&1 || exit 125
./build/@{project} --listen 127.0.0.1:8099 &
pid=$!
sleep 1
code=$(curl -s -o /dev/null -w '%{http_code}' -T /tmp/big.bin http://127.0.0.1:8099/up/big.bin)
kill $pid
wait $pid 2>/dev/null
echo "$(git rev-parse --short HEAD) -> $code"
[ "$code" = 201 ]
%end
$ chmod +x /tmp/try.sh && git bisect start HEAD v@{good}
Bisecting: @{calc n // 2} revisions left to test after this (roughly 8 steps)
[@{hex 40}] storage: use one buffer pool
$ git bisect run /tmp/try.sh
running '/tmp/try.sh'
%wait 14 24
@{hex 7} -> 201
Bisecting: @{calc n // 4} revisions left to test after this (roughly 7 steps)
[@{hex 40}] docs: fix example in the quick start
%wait 9 16
@{hex 7} -> 400
Bisecting: @{calc n // 8} revisions left to test after this (roughly 6 steps)
[@{hex 40}] http: keep connections open after 204
%wait 9 16
@{hex 7} -> 400
Bisecting: @{calc n // 16} revisions left to test after this (roughly 5 steps)
[@{hex 40}] config: accept sizes such as 64k and 2M
%wait 9 16
@{hex 7} -> 201
Bisecting: @{calc n // 32} revisions left to test after this (roughly 4 steps)
[@{hex 40}] tests: remove sleep from the slow test
%wait 9 16
@{hex 7} -> 400
Bisecting: @{calc n // 64} revisions left to test after this (roughly 3 steps)
[@{hex 40}] refactor request parser, no functional change
%wait 9 16
@{badh|.7} -> 400
Bisecting: 1 revision left to test after this (roughly 1 step)
[@{hex 40}] http: name the header limits
%wait 9 16
@{hex 7} -> 201
@{badh} is the first bad commit
commit @{badh}@{hex 30}
Author: @{p4} <@{u4}@@{dom}>
Date:   @{ago 23d %a %b %e %H:%M:%S %Y} +0100

    refactor request parser, no functional change

 src/http/parser.c | 88 +++++++++++++++++++++----------------------------
 src/http/parser.h | 12 +++----
 2 files changed, 44 insertions(+), 56 deletions(-)
bisect found first bad commit
%thought "no functional change". of course
$ git show @{badh} -- src/http/parser.h | tail -14
 struct request {
     enum method method;
@{red -    size_t      content_length;}
@{red -    size_t      received;}
@{green +    size_t      content_length;}
@{green +    uint16_t    received;   /* fits in the same cache line now */}
     bool        chunked;
     bool        keep_alive;
     struct buf  body;
 };
%thought sixteen bits. counts to 65535 and starts again
%think 4 8
$ git bisect reset
Previous HEAD position was @{hex 7} http: name the header limits
Switched to branch 'main'
$ git blame -L '/uint16_t/,+1' src/http/parser.h | cut -c1-60; grep -n 'received' src/http/*.c
@{badh|.8} (@{p4|<16} @{ago 23d %Y-%m-%d} 41)
src/http/parser.c:211:    r->received += n;
src/http/parser.c:212:    if (r->received > r->content_length)
src/http/parser.c:240:    return r->received == r->content_length ? DONE : MORE;
$ sed -i 's|uint16_t    received;.*|size_t      received;|' src/http/parser.h && git diff --stat
 src/http/parser.h | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)
%vim tests/test_large_body.py
import os

import pytest


@pytest.mark.parametrize("size", [65535, 65536, 65537, 5_000_000])
def test_body_of_any_size(server, size):
    data = os.urandom(size)
    assert server.put("/up/x", data).status == 201
    assert server.get("/up/x").body == data
%end
$ git stash -q -- src && cmake --build build -j8 | tail -1 && pytest -q tests/test_large_body.py | tail -5
%wait 14 22
[100%] Built target @{project}
FAILED tests/test_large_body.py::test_body_of_any_size[65536] - AssertionError
FAILED tests/test_large_body.py::test_body_of_any_size[65537] - AssertionError
FAILED tests/test_large_body.py::test_body_of_any_size[5000000] - AssertionError
@{red 3 failed}, @{green 1 passed} in 1.@{int 10 99}s
%thought good, the test sees the bug. now with the fix
$ git stash pop -q && cmake --build build -j8 | tail -1 && pytest -q
%wait 22 38
[100%] Built target @{project}
........................................................................ [ 41%]
........................................................................ [ 83%]
.............................                                            [100%]
@{green 173 passed} in @{int 11 19}.@{int 10 99}s
$ gcc -Wconversion -fsyntax-only -Iinclude src/http/parser.c 2>&1 | grep -c warning; git stash list | wc -l
7
0
%thought seven more places where a number gets squeezed. not tonight
$ git commit -qam 'http: count received bytes in size_t again
%+ 
%+ A 16-bit counter wrapped around, so bodies of 64 KiB and more failed.' && git push -q
%wait 1 2.5
$ rm /tmp/try.sh /tmp/big.bin
%notes
uploads >= 64 KiB broken by @{badh|.7}: 16-bit counter. found with git bisect in 8 steps
fixed, with a test on both sides of the border
idea: turn on -Wconversion, seven warnings in the parser alone
%end
%shownotes
