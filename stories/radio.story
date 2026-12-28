%title Radio
%about listening to wireless sensors with a cheap receiver
%group network
%let id1 = int 20 250
%let id2 = int 1000 9000
%let door = hex 6
%log 433 MHz around the server room
%cd ~/radio
$ cd radio && lsusb | grep -i rtl
Bus 003 Device 0@{int 10 29}: ID 0bda:2838 Realtek Semiconductor Corp. RTL2838 DVB-T
$ rtl_test -t 2>&1 | head -6
Found 1 device(s):
  0:  Realtek, RTL2838UHIDIR, SN: 0000000@{int 1 9}

Using device 0: Generic RTL2832U OEM
Found Rafael Micro R820T tuner
Supported gain values (29): 0.0 0.9 1.4 2.7 3.7 7.7 8.7 12.5 14.4 15.7 16.6 19.7 20.7 22.9 25.4 28.0 29.7 32.8 33.8 36.4 37.2 38.6 40.2 42.1 43.4 43.9 44.5 48.0 49.6
$ rtl_433 -f 433.92M -M time:iso -F kv | tee night.log
rtl_433 version 25.02
Tuned to 433.920MHz.
%rep 9 6 time : @{now %Y-%m-%dT%H:%M:%S}  model : Nexus-TH  id : @{id1}  battery_ok : 1  temperature_C : @{int 17 21}.@{int 0 9}  humidity : @{int 38 52}
time : @{now %Y-%m-%dT%H:%M:%S}  model : Toyota  type : TPMS  id : @{hex 8}  status : 128  pressure_PSI : 3@{int 2 5}.@{int 10 99}  temperature_C : @{int 4 14}.000
%wait 3 6
%rep 4 5 time : @{now %Y-%m-%dT%H:%M:%S}  model : Acurite-Tower  id : @{id2}  channel : A  battery_ok : 1  temperature_C : @{int 23 29}.@{int 0 9}  humidity : @{int 22 34}
time : @{now %Y-%m-%dT%H:%M:%S}  model : Generic-Remote  House Code : @{int 1000 60000}  Command : 3  Tri-State : @{pick FF01;0F0F;1F0F}0F0FFF11
%wait 2 5
^C
%thought tyres of a passing car, thermometers, somebody's doorbell. what is id @{id2}
$ grep -c 'id : @{id2}' night.log; grep 'id : @{id2}' night.log | tail -1 | grep -o 'temperature.*'
4
temperature_C : @{int 24 29}.@{int 0 9}  humidity : @{int 22 34}
%thought warm and dry. that is the server room sensor, so the climate alarm uses this
%vim watch.py
"""Collect sensor messages and show what each device does."""
import collections
import json
import subprocess
import time

cmd = ["rtl_433", "-F", "json", "-M", "level"]
seen = collections.defaultdict(list)
end = time.time() + 120
with subprocess.Popen(cmd, stdout=subprocess.PIPE, text=True) as p:
    for line in p.stdout:
        m = json.loads(line)
        seen[m["model"], m.get("id")].append((time.time(), m.get("snr", 0)))
        if time.time() > end:
            p.terminate()

print(f"{'model':<24}{'id':>8}{'count':>7}{'every':>8}{'snr':>7}")
for (model, ident), hits in sorted(seen.items(), key=lambda x: -len(x[1])):
    gap = (hits[-1][0] - hits[0][0]) / max(1, len(hits) - 1)
    snr = sum(s for _, s in hits) / len(hits)
    print(f"{model:<24}{ident!s:>8}{len(hits):>7}{gap:>7.0f}s{snr:>7.1f}")
%end
$ python3 watch.py
%wait 118 124
model                         id  count   every    snr
Acurite-Tower           @{id2|>8}      8     16s   @{int 21 24}.@{int 0 9}
Nexus-TH                @{id1|>8}      3     51s   @{int 9 14}.@{int 0 9}
Secplus-Contact         @{door|>8}      2     60s   @{int 18 20}.@{int 0 9}
Prologue-TH                  @{int 100 250}      2     50s    @{int 6 8}.@{int 0 9}
%thought and a door contact, strong signal, so close by. does it send anything secret or just open and closed
$ rtl_433 -f 433.92M -R 0 -A -T 90 2>&1 | grep -A9 'Detected' | head -20
%wait 40 70
Detected OOK package	@{now %Y-%m-%d %H:%M:%S}
Analyzing pulses...
Total count:   66,  width: @{int 70 99}.20 ms
Pulse width distribution:
 [ 0] count:   34,  width:  500 us [@{int 484 492};508 us]
 [ 1] count:   32,  width: 1000 us [@{int 984 992};1012 us]
Gap width distribution:
 [ 0] count:   65,  width:  500 us [488;512 us]
Guessing modulation: Pulse Width Modulation with fixed gap
codes     : {33}@{hex 9}
$ for i in 1 2 3; do rtl_433 -f 433.92M -R 0 -A -T 61 2>&1 | grep -m1 codes; done
%pace 61
%let code = hex 9
codes     : {33}@{code}
codes     : {33}@{code}
codes     : {33}@{code}
%thought same message each time. no counter, no signature. anyone could send "door closed"
%notes
door contact of the server room sends a fixed code, no counter. can be imitated
same for the temperature sensor: anyone could fake a normal temperature
only listened, sent nothing. sending is not allowed without permission
advice: wired contact on the door, second thermometer in the rack over snmp
%end
%shownotes
