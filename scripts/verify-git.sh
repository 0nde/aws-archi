#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C GIT_CONFIG_GLOBAL=/dev/null
export GIT_AUTHOR_NAME=Test GIT_AUTHOR_EMAIL=test@example.invalid
export GIT_COMMITTER_NAME=Test GIT_COMMITTER_EMAIL=test@example.invalid
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
cd "$temp"
git --version --build-options
test "$(command -v git)" = /opt/git/bin/git
test -s /opt/git/share/doc/git/COPYING
test "$(git var GIT_CONFIG_SYSTEM)" = /etc/gitconfig
test "$(git --version)" = "git version 2.50.2"
test "$(git --exec-path)" = /opt/git/lib/git-core
test -x "$(git --exec-path)/git-remote-https"
test -x "$(git --exec-path)/git-subtree"
git init -q -b main source
cd source
echo test > readme
git add readme
git commit -qm base
git switch -qc topic
echo feature > feature
git add feature
git commit -qm feature
git switch -q main
git merge --no-ff topic -qm merge
git grep -P '^fea' -- feature
git archive --format=tar HEAD | tar -tf - | grep -Fx feature
git ls-remote . HEAD
git clone -q --bare . ../remote.git
git clone -q file://"$temp"/remote.git ../consumer
git -C ../consumer fsck --full
git worktree add -q --detach ../tree HEAD
git diff --exit-code HEAD
git init -q ../import
git fast-export --all | git -C ../import fast-import --quiet
test "$(git rev-parse HEAD)" = "$(git -C ../import rev-parse refs/heads/main)"
git -C ../consumer -c protocol.file.allow=always submodule add -q "$temp/source" dep
git -C ../consumer submodule status
/usr/bin/git --list-cmds=main | sort -u >../stock
git --list-cmds=main | sort -u >../candidate
comm -23 ../stock ../candidate >../missing
if [[ -s ../missing ]]; then
    cat ../missing >&2
    exit 1
fi
/usr/bin/git -C ../consumer fsck --full
echo 'Git smoke tests passed'
