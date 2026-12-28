%title Build pipeline
%about checking who can really change what we release
%group defense
%let repo = @{org}/@{project}
%let sha = hex 40
%let n = int 28 70
%log review of the build pipeline of @{repo}
%cd ~/audit/ci
$ mkdir -p audit/ci && cd $_ && gh repo clone @{repo} -- -q && cd @{project} && ls .github/workflows
%cd ~/audit/ci/@{project}
%wait 2 4
deploy.yml  labels.yml  nightly.yml  release.yml  test.yml
$ zizmor --quiet .github/workflows 2>&1 | grep -E '^(error|warning)' | sort | uniq -c | sort -rn
%wait 2 5
     @{int 14 26} warning[unpinned-uses]: unpinned action reference
      5 warning[excessive-permissions]: overly broad permissions
      2 @{red error[template-injection]: code injection via template expansion}
      1 @{red error[dangerous-triggers]: use of fundamentally insecure workflow trigger}
%thought the three red ones first
$ cat .github/workflows/labels.yml
name: labels
on:
  pull_request_target:
    types: [opened, edited]

jobs:
  label:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          ref: ${{ github.event.pull_request.head.sha }}
      - run: ./scripts/label.sh "${{ github.event.pull_request.title }}"
        env:
          GH_TOKEN: ${{ secrets.BOT_TOKEN }}
%thought oh dear. pull_request_target runs with our secrets, and then it checks out the code of a stranger and runs a script from it
%thought and the title goes straight into a shell. two doors in one file of fourteen lines
$ gh api repos/@{repo} --jq '.private, .visibility'; gh secret list
%wait .8 2
false
public
NAME                 UPDATED
BOT_TOKEN            about @{int 1 3} years ago
DEPLOY_KEY           about @{int 1 3} years ago
NPM_TOKEN            about 1 year ago
SIGNING_KEY          about 2 years ago
%thought public repository. everybody with an account could have opened that pull request. did somebody
$ gh pr list --state all --limit 500 --json number,author,title,createdAt -q '.[] | [.number, .author.login, .createdAt[:10], .title] | @tsv' | grep -E '\$\(|`|;|\|\|' | wc -l
%wait 2 4
0
$ gh run list --workflow labels.yml --limit 400 --json headBranch,actor,event,createdAt,databaseId > runs.json; jq length runs.json; jq -r '.[].actor.login' runs.json | sort | uniq -c | sort -rn | head -6
%wait 3 6
@{int 210 390}
    @{int 60 99} @{u2|.8}
    @{int 40 59} @{u4|.8}
    @{int 20 39} dependabot[bot]
     @{int 5 12} @{u7|.8}
      1 @{pick typofixer;docs-helper;readme-gnome}-@{int 10 99}
      1 @{pick kstrand;mvidal;oduya}
%thought two outsiders, once each. read what they changed
$ for p in $(gh pr list --state all --author '@{pick typofixer;docs-helper;readme-gnome}' --json number -q '.[].number') @{int 200 700}; do gh pr diff $p --name-only; done
%wait 2 4
README.md
docs/install.md
docs/install.md
%thought two typing errors. real ones, bless them. scripts/ not touched. so nobody was here before us
%thought what could BOT_TOKEN do
$ gh api /repos/@{repo}/actions/permissions/workflow; GH_TOKEN=$(pass show ci/bot) gh api -i /user 2>/dev/null | grep -i x-oauth-scopes
%wait 1 2.5
{"default_workflow_permissions":"@{red write}","can_approve_pull_request_reviews":true}
X-Oauth-Scopes: admin:org, repo, workflow, write:packages
%thought admin:org. for putting a label on something
$ sed -n '1,40p' .github/workflows/release.yml
name: release
on:
  push:
    tags: ["v*"]

jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: some-user/setup-tool@master
      - run: make dist
      - run: echo "${{ secrets.SIGNING_KEY }}" | base64 -d > key && make sign KEY=key
      - uses: another-user/upload-release@v1
        with:
          files: dist/*
%thought setup-tool@master from one unknown person. whatever that person pushes tonight, signs our release tomorrow
$ gh api repos/some-user/setup-tool --jq '.pushed_at, .stargazers_count, .archived'
%wait .8 1.8
@{ago 800d %Y-%m-%dT%H:%M:%SZ}
11
false
$ grep -rhoE 'uses: [^ ]+' .github/workflows | sort | uniq -c | sort -rn
      @{int 5 9} uses: actions/checkout@v4
      3 uses: actions/setup-node@v4
      2 uses: some-user/setup-tool@master
      1 uses: another-user/upload-release@v1
      1 uses: docker/build-push-action@v6
%vim .github/workflows/labels.yml
name: labels
on:
  # runs without secrets, and with the code of this repository only
  pull_request:
    types: [opened, edited]

permissions: {}

jobs:
  label:
    runs-on: ubuntu-latest
    permissions:
      pull-requests: write
    steps:
      - uses: actions/checkout@@{sha} # v4.2.2
        with:
          persist-credentials: false
      - run: ./scripts/label.sh "$TITLE"
        env:
          TITLE: ${{ github.event.pull_request.title }}
          GH_TOKEN: ${{ github.token }}
%end
%vim .github/workflows/release.yml
name: release
on:
  push:
    tags: ["v*"]

permissions: {}

jobs:
  build:
    runs-on: ubuntu-latest
    permissions:
      contents: read
    steps:
      - uses: actions/checkout@@{sha} # v4.2.2
        with:
          persist-credentials: false
      - run: make tools dist
      - uses: actions/upload-artifact@@{hex 40} # v4.6.0
        with:
          name: dist
          path: dist/

  publish:
    needs: build
    runs-on: ubuntu-latest
    environment: release            # somebody has to press a button here
    permissions:
      contents: write
      id-token: write               # short-lived signature, no key to steal
    steps:
      - uses: actions/download-artifact@@{hex 40} # v4.1.9
      - run: cosign sign-blob --yes --bundle dist/checksums.sig dist/checksums.txt
      - run: gh release create "$GITHUB_REF_NAME" dist/*
        env:
          GH_TOKEN: ${{ github.token }}
%end
$ zizmor --quiet .github/workflows 2>&1 | grep -E '^(error|warning)' | sort | uniq -c
%wait 2 5
     @{int 4 9} warning[unpinned-uses]: unpinned action reference
$ pinact run && zizmor --quiet .github/workflows && echo clean
%wait 4 8
clean
$ git switch -qc safer-pipeline && git commit -qam 'ci: least privilege, pinned actions, no secrets for strangers' && git push -qu origin HEAD && gh pr create --fill --reviewer @{u2|.8}
%wait 3 6
https://git.@{dom}/@{repo}/pull/@{int 700 900}
$ gh api -X PUT /repos/@{repo}/actions/permissions/workflow -f default_workflow_permissions=read -F can_approve_pull_request_reviews=false && gh secret delete BOT_TOKEN
%wait 1.5 3
@{green ✓} Deleted Actions secret BOT_TOKEN from @{repo}
%notes
labels.yml let anyone with an account run code with our secrets. for about two years. no sign of abuse
bot token had admin:org. deleted, not needed at all
release: actions pinned, signing without a stored key, and a person has to approve
still to do: replace the three other secrets, they were within reach. check the other @{n} repositories
%end
%cd ~/audit/ci
$ cd ..
%shownotes
