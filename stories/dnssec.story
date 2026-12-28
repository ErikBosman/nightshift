%title DNSSEC
%about a domain that half of the world cannot find
%group network
%let z = @{slug @{org}}.example
%let tl = epoch 16d
%let c1 = int 60 90
%let k1 = int 10000 32000
%let k2 = int 33000 64000
%let ip = ext
%log @{z} does not resolve, but only for some people
$ dig +short www.@{z} @1.1.1.1; dig +short www.@{z} @192.0.2.53
%wait .1 .4
@{ip}
%thought the first resolver gives nothing at all. or an error, +short hides that
$ dig www.@{z} @1.1.1.1 | grep -E 'status|EDE'
;; ->>HEADER<<- opcode: QUERY, status: @{red SERVFAIL}, id: @{int 1000 65000}
; EDE: 7 (Signature Expired): (for DNSKEY @{z}., id = @{k1})
%thought signature expired. resolvers that check refuse, the others just answer
$ dig +cd +short www.@{z} @1.1.1.1
@{ip}
$ delv www.@{z} @1.1.1.1
;; validating @{z}/DNSKEY: verify failed due to bad signature (keyid=@{k1}): RRSIG has expired
;; validating @{z}/DNSKEY: no valid signature found (DS)
;; no valid RRSIG resolving '@{z}/DNSKEY/IN': 1.1.1.1#53
;; broken trust chain resolving 'www.@{z}/A/IN': 1.1.1.1#53
;; resolution failed: broken trust chain
$ dig +dnssec +multi DNSKEY @{z} @ns1.@{z} | grep -A3 RRSIG
@{z}.	3600 IN	RRSIG DNSKEY 13 2 3600 (
				@{ago 2h %Y%m%d%H%M%S} @{ago 14d2h %Y%m%d%H%M%S} @{k1} @{z}.
				@{b64 44}
				@{b64 42}== )
%thought ran out two hours ago. signing did not run
$ ssh ns1.@{z}
%wait .5 1.3
Last login: @{ago 61d %a %b %e %H:%M:%S %Y} from @{vpnip}
%prompt [@{me}@ns1 ~]$
$ sudo rndc dnssec -status @{z}
DNSSEC status for zone '@{z}':
dnssec-policy: standard
current time:  @{now %a %b %e %H:%M:%S %Y}

key: @{k1} (ECDSAP256SHA256), KSK
  published:      yes - since @{ago 400d %a %b %e %H:%M:%S %Y}
  key signing:    yes - since @{ago 400d %a %b %e %H:%M:%S %Y}

  No rollover scheduled
  - goal:           omnipresent
  - dnskey:         omnipresent
  - ds:             omnipresent
  - key rrsig:      omnipresent

key: @{k2} (ECDSAP256SHA256), ZSK
  published:      yes - since @{ago 31d %a %b %e %H:%M:%S %Y}
  zone signing:   yes - since @{ago 31d %a %b %e %H:%M:%S %Y}
$ sudo journalctl -u named --since -3d --no-pager -o cat | grep -iE 'error|fail|denied' | sort | uniq -c | sort -rn | head -5
%wait .5 1.5
    @{c1} zone @{z}/IN (signed): reconfiguring zone keys
    @{c1} @{red dns_dnssec_findmatchingkeys: error reading K@{z}.+013+@{k1}.private: permission denied}
    @{c1} zone @{z}/IN (signed): zone_rekey:couldn't update zone keys: permission denied
$ sudo ls -lZ /var/named/keys | head -5
total 24
-rw-r--r--. 1 root  root  unconfined_u:object_r:named_zone_t:s0 @{int 410 440} @{at tl 600 %b %e %H:%M} K@{z}.+013+@{k1}.key
-rw-------. 1 @{yellow root  root}  unconfined_u:object_r:named_zone_t:s0 187 @{at tl 600 %b %e %H:%M} K@{z}.+013+@{k1}.private
-rw-r--r--. 1 root  root  unconfined_u:object_r:named_zone_t:s0 @{int 410 440} @{at tl 600 %b %e %H:%M} K@{z}.+013+@{k2}.key
-rw-------. 1 @{yellow root  root}  unconfined_u:object_r:named_zone_t:s0 187 @{at tl 600 %b %e %H:%M} K@{z}.+013+@{k2}.private
%thought all root, sixteen days ago. somebody restored or copied those
$ sudo last -F | grep -F '@{ago 16d %b %e}' | head -2; sudo ausearch -m USER_CMD -ts @{ago 16d %m/%d/%Y} -te @{ago 15d %m/%d/%Y} -i | grep -o 'cmd=.*' | cut -c1-90 | head -3
%wait .6 1.6
@{u5|<9} pts/0        @{vpnip}       @{at tl 0 %a %b %e %H:%M:%S %Y} - @{at tl 1140 %H:%M:%S}  (00:19)
cmd=cp -r /root/keys-backup/. /var/named/keys/
cmd=systemctl reload named
%thought a copy "to be sure", no doubt. it worked for exactly as long as the old signatures lasted
$ sudo chown -R named:named /var/named/keys && sudo rndc loadkeys @{z} && sudo rndc sign @{z}
$ sudo journalctl -u named -n 4 --no-pager -o cat
%wait .5 1
zone @{z}/IN (signed): reconfiguring zone keys
zone @{z}/IN (signed): next key event: @{now %d-%b-%Y} @{ago 0h %H:%M:%S}.@{int 100 999}
zone @{z}/IN (signed): sending notifies (serial @{now %Y%m%d}02)
client @@0x7f@{hex 10} @{ext}#@{int 30000 60000} (@{z}): transfer of '@{z}/IN': IXFR ended
$ for s in ns1 ns2 ns3; do printf '%s ' $s; dig +dnssec DNSKEY @{z} @$s.@{z} | awk '$4=="RRSIG"{print $9}'; done
%pace .5
ns1 @{at @{epoch 1s} 1209600 %Y%m%d}@{now %H%M%S}
ns2 @{at @{epoch 1s} 1209600 %Y%m%d}@{now %H%M%S}
ns3 @{red @{ago 2h %Y%m%d%H%M%S}}
%thought ns3 still has the old zone
$ dig +short SOA @{z} @ns3.@{z} | awk '{print $3}'; ssh ns3.@{z} 'sudo rndc retransfer @{z}; sleep 2; dig +short SOA @{z} @127.0.0.1' | awk '{print $3}'
%wait 3 5
@{ago 5d %Y%m%d}01
@{now %Y%m%d}02
%thought five days behind, on its own. that is a second problem. firewall?
$ ssh ns3.@{z} "sudo journalctl -u named --since -6d -o cat | grep -E 'refused|notify' | tail -3"
%wait .8 1.8
client @@0x7f@{hex 10} @{ip}#@{int 30000 60000}: received notify for zone '@{z}'
zone @{z}/IN: refused notify from non-master: @{ip}#@{int 30000 60000}
zone @{z}/IN: refused notify from non-master: @{ip}#@{int 30000 60000}
%thought ns1 got a new address last week, ns3 still knows the old one
$ ssh ns3.@{z} "sudo sed -i 's/primaries { [0-9.]*; }/primaries { @{ip}; }/' /etc/named.conf && sudo named-checkconf && sudo rndc reconfig"
%wait .8 1.8
$ exit
logout
Connection to ns1.@{z} closed.
%prompt
$ for r in 1.1.1.1 8.8.8.8 9.9.9.9; do dig www.@{z} @$r | grep -oE 'status: [A-Z]+|flags: [a-z ]+' | paste -sd' '; done
%pace .3
status: NOERROR flags: qr rd ra ad
status: NOERROR flags: qr rd ra ad
status: SERVFAIL flags: qr rd ra
%thought the last one still remembers the failure. couple of minutes
%think 60 95
$ «dig www.@{z} @9.9.9.9 | grep -oE 'status: [A-Z]+|flags: [a-z ]+' | paste -sd' '»
status: NOERROR flags: qr rd ra ad
%vim check-dnssec.sh
#!/bin/sh
# warn when a signature has less than five days left, on any name server
limit=$(date -u -d '+5 days' +%Y%m%d%H%M%S)
for z in "$@"; do
    for ns in $(dig +short NS "$z"); do
        end=$(dig +dnssec DNSKEY "$z" "@$ns" | awk '$4=="RRSIG"{print $9; exit}')
        [ "${end:-0}" -gt "$limit" ] || echo "$z on $ns: signature ends ${end:-never seen}"
    done
done
%end
$ sh check-dnssec.sh @{z} && echo fine
%wait .4 .9
fine
%notes
@{z}: signatures expired @{ago 2h %H:%M}, invisible for everyone with a checking resolver
keys were copied as root 16 days ago, named could not read them and stopped signing
second one: ns3 refused updates since ns1 got a new address. fixed
check-dnssec.sh runs from now on, warns five days ahead
%end
%shownotes
