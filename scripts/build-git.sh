#!/usr/bin/env bash
set -euo pipefail

# These are the upstream archives listed in kernel.org's git/sha256sums.asc.
version=2.50.2
sha256=b9d6be0e286803466f998ced664566de3368534eca7eda6d5d9358e40f55c151
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"
curl -fsSL --retry 3 "https://www.kernel.org/pub/software/scm/git/git-$version.tar.xz" -o git.tar.xz
echo "$sha256  git.tar.xz" | sha256sum -c -
tar -xJf git.tar.xz --strip-components=1

# Keep /etc/gitconfig and put the matching helpers, Perl modules and templates
# under the same prefix. Do not overwrite any dpkg-managed paths.
cat >config.mak <<'EOF'
prefix = /opt/git
sysconfdir = /etc
gitexecdir = /opt/git/lib/git-core
NO_TCLTK = YesPlease
USE_LIBPCRE = YesPlease
NO_INSTALL_HARDLINKS = YesPlease
CC = gcc
CFLAGS = -O2 -D_FORTIFY_SOURCE=2 -fstack-protector-strong
LDFLAGS = -Wl,-z,relro,-z,now
EOF
make -s -j4 install
make -s -C contrib/subtree prefix=/opt/git gitexecdir=/opt/git/lib/git-core install
install -Dm644 COPYING /opt/git/share/doc/git/COPYING
test "$(/opt/git/bin/git --version)" = "git version $version"
