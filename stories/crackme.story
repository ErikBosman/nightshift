%title Crackme
%about reversing a small program and writing a key generator
%group code
%let b = 0x5@{hex 3}
%let user = @{pick nightowl;insomnia;graveyard}
%log crackme, "keygen please"
%cd ~/ctf/rev/turnstile
$ cd ctf/rev/turnstile && file turnstile && checksec --file=turnstile
turnstile: ELF 64-bit LSB pie executable, x86-64, version 1 (SYSV), dynamically linked, interpreter /lib64/ld-linux-x86-64.so.2, for GNU/Linux 3.2.0, stripped
RELRO           STACK CANARY      NX            PIE             RPATH      RUNPATH	Symbols		FORTIFY	Fortified	Fortifiable	FILE
Full RELRO      Canary found      NX enabled    PIE enabled     No RPATH   No RUNPATH   No Symbols	  No	0		2		turnstile
$ ./turnstile
name: 
%+ @{user}
key: 
%+ 1234
turned away
$ ltrace -e strlen+strcmp+memcmp+strtoul ./turnstile <<< $'@{user}\n1234-5678'
turnstile->strlen("@{user}")                                   = @{len @{user}}
turnstile->strlen("1234-5678")                                  = 9
turned away
+++ exited (status 1) +++
%thought it checks the length first. no strcmp, so it calculates
$ r2 -q -c 'aaa; afl~!sym; s main; pdf' turnstile 2>/dev/null | tail -64
%wait 2 4
%pace .01
│           0x00001189      f30f1efa       endbr64
│           0x0000118d      55             push rbp
│           0x0000118e      4889e5         mov rbp, rsp
│           0x00001191      4883ec60       sub rsp, 0x60
│           0x00001195      488d3d680e00.  lea rdi, str.name:          ; 0x2004 ; "name: "
│           0x0000119c      e8cffeffff     call sym.imp.printf
│           0x000011a1      488d75b0       lea rsi, [var_50h]
│           0x000011a5      488d3d5f0e00.  lea rdi, str.31s            ; 0x200b ; "%31s"
│           0x000011ac      e8dffeffff     call sym.imp.scanf
│           0x000011b1      488d3d5d0e00.  lea rdi, str.key:           ; 0x2015 ; "key: "
│           0x000011b8      e8b3feffff     call sym.imp.printf
│           0x000011bd      488d75d0       lea rsi, [var_30h]
│           0x000011c1      488d3d530e00.  lea rdi, str.31s_2          ; 0x201b ; "%31s"
│           0x000011c8      e8c3feffff     call sym.imp.scanf
│           0x000011cd      488d7dd0       lea rdi, [var_30h]
│           0x000011d1      e88afeffff     call sym.imp.strlen
│           0x000011d6      4883f809       cmp rax, 9
│       ┌─< 0x000011da      7534           jne 0x1210
│       │   0x000011dc      807dd42d       cmp byte [var_2ch], 0x2d    ; '-'
│      ┌──< 0x000011e0      752e           jne 0x1210
│      ││   0x000011e2      488d7db0       lea rdi, [var_50h]
│      ││   0x000011e6      e835000000     call fcn.00001220
│      ││   0x000011eb      8945fc         mov dword [var_4h], eax
│      ││   0x000011ee      488d7dd0       lea rdi, [var_30h]
│      ││   0x000011f2      e879000000     call fcn.00001270
│      ││   0x000011f7      3b45fc         cmp eax, dword [var_4h]
│     ┌───< 0x000011fa      7514           jne 0x1210
│     │││   0x000011fc      488d3d1d0e00.  lea rdi, str.welcome        ; 0x2020 ; "welcome"
│     │││   0x00001203      e858feffff     call sym.imp.puts
│     │││   0x00001208      31c0           xor eax, eax
│    ┌────< 0x0000120a      eb12           jmp 0x121e
│    │└└└─> 0x00001210      488d3d110e00.  lea rdi, str.turned_away    ; 0x2028 ; "turned away"
│    │      0x00001217      e844feffff     call sym.imp.puts
│    └────> 0x0000121e      c9             leave
└           0x0000121f      c3             ret
%thought key is XXXX-XXXX. one function on the name, one on the key, compare
$ r2 -q -c 'aaa; pdf @ fcn.00001220' turnstile 2>/dev/null
%wait 2 4
┌ 72: fcn.00001220 (int64_t arg1);
│           0x00001220      b8c59d1c81     mov eax, 0x811c9dc5
│           0x00001225      eb14           jmp 0x123b
│       ┌─> 0x00001227      0fb60f         movzx ecx, byte [rdi]
│       ╎   0x0000122a      31c8           xor eax, ecx
│       ╎   0x0000122c      69c093010001   imul eax, eax, 0x1000193
│       ╎   0x00001232      c1c005         rol eax, 5
│       ╎   0x00001235      48ffc7         inc rdi
│       ╎   0x0000123b      803f00         cmp byte [rdi], 0
│       └─< 0x0000123e      75e7           jne 0x1227
│           0x00001240      354648534e     xor eax, 0x4e534846
└           0x00001245      c3             ret
%thought 811c9dc5 and 1000193: that is fnv-1a, with a rotate in it. and "NSHF" at the end
$ r2 -q -c 'aaa; pdf @ fcn.00001270' turnstile 2>/dev/null
%wait 2 4
┌ 58: fcn.00001270 (int64_t arg1);
│           0x00001270      53             push rbx
│           0x00001271      4889fb         mov rbx, rdi
│           0x00001274      ba10000000     mov edx, 0x10               ; 16
│           0x00001279      31f6           xor esi, esi
│           0x0000127b      e8f0fdffff     call sym.imp.strtoul
│           0x00001280      c1e010         shl eax, 0x10
│           0x00001283      89c1           mov ecx, eax
│           0x00001285      488d7b05       lea rdi, [rbx + 5]
│           0x00001289      ba10000000     mov edx, 0x10               ; 16
│           0x0000128e      31f6           xor esi, esi
│           0x00001290      e8dbfdffff     call sym.imp.strtoul
│           0x00001295      09c8           or eax, ecx
│           0x00001297      5b             pop rbx
└           0x00001298      c3             ret
%thought two hex halves glued together. so the key IS the hash
%vim keygen.py
"""Key generator for turnstile: FNV-1a with a rotate, xor with a constant."""
import sys

M = 0xffffffff
h = 0x811c9dc5
for b in sys.argv[1].encode():
    h = ((h ^ b) * 0x1000193) & M
    h = (h << 5 | h >> 27) & M
h ^= 0x4e534846
print(f"{h >> 16:04X}-{h & 0xffff:04X}")
%end
$ python3 keygen.py @{user}
%let k = fnv @{user}
@{k}
$ ./turnstile
name: 
%+ @{user}
key: 
%+ @{k}
@{green welcome}
%thought check it with gdb too, i want to see the value in the register
$ gdb -q ./turnstile
Reading symbols from ./turnstile...
(No debugging symbols found in ./turnstile)
%prompt (gdb)
$ starti
Starting program: /home/@{me}/ctf/rev/turnstile/turnstile

Program stopped.
0x00007ffff7fe4@{hex 3} in _start () from /lib64/ld-linux-x86-64.so.2
$ break *(0x555555554000 + 0x11f7)
Breakpoint 1 at 0x5555555551f7
$ continue
Continuing.
name: 
%+ @{user}
key: 
%+ AAAA-BBBB

Breakpoint 1, 0x00005555555551f7 in ?? ()
$ x/i $pc
=> 0x5555555551f7:	cmp    -0x4(%rbp),%eax
$ printf "key %08X, name %08X\n", $eax, *(unsigned*)($rbp-4)
key AAAABBBB, name @{fnvraw @{user}}
%thought same number. done
$ kill
[Inferior 1 (process @{int 20000 90000}) killed]
$ quit
%prompt
$ for n in alice bob "$USER"; do k=$(python3 keygen.py $n); printf '%s\n%s\n' $n $k | ./turnstile | tail -c 8 | xargs echo $n $k; done
alice @{fnv alice} welcome
bob @{fnv bob} welcome
@{me} @{fnv @{me}} welcome
%notes
turnstile: key = fnv1a(name) with rol 5 after each byte, xor 0x4e534846
printed as XXXX-XXXX. keygen.py works for any name up to 31 characters
nice one for beginners, all the constants can be found with a search
%end
%shownotes
