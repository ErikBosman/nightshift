%title Route leak
%about finding out why traffic takes a detour through the wrong network
%group network
%let as1 = 64500
%let bad = 64@{int 502 510}
%let pfx = 203.0.113.0/24
%let t0 = epoch 52m
%log customers complain about a slow site, only from some providers
$ mtr -rwzc 10 www.@{dom}
%wait 10 13
Start: @{now %Y-%m-%dT%H:%M:%S%z}
HOST: @{host}                              Loss%   Snt   Last   Avg  Best  Wrst StDev
  1. AS???    _gateway                      0.0%    10    0.@{int 3 9}   0.6   0.4   1.1   0.2
  2. AS64496  198.51.100.1                  0.0%    10    4.@{int 1 9}   4.6   4.1   6.0   0.6
  3. AS64496  ae1.core2.isp-a.example       0.0%    10    5.@{int 1 9}   5.5   5.0   7.2   0.7
  4. @{yellow AS@{bad}  xe-0-0-3.edge.smallnet.example 20.0%    10  1@{int 40 90}.2 1@{int 60 99}.0 141.3 240.8  31.0}
  5. AS64499  ae4.transit-b.example        10.0%    10  1@{int 40 90}.8 1@{int 60 99}.4 144.9 233.7  28.2
  6. AS@{as1}  192.0.2.17                   20.0%    10  1@{int 40 90}.1 1@{int 60 99}.9 146.0 251.3  30.5
%thought hop 4. who is as@{bad}, and since when do they sit between isp-a and us
$ whois -h whois.radb.net AS@{bad} | grep -E '^(as-name|descr|member-of)'
%wait .5 1.5
as-name:        SMALLNET-AS
descr:          Small Net, regional access provider
$ ssh rtr01.@{dom}
%wait .6 1.6
%prompt rtr01#
$ show bgp ipv4 unicast summary | include 64
%wait .3 .8
192.0.2.1       4      64499  @{int 1000000 9000000}  @{int 100000 900000}  0    0    0 @{int 20 60}w@{int 1 6}d          @{int 950000 990000}        1 transit-b
192.0.2.9       4      64498  @{int 1000000 9000000}  @{int 100000 900000}  0    0    0 @{int 20 60}w@{int 1 6}d          @{int 950000 990000}        1 transit-c
$ show bgp ipv4 unicast neighbors 192.0.2.1 advertised-routes
%wait .3 .8
   Network          Next Hop            Metric LocPrf Weight Path
 *> @{pfx}   0.0.0.0                  0         32768 i

Total number of prefixes 1
%thought we send one prefix, clean. so the problem starts further away
$ exit
Connection to rtr01.@{dom} closed.
%prompt
%cd ~/cases/route
$ mkdir -p cases/route && cd $_
$ curl -s 'https://ris.example/api/looking-glass?resource=@{pfx}' -o lg.json && jq '.data.rrcs | length' lg.json
%wait 2 5
@{int 19 24}
$ jq -r '.data.rrcs[].peers[].as_path' lg.json | awk '{print $(NF-2), $(NF-1), $NF}' | sort | uniq -c | sort -rn | head -6
    @{int 140 190} 64511 64499 @{as1}
     @{int 90 130} 64507 64498 @{as1}
     @{int 38 70} @{red @{bad} 64499 @{as1}}
     @{int 10 30} 64505 64498 @{as1}
      @{int 2 9} 64501 64499 @{as1}
%thought there. @{bad} learned our route from transit-b and passes it on to its own peers
%thought peers prefer peers over transit, so everything comes running through a small regional network
$ jq -r --arg a '@{bad}' '.data.rrcs[] | .location as $l | .peers[] | select(.as_path | contains($a)) | $l + "  " + .as_path' lg.json | sort -u | head -8
%pace .05
Amsterdam, NL  64496 @{bad} 64499 @{as1}
Amsterdam, NL  64503 @{bad} 64499 @{as1}
Frankfurt, DE  64496 @{bad} 64499 @{as1}
Frankfurt, DE  64509 @{bad} 64499 @{as1}
London, GB  64503 @{bad} 64499 @{as1}
Paris, FR  64496 @{bad} 64499 @{as1}
$ curl -s 'https://ris.example/api/updates?resource=@{pfx}&since=@{at t0 -7200 %Y-%m-%dT%H:%M}' | jq -r '.data.updates[] | select(.attrs.path | tostring | contains("@{bad}")) | .timestamp' | sort | head -2
%wait 2 5
@{at t0 0 %Y-%m-%dT%H:%M:%S}
@{at t0 3 %Y-%m-%dT%H:%M:%S}
%thought began at @{at t0 0 %H:%M}. somebody did maintenance there tonight
$ curl -s 'https://ris.example/api/as-overview?resource=AS@{bad}' | jq '.data.announced_space.v4 // .data | {prefixes}'; curl -s 'https://ris.example/api/count?via=@{bad}' | jq .data.count
%wait 2 5
{
  "prefixes": 14
}
@{int 18000 41000}
%thought fourteen prefixes of their own, and tonight they carry thousands. so not aimed at us, a plain leak
$ rpki-client -V 2>&1 | head -1; curl -s 'https://ris.example/api/rpki?resource=@{as1}&prefix=@{pfx}' | jq -r .data.status
%wait 1 3
rpki-client 9.@{int 4 7}
valid
%thought and still valid: origin is right, only the path is wrong. rpki does not see that
%vim mail-noc.txt
To: noc@smallnet.example
Cc: noc@transit-b.example
Subject: Route leak from AS@{bad} since @{at t0 0 %H:%M} (@{now %Z})

Hello,

Since @{at t0 0 %H:%M} AS@{bad} announces routes from its transit AS64499 to its
peers, among them @{pfx} of AS@{as1}. The path we see:

    64496 @{bad} 64499 @{as1}

It concerns many prefixes, not only ours. Probably an export filter
towards your peers is missing after a change tonight.

Could you filter so that you only announce your own and your customers'
routes? AS64499, could you limit the number of prefixes you accept back?

We are reachable all night.
%end
$ mail -s 'Route leak from AS@{bad}' -c noc@transit-b.example noc@smallnet.example < <(tail -n +5 mail-noc.txt)
%thought meanwhile, a workaround. ask transit-b not to announce us to @{bad}
$ ssh rtr01.@{dom}
%wait .6 1.6
%prompt rtr01#
$ configure terminal
%prompt rtr01(config)#
$ route-map TRANSIT-B-OUT permit 10
%prompt rtr01(config-route-map)#
$ set community 0:@{bad} additive
$ end
%prompt rtr01#
$ clear bgp ipv4 unicast 192.0.2.1 soft out
$ exit
Connection to rtr01.@{dom} closed.
%prompt
$ while sleep 20; do curl -s 'https://ris.example/api/looking-glass?resource=@{pfx}' | jq -r --arg a '@{bad}' '[.data.rrcs[].peers[] | select(.as_path | contains($a))] | length'; done
%pace 21
@{int 38 60}
@{int 30 37}
@{int 11 22}
@{int 2 6}
0
0
^C
$ mtr -rwzc 10 www.@{dom} | tail -3
%wait 10 13
  3. AS64496  ae1.core2.isp-a.example       0.0%    10    5.@{int 1 9}   5.5   5.0   7.1   0.6
  4. AS64499  ae4.transit-b.example         0.0%    10    9.@{int 1 9}   9.4   8.8  11.0   0.7
  5. AS@{as1}  192.0.2.17                    0.0%    10    9.@{int 1 9}   9.9   9.2  12.4   0.9
%notes
route leak at AS@{bad} since @{at t0 0 %H:%M}: passed on routes of transit-b to all its peers
worked around with a community at transit-b, normal path back at @{now %H:%M}
mailed both networks. take the community off again when they confirm
no attack, a forgotten filter. rpki was valid the whole time
%end
%shownotes
