#!/usr/bin/env bash
# Exercise a self-contained npm package in a disposable container. Passing this
# check does not establish that the archive or its contents are safe to run.
set -euo pipefail

if [[ $# != 2 || -z $1 || $1 == -* ]]; then
  echo "Usage: bash scripts/npm-offline.sh LOCAL_IMAGE PACKAGE.tgz" >&2
  exit 2
fi
image=$1
archive=$2
if [[ $archive != *.tgz || ! -f $archive || -L $archive ]]; then
  echo "Expected a regular .tgz file" >&2
  exit 2
fi

# No bind mounts, Docker socket, AWS profile or host npm configuration. Never
# echo package-controlled npm diagnostics into the caller's terminal or CI.
# Disable Git Bash's automatic conversion of container paths on Windows.
MSYS_NO_PATHCONV=1 docker run --rm -i --pull=never --network=none --read-only \
  --user=1000:1000 --cap-drop=ALL --security-opt=no-new-privileges:true \
  --pids-limit=100 --memory=512m --memory-swap=512m --cpus=1 --ulimit nofile=512:512 \
  --tmpfs /tmp:rw,noexec,nosuid,nodev,size=128m,mode=1777 \
  -e HOME=/tmp/user -e npm_config_cache=/tmp/cache \
  -e npm_config_offline=true -e npm_config_ignore_scripts=true \
  -e npm_config_audit=false -e npm_config_fund=false \
  -w /tmp "$image" timeout -k 3s 45s bash -euc '
    # Enforce the size limit on the bytes actually received.
    limit=$((32 * 1024 * 1024))
    head -c "$((limit + 1))" > package.tgz
    if [[ ! -s package.tgz ]] || (( $(wc -c < package.tgz) > limit )); then
      echo "Expected a non-empty package of at most 32 MiB" >&2
      exit 2
    fi
    mkdir "$HOME" consumer
    cd consumer
    echo "{\"name\":\"consumer\",\"version\":\"1.0.0\",\"private\":true}" > package.json
    exec >/dev/null 2>&1
    npm install --ignore-scripts --offline ../package.tgz
    npm ci --ignore-scripts --offline
    npm ls --depth=0 --json
  ' < "$archive" || {
    echo "Offline npm check failed. Verify the archive, bundled dependencies and resource limits." >&2
    exit 1
  }
echo "Offline npm installation and clean reinstall passed."
