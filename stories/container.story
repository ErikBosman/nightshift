%title Container image
%about finding a private key in the layers of a container image
%group testing
%let tag = @{int 2 6}.@{int 0 14}.@{int 0 9}
%let img = registry.@{dom}/@{project}:@{tag}
%let l1 = hex 64
%let l2 = hex 64
%let l3 = hex 64
%let l4 = hex 64
%let l5 = hex 64
%let mb = int 18 64
%log image review @{project}:@{tag}
%cd ~/audit/images
$ cd audit/images && skopeo inspect docker://@{img} | jq '{Created, Architecture, Layers: (.Layers | length), Env}'
%wait .8 2
{
  "Created": "@{ago 9d %Y-%m-%dT%H:%M:%SZ}",
  "Architecture": "amd64",
  "Layers": 5,
  "Env": [
    "PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin",
    "NODE_ENV=production",
    "NPM_CONFIG_REGISTRY=https://npm.@{dom}/"
  ]
}
$ skopeo copy docker://@{img} oci:@{project}:@{tag}
Getting image source signatures
%pace .8
Copying blob @{l1} done   |
Copying blob @{l2} done   |
Copying blob @{l3} done   |
Copying blob @{l4} done   |
Copying blob @{l5} done   |
Copying config @{hex 64} done   |
Writing manifest to image destination
$ podman pull -q oci:@{project}:@{tag} && podman history --no-trunc --format '{{.Size}}\t{{.CreatedBy}}' @{project}:@{tag}
%wait 2 5
@{hex 64}
0B	CMD ["node" "server.js"]
0B	USER node
1.1kB	RUN /bin/sh -c rm -rf /root/.ssh /root/.npmrc
@{mb}.2MB	RUN /bin/sh -c npm ci --omit=dev && npm cache clean --force
4.1kB	COPY docker/ssh /root/.ssh
2.9MB	COPY . /app
0B	WORKDIR /app
163MB	/bin/sh -c #(nop) base layer
%thought copied in, then deleted in a later layer. that does not delete it
$ mkdir -p x && cd @{project} && for b in blobs/sha256/*; do tar tzf $b 2>/dev/null | grep -H --label=${b:13:12} -E 'ssh|npmrc|\.env|\.pem'; done
%cd ~/audit/images/@{project}
%wait 1 3
@{l3|.12}:root/.ssh/
@{l3|.12}:root/.ssh/config
@{l3|.12}:root/.ssh/id_ed25519
@{l3|.12}:root/.ssh/known_hosts
@{l2|.12}:app/.env.example
@{l5|.12}:root/.wh..ssh
@{l5|.12}:root/.wh..npmrc
$ tar xzf blobs/sha256/@{l3|.8}«@{l3}» -C ../x && cat ../x/root/.ssh/config
Host git.@{dom}
  User git
  IdentityFile /root/.ssh/id_ed25519
  StrictHostKeyChecking accept-new
$ ssh-keygen -yf ../x/root/.ssh/id_ed25519 | tee /tmp/k.pub
ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAI@{b64 43} build@ci-@{int 1 9}
%thought no passphrase. what can it open
$ ssh -T -o IdentitiesOnly=yes -i ../x/root/.ssh/id_ed25519 git@git.@{dom}
%wait .5 1.5
Welcome, build! You have read-write access to 41 repositories.
%thought read-WRITE. ok, this one goes out tonight
$ curl -s https://registry.@{dom}/v2/@{project}/tags/list | jq -r '.tags | length'
@{int 28 61}
$ for t in $(curl -s https://registry.@{dom}/v2/@{project}/tags/list | jq -r '.tags[]' | tail -8); do printf '%s ' $t; skopeo inspect docker://registry.@{dom}/@{project}:$t | jq -r --arg l sha256:@{l3} 'if .Layers | index($l) then "KEY" else "-" end'; done
%pace 1.2
@{int 1 2}.9.0 -
@{int 1 2}.9.3 -
@{tag}-rc1 @{red KEY}
@{tag}-rc2 @{red KEY}
@{tag} @{red KEY}
latest @{red KEY}
edge @{red KEY}
nightly @{red KEY}
$ ssh git.@{dom} "grep -F 'user=build' /var/log/gitd/access.log | awk '{print \$1, \$4, \$5}' | sort | uniq -c | sort -rn | head"
%wait .6 1.5
   4120 @{net}.61 git-upload-pack ok
    388 @{net}.61 git-receive-pack ok
     12 @{net}.62 git-upload-pack ok
%thought only the two build machines. nobody else used it, as far as the log goes back
$ podman run --rm @{project}:@{tag} sh -c 'id; ls -ld /app /app/server.js; find / -xdev -perm -4000 2>/dev/null'
%wait 1 2
uid=1000(node) gid=1000(node) groups=1000(node)
drwxr-xr-x 1 root root 4096 @{ago 9d %b %e %H:%M} /app
-rw-r--r-- 1 root root 2210 @{ago 9d %b %e %H:%M} /app/server.js
/usr/bin/chfn
/usr/bin/chsh
/usr/bin/gpasswd
/usr/bin/mount
/usr/bin/newgrp
/usr/bin/passwd
/usr/bin/su
/usr/bin/umount
%thought the rest is decent. not root, code not writable
$ cat ../../src/@{project}/Dockerfile | sed -n '1,14p'
FROM node:22-bookworm-slim
WORKDIR /app
COPY . /app
COPY docker/ssh /root/.ssh
RUN npm ci --omit=dev && npm cache clean --force
RUN rm -rf /root/.ssh /root/.npmrc
USER node
CMD ["node", "server.js"]
%vim ../fix.Dockerfile
# syntax=docker/dockerfile:1
FROM node:22-bookworm-slim AS deps
WORKDIR /app
COPY package.json package-lock.json ./
# the agent socket is only there during this one step
RUN --mount=type=ssh npm ci --omit=dev

FROM node:22-bookworm-slim
WORKDIR /app
COPY --from=deps /app/node_modules ./node_modules
COPY src ./src
COPY server.js ./
USER node
CMD ["node", "server.js"]
%end
$ eval $(ssh-agent) && ssh-add ~/.ssh/build_new && podman build -q --ssh default -f ../fix.Dockerfile -t @{project}:fixed ../../../src/@{project}
Agent pid @{int 20000 90000}
Identity added: /home/@{me}/.ssh/build_new (build@ci, @{now %Y-%m})
%wait 14 26
@{hex 64}
$ podman save --format oci-archive @{project}:fixed | tar xO --wildcards 'blobs/*' 2>/dev/null | strings | grep -c 'OPENSSH PRIVATE'
0
%notes
deploy key in layer @{l3|.12}, in 6 tags including latest. read-write on 41 repos
git log: only the build machines used it
done: key revoked @{now %H:%M}, new key is read-only and never enters the image
todo: delete the 6 tags, scan the other images for the same Dockerfile lines
%end
%cd ~/audit/images
$ cd .. && shred -u x/root/.ssh/id_ed25519 && rm -r x
%shownotes
