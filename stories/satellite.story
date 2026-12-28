%title Weather satellite
%about receiving a picture straight from a passing satellite
%group code
%let k = int 3 4
%let sat = METEOR-M2 @{k}
%let nor = calc 57166 + (k - 3) * 1885
%let el = int 48 86
%let t0 = epoch 0s
%log pass of @{sat} tonight, antenna on the roof
%cd ~/radio/sat
$ mkdir -p radio/sat && cd $_
$ curl -s 'https://celestrak.example/gp.php?CATNR=@{nor}&FORMAT=tle' | tee sat.tle
%wait .4 1.2
@{up @{sat}}
1 @{nor}U @{int 23 24}0@{int 40 90}A   @{now %y%j}.@{int 10000000 99999999}  .00000@{int 100 400}  00000+0  @{int 10000 90000}-4 0  999@{int 0 9}
2 @{nor}  98.@{int 5000 7900} @{int 100 350}.@{int 1000 9999} 000@{int 1000 9000} @{int 100 350}.@{int 1000 9999} @{int 100 350}.@{int 1000 9999} 14.2@{int 1000000 9999999}@{int 10000 19999}@{int 0 9}
%vim passes.py
"""When does the satellite come over, and where do I have to look?"""
from datetime import timedelta

from skyfield.api import EarthSatellite, load, wgs84

here = wgs84.latlon(52.1, 5.2, elevation_m=12)
ts = load.timescale()
lines = open("sat.tle").read().splitlines()
sat = EarthSatellite(lines[1], lines[2], lines[0].strip(), ts)

now = ts.now()
times, events = sat.find_events(here, now, now + timedelta(days=1), altitude_degrees=10)
for t, e in zip(times, events):
    alt, az, dist = (sat - here).at(t).altaz()
    what = ("rises", "highest", "sets")[e]
    print(f"{t.astimezone():%H:%M:%S}  {what:<8}{alt.degrees:5.0f} up {az.degrees:5.0f} deg {dist.km:7.0f} km")
%end
$ python3 passes.py | head -6
%wait 1 3
@{at t0 540 %H:%M:%S}  rises      10 up   @{int 10 28} deg    2@{int 100 400} km
@{at t0 900 %H:%M:%S}  highest    @{el} up   @{int 90 110} deg     8@{int 30 99} km
@{at t0 1260 %H:%M:%S}  sets       10 up   @{int 188 206} deg    2@{int 100 400} km
@{at t0 6630 %H:%M:%S}  rises      10 up   @{int 340 356} deg    2@{int 100 400} km
@{at t0 6930 %H:%M:%S}  highest    2@{int 1 9} up   @{int 270 290} deg    1@{int 500 700} km
@{at t0 7230 %H:%M:%S}  sets       10 up   @{int 210 225} deg    2@{int 100 400} km
%thought first one is nearly overhead. nine minutes. check the receiver
$ rtl_test -t 2>&1 | grep -E 'Found|Using'; rtl_power -f 137M:138M:5k -i 5 -1 noise.csv 2>/dev/null; awk -F, '{for(i=7;i<=NF;i++){s+=$i;n++}} END{printf "floor %.1f dB\n", s/n}' noise.csv
%wait 8 11
Found 1 device(s):
Using device 0: Generic RTL2832U OEM
floor -3@{int 1 6}.@{int 0 9} dB
%thought quiet enough. somebody's led lamp is at 137.4, that is not in the way
%think 200 260
%thought almost there
$ satdump live meteor_m2-x_lrpt out/ --source rtlsdr --samplerate 1.024e6 --frequency 137.9e6 --gain 40 --timeout 720
%wait 2 4
[@{now %H:%M:%S} - @{now %d/%m/%Y}] (I) Starting SatDump v1.2.2
[@{now %H:%M:%S} - @{now %d/%m/%Y}] (I) Pipeline meteor_m2-x_lrpt, 137.900000 MHz, 1.024000 MSps
%pace 9
(I) SNR : 0.@{int 1 9}dB, Peak SNR: 0.9dB
(I) SNR : 0.@{int 1 9}dB, Peak SNR: 1.0dB
(I) SNR : 1.@{int 1 9}dB, Peak SNR: 1.9dB
(I) SNR : 2.@{int 1 9}dB, Peak SNR: 2.9dB, Viterbi : @{yellow NOSYNC}
(I) SNR : 3.@{int 5 9}dB, Peak SNR: 3.9dB, Viterbi : @{green SYNCED} BER : 0.0@{int 60 99}, Deframer : @{yellow NOSYNC}
(I) SNR : 5.@{int 1 9}dB, Peak SNR: 5.9dB, Viterbi : @{green SYNCED} BER : 0.0@{int 30 59}, Deframer : @{green SYNCED}
%thought got it. it comes over the horizon right now, eight hundred kilometres up, with 5 watts
%rep 9 9 (I) SNR : @{int 7 9}.@{int 1 9}dB, Peak SNR: 9.9dB, Viterbi : @{green SYNCED} BER : 0.00@{int 10 90}, Deframer : @{green SYNCED}
%rep 9 9 (I) SNR : 1@{int 0 2}.@{int 1 9}dB, Peak SNR: 12.9dB, Viterbi : @{green SYNCED} BER : 0.000@{int 1 9}, Deframer : @{green SYNCED}
%rep 7 9 (I) SNR : @{int 6 8}.@{int 1 9}dB, Peak SNR: 12.9dB, Viterbi : @{green SYNCED} BER : 0.0@{int 10 40}, Deframer : @{green SYNCED}
%pace 9
(I) SNR : 2.@{int 1 9}dB, Peak SNR: 12.9dB, Viterbi : @{yellow NOSYNC} BER : 0.2@{int 10 40}, Deframer : @{yellow NOSYNC}
(I) SNR : 0.@{int 1 9}dB, Peak SNR: 12.9dB, Viterbi : @{yellow NOSYNC} BER : 0.3@{int 10 40}, Deframer : @{yellow NOSYNC}
^C(I) Stopping, processing products
%wait 9 18
(I) MSU-MR Channel 1 Lines : @{int 2600 3300}
(I) MSU-MR Channel 2 Lines : @{int 2600 3300}
(I) MSU-MR Channel 4 Lines : @{int 2600 3300}
(I) Generating composite 'MSA', 'Thermal Channel'
(I) Projecting, drawing coastlines
(I) Done! Goodbye
$ ls -l out/MSU-MR | awk '{print $5, $9}' | tail -n +2
@{int 2000000 3900000} MSU-MR-1.png
@{int 2000000 3900000} MSU-MR-2.png
@{int 1000000 1900000} MSU-MR-4.png
@{int 5000000 7900000} msu_mr_rgb_MSA_corrected_map.png
@{int 2000000 3900000} msu_mr_Thermal_Channel_corrected_map.png
%thought at night only channel 4, the infrared one, shows anything. look at it here, in the terminal
$ python3 ascii.py out/MSU-MR/MSU-MR-4.png --cols 76 --stretch
%wait .8 2
%pace .06
@{dim ............:::::::::::::::..................::::::::::::---------:::::::}
@{dim ........:::::::------------:::::..........:::::-------=======---------::::}
@{dim ......::::----====++++====-----:::::...::::----===++++****+++====-----::::}
@{dim ....::::---===+++****####***++===----::::---===+++***#####***+++===----:::}
@{dim ...:::---===++***###%%%%###**++===---------===++***##%%%%##***++===---::::}
@{dim ..:::---===++**###%%%@@@%%%##**++===------===++**##%%%%##***++===----::::.}
@{dim ..:::---==++***##%%%@@@@%%%##**++==----:---==++**####***++===---::::.....}
@{dim ...:::---==++**###%%%%%%##**++==---::::::--===++++++===---::::..........}
@{dim ....:::---===++***####***++==---::::...::::--------:::::...............::}
@{dim ......:::----===++++++===---::::..........:::::::::...............:::::::}
@{dim .........::::---------::::::..........................::::::::::::-------}
%thought the bright curl on the left is a depression over the ocean. rain in about ten hours, says my own satellite dish made of copper pipe
$ python3 cloudtop.py out/MSU-MR/product.cbor --lat 52.1 --lon 5.2
%wait .8 2
brightness temperature here   @{int 262 276} K  (@{pick low cloud;thin cloud;clear sky})
coldest cloud top, 9 deg west @{int 212 226} K  (about @{int 9 11} km high)
$ cp out/MSU-MR/msu_mr_Thermal_Channel_corrected_map.png ~/pictures/sat-@{now %Y%m%d-%H%M}.png && du -sh out && rm -r out
@{int 400 790}M	out
%notes
@{sat}, @{el} degrees, best signal 12.9 dB. clean picture from horizon to horizon
infrared only, it is night. big depression west of ireland, bring an umbrella tomorrow
next good pass @{at t0 6630 %H:%M}, but lower
antenna: 50 cm higher would help with the roof of the neighbours
%end
%shownotes
