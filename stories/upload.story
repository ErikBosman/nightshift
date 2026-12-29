%title Upload form
%about how much a form for profile pictures really accepts
%group testing
%let app = https://app-test.@{dom}
%let id = hex 12
%log upload form of @{Org}, test environment, approved by @{p2}
%cd ~/work/@{org}-upload
$ mkdir -p work/@{org}-upload && cd $_ && convert -size 64x64 plasma: ok.png && file ok.png
ok.png: PNG image data, 64 x 64, 8-bit/color RGB, non-interlaced
$ curl -s -b jar -F file=@ok.png @{app}/profile/picture | jq -c
%wait .3 .8
{"url":"/media/@{id}/ok.png","size":@{int 7000 9900}}
%thought it keeps my file name. first bad sign
%vim try.py
"""Send harmless files with a wrong name, type or content. See what gets in."""
import requests

APP = "@{app}"
png = open("ok.png", "rb").read()
text = b"hello, this is not a picture"
s = requests.Session()
s.cookies["session"] = open("jar").read().split()[-1]

tests = [
    ("a.txt", "text/plain", text), ("a.png", "image/png", text),
    ("a.html", "image/png", b"<b>hi</b>"), ("a.svg", "image/svg+xml", b"<svg xmlns='http://www.w3.org/2000/svg'/>"),
    ("a.png.html", "image/png", png + b"<b>hi</b>"), ("../up.png", "image/png", png),
    ("A.PNG", "image/png", png), ("x" * 300 + ".png", "image/png", png),
]
for name, mime, body in tests:
    r = s.post(APP + "/profile/picture", files={"file": (name, body, mime)})
    url = r.json().get("url") if r.ok else ""
    got = s.get(APP + url).headers.get("content-type", "") if url else ""
    print(f"{name[:16]:<18}{mime:<15}{r.status_code}  {url[:34]:<36}{got}")
%end
$ python3 try.py
%wait 3 6
%pace .3
a.txt             text/plain     400                                      
a.png             image/png      200  /media/@{id}/a.png           image/png
@{red a.html}            image/png      200  /media/@{id}/a.html          @{red text/html}
a.svg             image/svg+xml  400                                      
@{red a.png.html}        image/png      200  /media/@{id}/a.png.html      @{red text/html}
@{yellow ../up.png}         image/png      200  /media/up.png                      image/png
A.PNG             image/png      200  /media/@{id}/A.PNG           image/png
xxxxxxxxxxxxxxxx  image/png      500                                      
%thought it believes the type that i send, and nobody looks inside. html comes back as html, on their own domain
%thought and ../ goes one directory up. how far
$ curl -sb jar -F 'file=@ok.png;filename=../../static/@{hex 8}.png' @{app}/profile/picture; echo; curl -sI @{app}/static/logo.png | head -1
%wait .4 1
{"error":"permission denied: /srv/app/static/@{hex 8}.png"}
HTTP/2 200
%thought only the rights on the directory stop it. and it tells me the full path, thank you
%thought does the page with html also run a script? own account, own browser, and just the title
$ printf '<title>x</title><script>document.title="it runs"</script>' > t.html && curl -sb jar -F 'file=@t.html;type=image/png' @{app}/profile/picture | jq -r .url > u; chromium --headless --dump-dom "@{app}$(cat u)" 2>/dev/null | grep -o '<title>.*</title>'
%wait 2 4
<title>@{red it runs}</title>
%thought so whoever opens my "picture" runs my script while being logged in. that is the finding
$ exiftool -GPSPosition=52,5 ok.png -o geo.jpg >/dev/null 2>&1; curl -s @{app}$(curl -sb jar -F file=@photo.jpg @{app}/profile/picture | jq -r .url) | exiftool -GPSPosition -Model -
%wait 1 2
GPS Position                    : 52 deg 5' @{int 10 50}.00" N, 5 deg @{int 10 50}' @{int 10 50}.00" E
Camera Model Name               : test camera
%thought and it leaves the location in the photo. everybody's home address, in the corner of their holiday picture
$ sed -n '12,30p' ~/src/app/media.py
def save(user, upload):
    if not upload.content_type.startswith("image/"):
        raise BadRequest("only pictures")
    folder = MEDIA / user.media_id
    folder.mkdir(exist_ok=True)
    path = folder / upload.filename
    path.write_bytes(upload.read())
    return f"/media/{user.media_id}/{upload.filename}"
%vim media.patch
--- a/media.py
+++ b/media.py
@@ -12,10 +12,17 @@
 def save(user, upload):
-    if not upload.content_type.startswith("image/"):
-        raise BadRequest("only pictures")
+    data = upload.read(MAX + 1)
+    if len(data) > MAX:
+        raise BadRequest("too large")
+    try:
+        picture = Image.open(BytesIO(data), formats=("PNG", "JPEG", "WEBP"))
+        picture.thumbnail((512, 512))
+    except (OSError, Image.DecompressionBombError):
+        raise BadRequest("only pictures")
     folder = MEDIA / user.media_id
     folder.mkdir(exist_ok=True)
-    path = folder / upload.filename
-    path.write_bytes(upload.read())
+    path = folder / f"{uuid4().hex}.webp"       # never the name of the visitor
+    picture.convert("RGB").save(path)           # and never the bytes either
%end
$ cd ~/src/app && patch -sp1 < ~/work/@{org}-upload/media.patch && make run-test >/dev/null && cd - >/dev/null && python3 try.py | awk '{print $1, $3}'
%wait 9 16
a.txt 400
a.png 400
a.html 400
a.svg 400
a.png.html 200
../up.png 200
A.PNG 200
xxxxxxxxxxxxxxxx 200
%thought the ones that get in are real pictures now, drawn again, with a name of our own. good
%notes
HIGH  html in the upload form runs as a page of the application
HIGH  file name can point outside the own directory
MED   photos keep their location. also for all old photos!
fix: decode, shrink, write again as webp, own file name. serve media from another domain later
%end
%shownotes
