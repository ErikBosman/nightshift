%title Web shop
%about buying a bicycle for one cent, in the test shop
%group testing
%let shop = https://shop-test.@{dom}
%let o = int 40000 90000
%log checkout of the test shop, everything in here is play money
%cd ~/work/@{org}-shop
$ mkdir -p work/@{org}-shop && cd $_ && mitmdump -q -w flow.mitm --allow-hosts 'shop-test' &
[1] @{int 10000 90000}
%thought once through the whole order by hand, then look at what the browser sent
%think 60 100
$ kill %1; mitmdump -nr flow.mitm --flow-detail 0 '~m POST' 2>/dev/null
%wait 1 2
POST @{shop}/cart/add
POST @{shop}/cart/coupon
POST @{shop}/checkout/address
POST @{shop}/checkout/confirm
POST @{shop}/pay/return
$ mitmdump -nr flow.mitm --set flow_detail=3 '~u cart/add|~u confirm|~u pay/return' 2>/dev/null | grep '^    {' 
%wait 1 2
    {"product": 118, "quantity": 1, "price": 64900}
    {"cart": "@{hex 12}", "total": 64900, "shipping": 695}
    {"order": @{o}, "status": "paid", "amount": 65595}
%thought the browser says what it costs. and the browser says whether it was paid. oh, this will be a short evening
%vim buy.py
"""Order bicycle 118 in the test shop, and lie about one thing at a time."""
import requests

SHOP = "@{shop}"


def order(add=None, confirm=None, pay=None):
    s = requests.Session()
    s.post(SHOP + "/login", data={"user": "tester1", "password": open("pw").read().strip()})
    cart = s.post(SHOP + "/cart/add", json={"product": 118, "quantity": 1, "price": 64900, **(add or {})}).json()
    done = s.post(SHOP + "/checkout/confirm", json={"cart": cart["id"], "total": cart["total"], "shipping": 695, **(confirm or {})})
    if not done.ok:
        return done.status_code, done.json()["error"]
    n = done.json()["order"]
    if pay:
        s.post(SHOP + "/pay/return", json={"order": n, **pay})
    r = s.get(f"{SHOP}/orders/{n}").json()
    return n, r["total"], r["status"]


print("honest          ", *order())
print("price 1         ", *order(add={"price": 1}))
print("total 1         ", *order(confirm={"total": 1}))
print("quantity -1     ", *order(add={"quantity": -1}))
print("quantity 0.01   ", *order(add={"quantity": 0.01}))
print("shipping -64900 ", *order(confirm={"shipping": -64900}))
print("says paid       ", *order(pay={"status": "paid", "amount": 65595}))
%end
$ pass show @{org}/shoptester > pw; python3 buy.py
%wait 6 11
%pace .5
honest           @{calc o + 1} 65595 open
price 1          @{calc o + 2} 65595 open
total 1          400 total does not match
quantity -1      400 quantity
@{red quantity 0.01}    @{calc o + 3} @{red 1344} open
@{red shipping -64900}  @{calc o + 4} @{red 0} open
@{red says paid}        @{calc o + 5} 65595 @{red paid}
%thought price is looked up by the server, good. but a hundredth of a bicycle is fine, shipping can be negative, and paid is paid because i say so
%thought the last one is the worst. how should the shop know it was paid
$ grep -n -A12 'pay/return' ~/src/shop/payments.py
41:@route("/pay/return", methods=["POST"])
42-def pay_return():
43-    data = request.json
44-    order = Order.get(data["order"])
45-    if data["status"] == "paid" and data["amount"] >= order.total:
46-        order.mark_paid()
47-        warehouse.ship(order)
48-    return redirect(f"/orders/{order.id}")
%thought it sends the bicycle right away as well. does the bank sign its messages? it should
$ grep -n -i 'signature\|webhook' ~/src/shop/*.py docs/payments.md 2>/dev/null; curl -s https://docs.paybank.example/webhooks.txt | head -5
%wait .5 1.5
/home/@{me}/src/shop/settings.py:19:PAYBANK_WEBHOOK_SECRET = env("PAYBANK_WEBHOOK_SECRET")
Every webhook carries X-Paybank-Signature: the HMAC-SHA256 of the raw body.
Never trust the return URL. The customer can visit it without paying.
Fetch the payment from the API before you ship anything.
%thought it is on line two of the manual. the secret is even in the settings, only nobody uses it
%vim payments.patch
--- a/payments.py
+++ b/payments.py
@@ -41,8 +41,22 @@
-@route("/pay/return", methods=["POST"])
-def pay_return():
-    data = request.json
-    order = Order.get(data["order"])
-    if data["status"] == "paid" and data["amount"] >= order.total:
-        order.mark_paid()
-        warehouse.ship(order)
-    return redirect(f"/orders/{order.id}")
+@route("/pay/return")
+def pay_return():
+    return redirect(f"/orders/{int(request.args['order'])}")    # only shows, never decides
+
+
+@route("/pay/webhook", methods=["POST"])
+def pay_webhook():
+    want = hmac.new(SECRET, request.raw, "sha256").hexdigest()
+    if not hmac.compare_digest(want, request.headers.get("X-Paybank-Signature", "")):
+        raise Denied("signature")
+    payment = paybank.fetch(request.json["payment"])            # ask the bank itself
+    order = Order.get(payment.order)
+    if payment.status == "paid" and payment.amount == order.total and order.mark_paid():
+        warehouse.ship(order)
%end
%thought was this ever used in the real shop? compare what we shipped with what the bank says
$ ssh db01.@{dom} "psql -d shop -At -c \"select count(*), sum(total)/100.0 from orders o where status='shipped' and not exists (select 1 from bank_settlement b where b.order_id=o.id) and created > now() - interval '1 year'\""
%wait 3 7
@{red 3}|1467.00
%thought three orders in a year, shipped and never paid. that is not a coincidence
$ ssh db01.@{dom} "psql -d shop -c \"select id, created::date, city, total/100.0 as eur from orders where id in (select order_id from unpaid_shipped) order by 2\""
%wait 1 2
  id   |  created   |  city   |  eur
-------+------------+---------+--------
 @{calc o - 9000} | @{ago 160d %Y-%m-%d} | Harbour | 649.00
 @{calc o - 4100} | @{ago 90d %Y-%m-%d} | Harbour | 429.00
 @{calc o - 1200} | @{ago 21d %Y-%m-%d} | Harbour | 389.00
(3 rows)
%thought all three to the same town. somebody there has a nice collection of bicycles
%notes
CRIT  the browser of the customer tells whether the order was paid. used three times in the real shop!
HIGH  negative shipping costs, and orders of 0.01 bicycle
OK    price and total are checked by the server
fix: signed webhook + ask the bank. three orders to @{p5}, they will go to the police
%end
$ shred -u pw flow.mitm
%shownotes
