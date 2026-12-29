#!/usr/bin/env bash
set -euo pipefail

# Registries can expose a newly pushed index before its signature is readable.
# Retry reads only. Never sign twice or relax the expected identity.
for delay in 0 5 10 20 40 60; do
  if (( delay )); then
    sleep "$delay"
  fi
  if cosign verify "$1" --certificate-identity "${CERTIFICATE_IDENTITY:?}" \
      --certificate-oidc-issuer https://token.actions.githubusercontent.com >/dev/null; then
    exit 0
  fi
done
echo "Could not verify the signature for $1" >&2
exit 1
