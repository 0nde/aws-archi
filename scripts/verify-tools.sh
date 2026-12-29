#!/usr/bin/env bash
set -euo pipefail

commands=(
  aws cdk cfn-lint curl gh git jq node npm pip pylint python shellcheck
  ssh terraform terraform-docs terragrunt tflint zsh
)
for command in "${commands[@]}"; do
  command -v "$command" >/dev/null || { echo "missing: $command" >&2; exit 1; }
done

# These tools were intentionally removed because their current distributions
# carry critical vulnerabilities or obsolete dependency trees.
removed_commands=(cdk-nag cfn_nag_scan sentinel trivy)
for command in "${removed_commands[@]}"; do
  ! command -v "$command" >/dev/null || { echo "unexpected vulnerable tool: $command" >&2; exit 1; }
done

terraform version
terragrunt --version
tflint --version
terraform-docs --version
aws --version
cdk --version
gh --version
node --version
npm --version
python --version
python -m pip --version
python -m pylint --version
cfn-lint --version
ssh -V
# Keep the fixes for CVE-2026-60002 and CVE-2026-106583.
dpkg --compare-versions "$(dpkg-query -W -f='${Version}' openssh-client)" ge '1:10.6'

# Regression checks for CVE-2026-42504 and CVE-2026-48702. Go binaries retain
# their toolchain and module build information even when stripped.
for binary in /usr/local/bin/terraform /usr/local/bin/tflint; do
  ! grep -aqE 'go1\.25\.10|go1\.26\.3' "$binary" || {
    echo "vulnerable Go toolchain embedded in $binary" >&2
    exit 1
  }
done
! grep -aq $'github.com/sigstore/rekor\tv1.5.0' /usr/local/bin/tflint || {
  echo "vulnerable Rekor v1.5.0 embedded in tflint" >&2
  exit 1
}

test "$(id -un)" = "devuser"
sudo -n true
python -m pip check
npm list --prefix /opt/aws-cdk --omit=dev >/dev/null
npm list --global --depth=0 --json | jq -e '(.dependencies // {}) | has("cdk-nag") | not' >/dev/null

mapfile -t terraform_licenses < <(
  find /usr/share/licenses/aws-archi/third_party \
    -maxdepth 2 -type f -path '*/terraform-[0-9]*/LICENSE' -print
)
test "${#terraform_licenses[@]}" -eq 1
test -f "${terraform_licenses[0]}"
test -f /usr/share/licenses/aws-archi/LICENSE
test -f /usr/share/licenses/aws-archi/NOTICE
test -f /usr/share/licenses/aws-archi/THIRD_PARTY_NOTICES.md
test -s /usr/share/licenses/aws-archi/go-dependencies/terraform-go-licenses.csv
test -s /usr/share/licenses/aws-archi/go-dependencies/tflint-go-licenses.csv
test -s /usr/share/licenses/aws-archi/go-dependencies/terraform-docs-go-licenses.csv
test -s /usr/share/licenses/aws-archi/go-dependencies/terragrunt-go-licenses.csv

temporary="$(mktemp -d)"
trap 'rm -rf "$temporary"' EXIT

# Exercise npm's bundled glob, minimatch, tar and selector parser offline.
(
  export npm_config_offline=true npm_config_audit=false npm_config_fund=false
  cd "$temporary"
  mkdir package consumer
  printf '%s\n' '{"name":"archi-smoke","version":"1.0.0","files":["lib/*.js"]}' > package/package.json
  mkdir package/lib
  echo 'module.exports = 42' > package/lib/test.js
  npm pack ./package --ignore-scripts --silent
  cd consumer
  echo '{"name":"consumer","version":"1.0.0","private":true}' > package.json
  npm install --ignore-scripts ../archi-smoke-1.0.0.tgz
  npm ci --ignore-scripts
  npm query '[name=archi-smoke]' | jq -e 'length == 1 and .[0].version == "1.0.0"' >/dev/null
  node -e 'if (require("archi-smoke/lib/test") !== 42) process.exit(1)'
)

cat >"$temporary/main.tf" <<'EOF'
terraform {
  required_version = ">= 1.0"
}

variable "example" {
  type    = string
  default = "ok"
}
EOF
terraform -chdir="$temporary" init -backend=false -input=false >/dev/null
terraform -chdir="$temporary" validate >/dev/null
terraform-docs markdown table "$temporary" >/dev/null

cat >"$temporary/template.yaml" <<'EOF'
AWSTemplateFormatVersion: '2010-09-09'
Resources:
  ExampleQueue:
    Type: AWS::SQS::Queue
EOF
cfn-lint "$temporary/template.yaml"

cat >"$temporary/check.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' ok
EOF
shellcheck "$temporary/check.sh"

python - <<'PY'
import sys
import cfnlint
import pylint

assert sys.version_info[:2] == (3, 14)
assert cfnlint.__package__ == "cfnlint"
assert pylint.__package__ == "pylint"
PY
node -e 'if (process.versions.node.split(".")[0] !== "24") process.exit(1)'
test_dir="$(dirname "$0")"
bash "$test_dir/verify-git.sh"
python "$test_dir/verify-sqlite.py"
python -I "$test_dir/verify-xml.py"
zsh -ic 'test -n "$ZSH_VERSION" && test -d "$ZSH" && (( $+functions[_zsh_autosuggest_start] && $+functions[_zsh_highlight] ))'
test -d /home/devuser/.oh-my-zsh/custom/plugins/zsh-autosuggestions
test -d /home/devuser/.oh-my-zsh/custom/plugins/zsh-syntax-highlighting
