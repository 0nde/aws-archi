#!/usr/bin/env bash
set -euo pipefail

image=${1:?Pass the local AWS Archi image reference}
temporary=$(mktemp -d)
trap 'rm -rf "$temporary"' EXIT
mkdir "$temporary/package"
archive="$temporary/sample package.tgz"

cat > "$temporary/package/package.json" <<'JSON'
{"name":"archi-smoke","version":"1.0.0","scripts":{"postinstall":"exit 1"}}
JSON
tar -czf "$archive" -C "$temporary" package
bash scripts/npm-offline.sh "$image" "$archive"

expect_failure() {
  if bash scripts/npm-offline.sh "$image" "$1" 2>/dev/null; then
    echo "Unexpected success for $1" >&2
    exit 1
  fi
}

expect_failure "$temporary/package"
expect_failure "$temporary/missing.tgz"
printf 'invalid archive' > "$archive"
expect_failure "$archive"

# An unbundled dependency must not be fetched, even from a populated host cache.
cat > "$temporary/package/package.json" <<'JSON'
{"name":"archi-smoke","version":"1.0.0","dependencies":{"is-number":"7.0.0"}}
JSON
tar -czf "$archive" -C "$temporary" package
expect_failure "$archive"
