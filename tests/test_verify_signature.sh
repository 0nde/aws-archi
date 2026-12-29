#!/usr/bin/env bash
set -euo pipefail

export CERTIFICATE_IDENTITY=https://example.com/image.yml@refs/tags/v1.0.7
ref="registry.example.com/test@sha256:$(printf '%064d' 1)"

# Exercise the exact publication script without a registry or real delays.
cosign() {
  [[ "$*" == "verify $ref --certificate-identity $CERTIFICATE_IDENTITY --certificate-oidc-issuer https://token.actions.githubusercontent.com" ]] || exit 99
  echo verify >&2
  attempts=$((attempts + 1))
  (( attempts >= succeed_on ))
}
sleep() { echo "sleep $1" >&2; }

verify() (
  local attempts=0 succeed_on=$1
  source scripts/verify-signature.sh "$ref"
)

[[ "$(verify 1 2>&1)" == verify ]]
[[ "$(verify 3 2>&1)" == $'verify\nsleep 5\nverify\nsleep 10\nverify' ]]
if output=$(verify 7 2>&1); then
  echo "Unexpected verification success" >&2
  exit 1
fi
[[ "$output" == *"Could not verify the signature for $ref" ]]
