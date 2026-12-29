%title Photo as evidence
%about is this picture of the damage really from yesterday
%group forensics
%let f = IMG_@{int 1000 9000}.jpg
%let y = 260d
%log insurance claim of @{p4}, photo of water damage "from yesterday"
%cd ~/cases/photo
$ mkdir -p cases/photo && cd $_ && cp ~/inbox/claim/@{f} . && chmod 444 @{f} && sha256sum @{f} | tee hash
@{hex 64}  @{f}
$ file @{f}; exiftool -time:all -Make -Model -Software -ImageSize @{f}
%wait .3 .8
@{f}: JPEG image data, Exif standard: [TIFF image data, big-endian, direntries=12], 4032x3024
File Modification Date/Time     : @{now %Y:%m:%d %H:%M:%S%z}
Modify Date                     : @{ago 1d %Y:%m:%d} 23:52:10
Date/Time Original              : @{ago 1d %Y:%m:%d} 23:52:10
Create Date                     : @{ago 1d %Y:%m:%d} 23:52:10
Offset Time                     : +00:00
Make                            : Apple
Model                           : iPhone 15
Software                        : 26.1
Image Size                      : 4032x3024
%thought says yesterday. but anybody can type a date in there. are there other clocks in this file
$ exiftool -a -G1 -s -Composite:all -GPS:all -MakerNotes:all @{f} | head -14
%wait .3 .8
[Apple]         MakerNoteVersion                : 16
[Apple]         RunTimeSincePowerUp             : @{int 2 9} days 3:14:20
[Apple]         AccelerationVector              : -0.93 -0.04 -0.3@{int 1 9}
[GPS]           GPSLatitudeRef                  : North
[GPS]           GPSLatitude                     : 52 deg @{int 10 50}' @{int 10 50}.10"
[GPS]           GPSTimeStamp                    : 12:41:0@{int 1 9}
[GPS]           GPSDateStamp                    : @{red @{ago 260d %Y:%m:%d}}
%thought there. the satellite says @{ago 260d %B}. they changed the date of the camera and forgot the date of gps
%thought one clue is no clue. the light: where was the sun
$ python3 - <<'X'
%+ from datetime import datetime, timezone
%+ from pysolar.solar import get_altitude
%+ for d in ("@{ago 1d %Y-%m-%d} 23:52", "@{ago 260d %Y-%m-%d} 12:41"):
%+     t = datetime.fromisoformat(d).replace(tzinfo=timezone.utc)
%+     print(d, "sun at", round(get_altitude(52.3, 5.1, t), 1), "degrees")
%+ X
%wait .8 1.8
@{ago 1d %Y-%m-%d} 23:52 sun at @{red -@{int 15 39}.@{int 1 9}} degrees
@{ago 260d %Y-%m-%d} 12:41 sun at @{int 16 40}.@{int 1 9} degrees
%thought yesterday at that time it was pitch dark. on the photo the sun shines through the window
$ exiftool -b -ThumbnailImage @{f} > thumb.jpg; identify @{f} thumb.jpg | awk '{print $1, $3}'; compare -metric AE -fuzz 12% \( @{f} -resize 160x120! \) thumb.jpg diff.png 2>&1; echo
%wait 1 2
@{f} 4032x3024
thumb.jpg 160x120
@{int 700 1900}
%thought the small preview differs from the big picture, by a thousand pixels. where
$ convert diff.png -threshold 40% -trim info:; python3 ~/tools/ascii.py diff.png --cols 64 --rows 12
%wait .8 1.8
diff.png PNG 41x22 160x120+104+81 8-bit
................................................................
................................................................
................................................................
................................................................
................................................................
................................................................
................................................................
................................................................
..........................................#####%%%####..........
.........................................##%%@@@@@@%%##.........
..........................................#####%%%####..........
................................................................
%thought bottom right. something was painted out in the big one, and the preview still has it
$ python3 ~/tools/crop.py thumb.jpg 104,81,41,22 --scale 8 -o crop.png && tesseract crop.png - --psm 7 2>/dev/null
%wait 1 3
@{pick Morning;Evening} Post, @{ago 260d %e %B}
%thought a newspaper on the table. with the date on it. oh dear
$ python3 ~/tools/ela.py @{f} --quality 90 | tail -3
%wait 2 4
mean error level        2.1@{int 1 9}
region 2610,2040 1030x560   @{red 11.@{int 1 9}@{int 1 9}}  (saved more often, or less)
regions above 6.0       1
%thought saved again in exactly that corner. three clocks, a shadow and a newspaper all say the same
$ ls ~/inbox/archive/ | grep -i '@{u4}'; exiftool -s3 -ImageUniqueID -DateTimeOriginal ~/inbox/archive/@{u4}-@{ago 255d %Y%m}/*.jpg @{f} | grep -v ====
%wait .5 1.2
@{u4}-@{ago 255d %Y%m}
@{hex 32}
@{ago 260d %Y:%m:%d} 12:41:0@{int 1 9}
%thought and we already have it. claimed and paid in @{ago 255d %B}, the same photo
%vim report.md
# Photo @{f}

Question: was it taken yesterday?  Answer: very unlikely.

| Clue | Says |
| --- | --- |
| date of the camera | yesterday, 23:52 |
| date from the satellites | @{ago 260d %e %B %Y}, 12:41 |
| daylight in the picture | not possible yesterday at 23:52 |
| preview inside the file | shows a newspaper of @{ago 260d %e %B} |
| the visible picture | that newspaper was painted over |
| our archive | same photo in the claim of @{ago 255d %B %Y} |

What I can not say: who changed it. The original is kept, with its hash.
%end
%notes
photo is from @{ago 260d %B}, not from yesterday. was used before for a claim that we paid
date changed, newspaper painted out, preview and gps date forgotten
report is about the photo, not about the person. @{first2} talks to @{first4} tomorrow
%end
%shownotes
