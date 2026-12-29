#!/usr/bin/env bash
set -euo pipefail

# Use canonical source, not the pre-generated amalgamation. UPDATE/DELETE LIMIT
# must be enabled while generating the parser as well as when compiling it.
source_dir=sqlite-src-3550000
sha3=1f452f4ec87773effe57e6cb21a437383b90837d4ad68873de3cecca3c193f0f
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"
curl -fsSL --retry 3 --proto '=https' "https://sqlite.org/2026/$source_dir.zip" -o sqlite.zip
test "$(openssl dgst -sha3-256 -r sqlite.zip | cut -d ' ' -f1)" = "$sha3"
unzip -q sqlite.zip
cd "$source_dir"
./configure --disable-tcl --enable-update-limit
make -s -j4 sqlite3.c

# Keep Trixie's extensions and limits, including session support and FTS5.
# Do not register this private library with ldconfig.
mkdir -p /opt/sqlite/lib
gcc -O2 -fPIC -shared -Wl,-soname,libsqlite3.so.0 -Wl,-z,relro,-z,now -fstack-protector-strong \
    -DSQLITE_ENABLE_FTS3 -DSQLITE_ENABLE_FTS3_PARENTHESIS -DSQLITE_ENABLE_FTS3_TOKENIZER \
    -DSQLITE_ENABLE_FTS4 -DSQLITE_ENABLE_FTS5 -DSQLITE_ENABLE_COLUMN_METADATA \
    -DSQLITE_ENABLE_DBPAGE_VTAB -DSQLITE_ENABLE_DBSTAT_VTAB -DSQLITE_ENABLE_STMTVTAB \
    -DSQLITE_ENABLE_MATH_FUNCTIONS -DSQLITE_ENABLE_SESSION -DSQLITE_ENABLE_PREUPDATE_HOOK \
    -DSQLITE_ENABLE_RTREE -DSQLITE_ENABLE_UNLOCK_NOTIFY -DSQLITE_ENABLE_UPDATE_DELETE_LIMIT \
    -DSQLITE_SECURE_DELETE -DSQLITE_LIKE_DOESNT_MATCH_BLOBS -DSQLITE_SOUNDEX -DSQLITE_USE_URI \
    -DSQLITE_ALLOW_ROWID_IN_VIEW -DSQLITE_MAX_VARIABLE_NUMBER=250000 -DSQLITE_MAX_FUNCTION_ARG=127 \
    -DSQLITE_DEFAULT_SECTOR_SIZE=4096 -DSQLITE_ENABLE_LOAD_EXTENSION -DHAVE_ISNAN \
    -DSQLITE_MAX_MMAP_SIZE=0x7fff0000 -DSQLITE_MAX_DEFAULT_PAGE_SIZE=32768 \
    -o /opt/sqlite/lib/libsqlite3.so.0 sqlite3.c -lpthread -ldl -lm
