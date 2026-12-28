%title SSH certificates
%about replacing hundreds of old SSH keys by certificates
%group systems
%let n = int 310 890
%let hosts = int 34 70
%log get rid of authorized_keys, for good this time
%cd ~/ansible
$ cd ansible && ansible all -i inventory/production -m shell -a "cat /home/*/.ssh/authorized_keys /root/.ssh/authorized_keys 2>/dev/null | grep -v '^#'" --become -o > /tmp/keys.txt; grep -oE 'ssh-(rsa|ed25519|dss) [A-Za-z0-9+/=]+' /tmp/keys.txt | wc -l
%wait 6 12
@{n}
$ grep -oE 'ssh-(rsa|ed25519|dss) [A-Za-z0-9+/=]+' /tmp/keys.txt | sort | uniq -c | sort -rn | awk '{print $1, $2, substr($3, length($3)-7)}' | head -6
     @{hosts} ssh-ed25519 @{b64 8}
     @{int 28 33} ssh-rsa @{b64 8}
     @{int 20 27} ssh-rsa @{b64 8}
     @{int 12 19} ssh-ed25519 @{b64 8}
      @{int 6 11} ssh-dss @{b64 8}
      @{int 2 5} ssh-rsa @{b64 8}
%thought dss. in @{now %Y}. whose are they all
$ grep -oE '[a-z.]+@[a-zA-Z0-9.-]+' /tmp/keys.txt | cut -d@ -f1 | sort -u > owners.txt; comm -23 owners.txt <(ldapsearch -LLL -x '(uid=*)' uid | awk '/^uid:/{print $2}' | sort) | paste -sd' ' | fold -sw 90
%wait 1 3
backup-old deploy @{pick j.vandale;r.knight;t.archer} m.flint nagios s.harker temp test upload vagrant
%thought ten owners that do not exist any more. people who left can still get in. enough
%thought plan: one signing key, short certificates, and the servers trust the signer
$ ssh ca01.@{dom}
%wait .5 1.3
%prompt [@{me}@ca01 ~]$
$ sudo -u ca ssh-keygen -t ed25519-sk -O resident -O verify-required -f /srv/ca/user_ca -C 'user ca @{now %Y}'
%secret [sudo] password for @{me}:
Generating public/private ed25519-sk key pair.
You may need to touch your authenticator to authorize key generation.
%secret Enter PIN for authenticator:
%wait 3 7
Your identification has been saved in /srv/ca/user_ca
Your public key has been saved in /srv/ca/user_ca.pub
The key fingerprint is:
SHA256:@{b64 43} user ca @{now %Y}
%thought lives on a hardware key. a copy of this disk is worth nothing
$ sudo -u ca ssh-keygen -t ed25519 -N '' -q -f /srv/ca/host_ca -C 'host ca @{now %Y}' && ls /srv/ca
host_ca  host_ca.pub  user_ca  user_ca.pub
$ exit
logout
Connection to ca01.@{dom} closed.
%prompt
$ ssh-keygen -q -t ed25519 -f ~/.ssh/id_night -N '' && ssh ca01.@{dom} "sign-user --principals ops --hours 10" < ~/.ssh/id_night.pub > ~/.ssh/id_night-cert.pub
%wait 4 8
$ ssh-keygen -Lf ~/.ssh/id_night-cert.pub
/home/@{me}/.ssh/id_night-cert.pub:
        Type: ssh-ed25519-cert-v01@openssh.com user certificate
        Public key: ED25519-CERT SHA256:@{b64 43}
        Signing CA: SK-ED25519 SHA256:@{b64 43} (using sk-ssh-ed25519@openssh.com)
        Key ID: "@{me}@@{now %Y-%m-%d}"
        Serial: @{int 1 20}
        Valid: from @{now %Y-%m-%dT%H:%M:%S} to @{at @{epoch 1s} 36000 %Y-%m-%dT%H:%M:%S}
        Principals:
                ops
        Critical Options: (none)
        Extensions:
                permit-pty
%thought ten hours. a stolen laptop is no problem by tomorrow
%vim roles/ssh/tasks/main.yml
- name: Trust the signer of user certificates
  ansible.builtin.copy:
    src: user_ca.pub
    dest: /etc/ssh/user_ca.pub
    mode: "0644"

- name: Which group may log in as which user
  ansible.builtin.copy:
    content: "{{ item.value | join('\n') }}\n"
    dest: "/etc/ssh/principals/{{ item.key }}"
    mode: "0644"
  loop: "{{ ssh_principals | dict2items }}"

- name: Settings
  ansible.builtin.copy:
    content: |
      TrustedUserCAKeys /etc/ssh/user_ca.pub
      AuthorizedPrincipalsFile /etc/ssh/principals/%u
      HostCertificate /etc/ssh/ssh_host_ed25519_key-cert.pub
      AuthorizedKeysFile {{ ssh_old_keys | ternary('.ssh/authorized_keys', 'none') }}
      PasswordAuthentication no
      PermitRootLogin no
    dest: /etc/ssh/sshd_config.d/10-certificates.conf
    validate: /usr/sbin/sshd -t -f %s
  notify: reload sshd
%end
$ cat group_vars/all/ssh.yml
ssh_old_keys: true
ssh_principals:
  deploy: [ops, ci]
  @{me}: [ops]
%thought old keys stay on for now. never saw off the branch before you sit on the other one
$ ansible-playbook -i inventory/staging site.yml --tags ssh | tail -4
%wait 14 25
PLAY RECAP *********************************************************************
stg-db01.@{dom|<24} : ok=5    @{yellow changed=4}    unreachable=0    failed=0
stg-web01.@{dom|<23} : ok=5    @{yellow changed=4}    unreachable=0    failed=0
$ ssh -o IdentitiesOnly=yes -i ~/.ssh/id_night deploy@stg-web01.@{dom} 'id -un; sudo journalctl -u sshd -n 1 -o cat'
%wait .5 1.4
deploy
Accepted publickey for deploy from @{vpnip} port @{int 33000 60000} ssh2: ED25519-CERT SHA256:@{b64 20} ID @{me}@@{now %Y-%m-%d} (serial @{int 1 20}) CA SK-ED25519
%thought and the log finally says who it was, not just "deploy"
$ ansible-playbook -i inventory/production site.yml --tags ssh | grep -E 'fatal|unreachable=[1-9]|failed=[1-9]' || echo all fine
%wait 50 80
all fine
$ echo "@cert-authority *.@{dom} $(ssh ca01.@{dom} cat /srv/ca/host_ca.pub)" > ~/.ssh/known_hosts.new && ssh -o UserKnownHostsFile=~/.ssh/known_hosts.new -i ~/.ssh/id_night web02.@{dom} true && echo trusted, no question asked
%wait .8 2
trusted, no question asked
%thought now wait two weeks and count who still uses an old key. staging can go first
$ ansible-playbook -i inventory/staging site.yml --tags ssh -e ssh_old_keys=false | tail -1
%wait 12 20
stg-web01.@{dom|<23} : ok=5    @{yellow changed=1}    unreachable=0    failed=0
$ ssh -o IdentitiesOnly=yes -i ~/.ssh/id_ed25519 deploy@stg-web01.@{dom}
%wait .4 1
deploy@stg-web01.@{dom}: Permission denied (publickey).
%thought never been so happy with that line
$ ansible all -i inventory/production --become -m shell -a "for u in @{pick j.vandale;r.knight;t.archer} m.flint s.harker; do sed -i \"/ \$u@/d\" /home/*/.ssh/authorized_keys; done; true" -o | grep -c CHANGED
%wait 6 11
@{hosts}
$ rm /tmp/keys.txt owners.txt && git add roles/ssh && git commit -qm 'ssh: certificates, old keys still allowed in production' && git push -q
%wait 1 2.5
%notes
@{n} loose keys on @{hosts} servers, three people who left could still log in. those are out
certificates work everywhere, valid for ten hours, signed with a hardware key
staging accepts nothing else. production follows after two weeks of counting
write down: what do we do when ca01 is broken. console password in the safe
%end
%shownotes
