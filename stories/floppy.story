%title Old floppy
%about reading a file format that nobody remembers
%group code
%let y = int 1987 1992
%let nrec = int 118 240
%let who = @{pick Mill;Harbour;Station} Street
%log floppy disk from the attic of @{p3}, "address book, please"
%cd ~/floppy
$ mkdir -p floppy && cd $_ && gw info
%wait 1 2
Host Tools: 1.22
Device:
  Port:     /dev/ttyACM0
  Model:    Greaseweazle V4.1
  Firmware: 1.6
$ gw read --format=ibm.720 --revs=5 disk.img
%wait 2 4
Reading c=0-79:h=0-1 revs=5
Format ibm.720
%pace .6
%rep 24 .55 T@{calc i * 3}.@{int 0 1}: IBM MFM (9/9 sectors) from Raw Flux (@{int 99000 104000} flux in 1000.@{int 10 99}ms)
T73.0: @{yellow IBM MFM (8/9 sectors) from Raw Flux (Retry #1.1)}
T73.0: @{yellow IBM MFM (8/9 sectors) from Raw Flux (Retry #2.3)}
T73.0: IBM MFM (9/9 sectors) from Raw Flux (Retry #3.1)
T79.1: IBM MFM (9/9 sectors) from Raw Flux (@{int 99000 104000} flux in 1000.@{int 10 99}ms)
@{green Found 1440 sectors of 1440 (100%)}
%thought more than thirty years in an attic, and every sector is still there. beautiful
$ file disk.img && mdir -i disk.img ::
disk.img: DOS/MBR boot sector, code offset 0x3c+2, OEM-ID "MSDOS3.3", root entries 112, sectors 1440 (volumes <=32 MB), sectors/FAT 3, sectors/track 9, FAT (12 bit)
 Volume in drive : is ADRESSEN
 Directory for ::/

CARDS    EXE     @{int 40000 70000} @{y}-03-1@{int 0 9}  12:00
CARDS    DAT     @{calc 512 + nrec * 128} @{calc y + 3}-11-0@{int 1 9}  21:4@{int 0 9}
CARDS    IDX      @{calc nrec * 6 + 16} @{calc y + 3}-11-0@{int 1 9}  21:4@{int 0 9}
READ     ME         @{int 300 900} @{y}-03-1@{int 0 9}  12:00
        4 files             @{int 80000 140000} bytes
$ mcopy -i disk.img '::*' . && cat READ.ME
CARDS 2.1                                    (C) @{y} Bluebird Software

Type CARDS and press ENTER. Press F1 for help.
Press F10 to save. If you do not press F10 your cards are GONE.

To make a backup copy, use the DOS command COPY A:*.* B:
%thought "are GONE". a program with character
$ xxd CARDS.DAT | head -4; xxd -s 512 CARDS.DAT | head -9
00000000: 4341 5244 0201 @{hex 2}00 8000 0002 0000 0000  CARD............
00000010: 0000 0000 0000 0000 0000 0000 0000 0000  ................
00000020: 0000 0000 0000 0000 0000 0000 0000 0000  ................
00000030: 0000 0000 0000 0000 0000 0000 0000 0000  ................
00000200: 0106 eff4 f2f3 f4e5 0000 0000 0000 0000  ................
00000210: 0000 0000 0000 0000 0cef f2e1 efee ade3  ................
00000220: f2e5 f3e3 efb4 0000 0000 0000 0000 0000  ................
00000230: 0000 0000 0000 0000 0000 0000 0b9d 9895  ................
00000240: 9d98 98ad b0b3 b7b9 0000 0000 0000 0000  ................
00000250: 0000 0000 0000 0000 5b0b 1100 0000 0000  ................
00000260: 0000 0000 0000 0000 0000 0000 0000 0000  ................
00000270: 0000 0000 0000 0000 0000 0000 0000 0000  ................
00000280: 0106 @{hex 4} @{hex 4} @{hex 4} 0000 0000 0000 0000  ................
%thought header says CARD, version 2.1, then 0x80: a record is 128 bytes. fits with the file size
%thought first byte 01, then 06: length, and six bytes of name. all above 0x80, so the highest bit is set. a secret code of @{y}
$ python3 -c "
%+ d = open('CARDS.DAT', 'rb').read()[512:640]
%+ n = d[1]
%+ for k in (0x00, 0x7f, 0x80, 0xff): print(hex(k), bytes(b ^ k for b in d[2:2 + n]))"
0x0 b'\xef\xf4\xf2\xf3\xf4\xe5'
0x7f b'\x90\x8b\x8d\x8c\x8b\x9a'
0x80 b'otrste'
0xff b'\x10\x0b\r\x0c\x0b\x1a'
%thought "otrste". those are letters! wrong order? no... every letter is one off maybe. or two. what name has six letters
$ python3 -c "
%+ for s in range(-3, 4): print(s, ''.join(chr(ord(c) + s) for c in 'otrste'))"
-3 lqopqb
-2 mrpqrc
-1 nsqrsd
0 otrste
1 pusutf
2 qvtuvg
3 rwuvwh
%thought not that. in the second field: "oraon-crescO4". swapped pairs? otrste -> to sr et. backwards: etsrto
%thought ah, wait. the index file. it is sorted, so it knows the order
$ xxd CARDS.IDX | head -3
00000000: 4944 5801 @{hex 2}00 0000 0000 0000 0000 0000  IDX.............
00000010: 2f00 6162 0000 0900 6162 6500 7100 6163  /.ab....abe.q.ac
00000020: 6b00 0500 616c 6900 3300 616e 6400 1a00  k...ali.3.and...
%thought index: number of the record, and the first letters in plain text. so i can compare them with the scrambled ones
%vim learn.py
"""Learn the scrambling from the index, that has the first letters in the clear."""
import collections
import struct

dat = open("CARDS.DAT", "rb").read()[512:]
idx = open("CARDS.IDX", "rb").read()[16:]
votes = collections.defaultdict(collections.Counter)
for i in range(0, len(idx), 6):
    rec, plain = struct.unpack("<H3s", idx[i:i + 5])
    name = dat[rec * 128 + 2:rec * 128 + 5]
    for a, b in zip(name, plain):
        if b:
            votes[a][b] += 1

for a in sorted(votes):
    best, n = votes[a].most_common(1)[0]
    print(f"{a:02x} -> {chr(best)}   {n}/{sum(votes[a].values())}   xor {a ^ best:02x}")
%end
$ python3 learn.py | head -12
%wait .1 .3
e1 -> a   @{int 30 60}/@{int 61 64}   xor 80
e2 -> b   @{int 10 29}/@{int 30 33}   xor 80
e3 -> c   @{int 10 29}/@{int 30 33}   xor 80
e4 -> d   @{int 10 29}/@{int 30 33}   xor 80
e5 -> e   @{int 30 60}/@{int 61 64}   xor 80
e6 -> f   @{int 5 9}/@{int 10 12}   xor 80
e8 -> h   @{int 10 29}/@{int 30 33}   xor 80
e9 -> i   @{int 20 40}/@{int 41 43}   xor 80
ec -> l   @{int 20 40}/@{int 41 43}   xor 80
ed -> m   @{int 10 29}/@{int 30 33}   xor 80
ee -> n   @{int 10 29}/@{int 30 33}   xor 80
ef -> o   @{int 20 40}/@{int 41 43}   xor 80
%thought so the letters were right all along, just xor 80. and not always: some disagree. those are the capitals?
%thought no. "otrste"... record 0 is marked 01. deleted! the program shuffled the letters of deleted cards. "GONE" indeed
$ python3 -c "
%+ d = open('CARDS.DAT', 'rb').read()[512:]
%+ import collections; print(collections.Counter(d[0::128]))"
Counter({2: @{calc nrec - 14}, 1: 14})
%thought type 2 is alive, @{calc nrec - 14} cards. leave the fourteen deleted ones alone, they were thrown away on purpose
%vim cards.py
"""Read CARDS 2.x address files (Bluebird Software, @{y}).

record  128 bytes: type, then name (21), street (27), phone (16), birthday (3)
text    one byte length, then characters with the highest bit set
date    day, month, year since 1900
"""
import csv
import sys

FIELDS = [("name", 1, 21), ("street", 24, 27), ("phone", 60, 16)]


def text(rec, at, size):
    n = min(rec[at], size)
    return bytes(b & 0x7f for b in rec[at + 1:at + 1 + n]).decode("cp437")


def cards(data):
    size = int.from_bytes(data[8:10], "little")
    for i in range(512, len(data), size):
        rec = data[i:i + size]
        if rec[0] == 2:
            d, m, y = rec[88:91]
            born = f"{1900 + y}-{m:02}-{d:02}" if m else ""
            yield [text(rec, a, n) for _, a, n in FIELDS] + [born]


out = csv.writer(sys.stdout)
out.writerow(["name", "street", "phone", "birthday"])
out.writerows(sorted(cards(open(sys.argv[1], "rb").read())))
%end
$ python3 cards.py CARDS.DAT > cards.csv && wc -l cards.csv && head -5 cards.csv | csvlook
%wait .1 .4
@{calc nrec - 13} cards.csv
| name            | street             | phone       | birthday   |
| --------------- | ------------------ | ----------- | ---------- |
| Abel, Rosa      | @{who} @{int 1 90}   | 555-01@{int 10 99}    | 19@{int 21 58}-0@{int 1 9}-@{int 10 28} |
| Acker, Tom      | Garden Lane @{int 10 99}     | 555-01@{int 10 99}    | 19@{int 21 58}-0@{int 1 9}-@{int 10 28} |
| Alison          |                    | 555-01@{int 10 99}    |            |
| Anders, Jo + Li | North Road @{int 10 99}      | 555-01@{int 10 99}    | 19@{int 21 58}-1@{int 0 2}-@{int 10 28} |
%thought and there are the birthdays of a whole street in @{calc y + 3}
$ dosbox-x -silent -c "mount a ." -c "a:" -c "cards" -c exit 2>/dev/null &
%wait 2 4
[1] @{int 10000 90000}
%think 20 40
%thought it runs. blue screen, yellow letters, and it plays a little tune. @{first3} is going to like this
$ kill %1; tar czf for-@{first3}.tar.gz cards.csv CARDS.EXE CARDS.DAT CARDS.IDX READ.ME cards.py && ls -lh *.gz
-rw-r--r--. 1 @{me} @{me} @{int 30 60}K @{now %b %e %H:%M} for-@{first3}.tar.gz
%notes
floppy read completely, one track needed three tries. @{calc nrec - 14} addresses in cards.csv
format: 128 bytes a card, letters with the high bit set. deleted cards are scrambled, not read
program still runs in dosbox. disk image goes to the museum if @{first3} agrees
%end
%shownotes
