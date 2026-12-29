#!/bin/sh
set -eu

# Restrict the override to this invocation and its children, including venvs.
test -r /opt/sqlite/lib/libsqlite3.so.0
export LD_LIBRARY_PATH="/opt/sqlite/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
exec python "$@"
