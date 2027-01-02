# syntax=docker/dockerfile:1@sha256:572cebbc2b15e6f84c077742952674889cb63cd5e9b80abdffcbe587b6f19183
FROM node:24-trixie-slim@sha256:fc3d17e5f2086c620cceb5410af6a7b1e44e6e3079865fbd991101784c896fe6 AS node

FROM golang:1.27-trixie@sha256:9e90ede802d84ae4c908cea5ebd9751386bd5c925d94e51c45b38844341e4e50 AS go-tools-base
ARG GO_LICENSES_VERSION=2.0.1
ARG GO_JOSE_VERSION=4.1.9
ARG GO_NET_VERSION=0.65.0
ENV GOTOOLCHAIN=local
RUN test "$(printf '%s\n' go1.27.4 "$(go env GOVERSION)" | sort -V | head -n1)" = go1.27.4
RUN --mount=type=cache,id=go-licenses-mod,target=/go/pkg/mod,sharing=locked \
    --mount=type=cache,id=go-licenses-build,target=/root/.cache/go-build,sharing=locked \
    GOBIN=/usr/local/bin go install "github.com/google/go-licenses/v2@v${GO_LICENSES_VERSION}"

FROM go-tools-base AS terraform-builder
ARG TERRAFORM_VERSION=1.17.3
ARG TERRAFORM_COMMIT=ae1d170d0a48b0b5f70666c43d6d190c9ca49b55
WORKDIR /src/terraform
RUN --mount=type=cache,id=terraform-go-mod,target=/go/pkg/mod,sharing=locked \
    --mount=type=cache,id=terraform-go-build,target=/root/.cache/go-build,sharing=locked \
    git init . \
    && git remote add origin https://github.com/hashicorp/terraform.git \
    && git fetch --depth 1 origin "${TERRAFORM_COMMIT}" \
    && git checkout --detach FETCH_HEAD \
    && go get "golang.org/x/net@v${GO_NET_VERSION}" \
    && GOFLAGS=-mod=readonly go mod download \
    && go mod verify \
    && CGO_ENABLED=0 GOFLAGS=-mod=readonly go build -trimpath -buildvcs=false \
      -ldflags="-s -w -X github.com/hashicorp/terraform/version.dev=no" \
      -o /terraform . \
    && /terraform version | head -n1 | grep -Fx "Terraform v${TERRAFORM_VERSION}" \
    && test "$(go version -m /terraform | head -n1 | awk '{print $2}')" = "$(go env GOVERSION)" \
    && go-licenses report . --ignore github.com/hashicorp/terraform > /terraform-go-licenses.csv

FROM go-tools-base AS tflint-builder
ARG TFLINT_VERSION=0.66.0
ARG TFLINT_COMMIT=682cb3563394ecef93f0974fc19588ba3a1afcdb
ARG TFLINT_REKOR_VERSION=1.6.6
WORKDIR /src/tflint
RUN --mount=type=cache,id=tflint-go-mod,target=/go/pkg/mod,sharing=locked \
    --mount=type=cache,id=tflint-go-build,target=/root/.cache/go-build,sharing=locked \
    git init . \
    && git remote add origin https://github.com/terraform-linters/tflint.git \
    && git fetch --depth 1 origin "${TFLINT_COMMIT}" \
    && git checkout --detach FETCH_HEAD \
    && cp go.mod /tmp/tflint.mod \
    && cp go.sum /tmp/tflint.sum \
    && go mod edit -modfile=/tmp/tflint.mod \
      "-require=golang.org/x/net@v${GO_NET_VERSION}" \
      "-require=github.com/sigstore/rekor@v${TFLINT_REKOR_VERSION}" \
      "-require=github.com/go-jose/go-jose/v4@v${GO_JOSE_VERSION}" \
    && go mod tidy -modfile=/tmp/tflint.mod \
    && go mod download -modfile=/tmp/tflint.mod \
    && go mod verify -modfile=/tmp/tflint.mod \
    && CGO_ENABLED=0 go build -mod=readonly -modfile=/tmp/tflint.mod -trimpath -ldflags="-s -w" -o /tflint . \
    && /tflint --version | grep -F "TFLint version ${TFLINT_VERSION}" \
    && test "$(go version -m /tflint | head -n1 | awk '{print $2}')" = "$(go env GOVERSION)" \
    && go version -m /tflint | grep -F github.com/sigstore/rekor | grep -F "v${TFLINT_REKOR_VERSION}" \
    && cp /tmp/tflint.mod go.mod \
    && cp /tmp/tflint.sum go.sum \
    && go-licenses report . --ignore github.com/terraform-linters/tflint > /tflint-go-licenses.csv

FROM go-tools-base AS terraform-docs-builder
ARG TERRAFORM_DOCS_COMMIT=d73141fa37317d84d924366385fb2a8552c0812b
WORKDIR /src/terraform-docs
RUN --mount=type=cache,id=terraform-docs-go-mod,target=/go/pkg/mod,sharing=locked \
    --mount=type=cache,id=terraform-docs-go-build,target=/root/.cache/go-build,sharing=locked \
    git init . \
    && git remote add origin https://github.com/terraform-docs/terraform-docs.git \
    && git fetch --depth 1 origin "${TERRAFORM_DOCS_COMMIT}" \
    && git checkout --detach FETCH_HEAD \
    && go get golang.org/x/crypto@v0.62.0 "golang.org/x/net@v${GO_NET_VERSION}" google.golang.org/grpc@v1.86.0 \
    && go mod verify \
    && CGO_ENABLED=0 go build -trimpath \
      -ldflags="-s -w -X github.com/terraform-docs/terraform-docs/internal/version.commit=${TERRAFORM_DOCS_COMMIT}" \
      -o /terraform-docs . \
    && go-licenses report . > /terraform-docs-go-licenses.csv

FROM go-tools-base AS terragrunt-builder
ARG TERRAGRUNT_VERSION=1.2.4
ARG TERRAGRUNT_COMMIT=b0230d614048a6e8a57391b7ae50338cc44e0fbf
WORKDIR /src/terragrunt
RUN --mount=type=cache,id=terragrunt-go-mod,target=/go/pkg/mod,sharing=locked \
    --mount=type=cache,id=terragrunt-go-build,target=/root/.cache/go-build,sharing=locked \
    git init . \
    && git remote add origin https://github.com/gruntwork-io/terragrunt.git \
    && git fetch --depth 1 origin "refs/tags/v${TERRAGRUNT_VERSION}:refs/tags/v${TERRAGRUNT_VERSION}" \
    && test "$(git rev-parse "refs/tags/v${TERRAGRUNT_VERSION}^{commit}")" = "${TERRAGRUNT_COMMIT}" \
    && git checkout --detach "${TERRAGRUNT_COMMIT}" \
    && go get "github.com/go-jose/go-jose/v4@v${GO_JOSE_VERSION}" \
      "golang.org/x/net@v${GO_NET_VERSION}" github.com/klauspost/compress@v1.21.0 \
    && go mod verify \
    && CGO_ENABLED=0 go build -mod=readonly -trimpath \
      -ldflags="-s -w -X github.com/gruntwork-io/terragrunt/internal/version.Version=v${TERRAGRUNT_VERSION}" \
      -o /terragrunt . \
    && go version -m /terragrunt | awk -v want="v${TERRAGRUNT_VERSION}" \
      '$1 == "mod" && $2 == "github.com/gruntwork-io/terragrunt" && ($3 == want || $3 == want "+dirty") { found=1 } END { exit !found }' \
    && go-licenses report . > /terragrunt-go-licenses.csv

FROM python:3.14-slim-trixie@sha256:6d1ef73b35eb9aa9e2e268517bc82e2e8ec7a74dbac397b46c70b020331084d0 AS python-base

FROM python-base AS native-builder
WORKDIR /tmp
# hadolint ignore=DL3008
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt/lists,sharing=locked \
    sed -i 's|^URIs: http://deb.debian.org/|URIs: https://deb.debian.org/|' /etc/apt/sources.list.d/debian.sources \
    && apt-get update && apt-get install -y --no-install-recommends \
        build-essential ca-certificates curl gettext libcurl4-gnutls-dev libexpat1-dev \
        libpcre2-dev libssl-dev openssl tcl unzip xz-utils zlib1g-dev

FROM native-builder AS git-builder
RUN --mount=type=bind,source=scripts/build-git.sh,target=/tmp/build-git.sh bash /tmp/build-git.sh

FROM native-builder AS sqlite-builder
RUN --mount=type=bind,source=scripts/build-sqlite.sh,target=/tmp/build-sqlite.sh bash /tmp/build-sqlite.sh

FROM python-base

ARG TARGETARCH
ARG USERNAME=devuser
ARG USER_UID=1000
ARG USER_GID=1000
ARG GH_VERSION=2.108.0
ARG AWS_CLI_VERSION=2.44.11
ARG NPM_VERSION=12.2.3
ARG GH_SHA256_AMD64=09e70fd99387e52be0194131aafbac111d3404970ccc0a936f77654bba5f691e
ARG GH_SHA256_ARM64=46bb1b078dc84ce817b6a14dc1eeb3e1d7c7e6c16f61a84b73ed8a2f4466df02
ARG AWS_CLI_SHA256_AMD64=0a301c0340efc9c099938a41205bd11c29df8e130716497551e6d69a0c41ff4b
ARG AWS_CLI_SHA256_ARM64=663700dbba5c4ec99927bf5b05e136d57f58914f5cf19df19837a0b567d5064b
ARG OH_MY_ZSH_COMMIT=632ed7fc4db05c69070e0aae261a16c0401ce89a
ARG ZSH_AUTOSUGGESTIONS_COMMIT=85919cd1ffa7d2d5412f6d3fe437ebdbeeec4fc5
ARG ZSH_SYNTAX_HIGHLIGHTING_COMMIT=13b4c687f026b2205836c889057e113a28c3b5fa

ARG DEBIAN_FRONTEND=noninteractive

ENV PATH="/home/${USERNAME}/.local/bin:/opt/git/bin:${PATH}" \
    PYTHONUNBUFFERED=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

LABEL org.opencontainers.image.title="AWS Architecture Development Environment" \
      org.opencontainers.image.description="Hardened multi-architecture AWS and IaC development image with a verifiable supply chain" \
      org.opencontainers.image.url="https://github.com/0nde/aws-archi" \
      org.opencontainers.image.documentation="https://github.com/0nde/aws-archi#readme" \
      org.opencontainers.image.source="https://github.com/0nde/aws-archi" \
      org.opencontainers.image.licenses="Apache-2.0"

# Keep immutable build outputs before the rolling runtime refresh boundary so
# scheduled rebuilds can reuse them while still refreshing all runtime layers.
COPY --from=node /usr/local/ /usr/local/
COPY --from=terraform-builder /terraform /usr/local/bin/terraform
COPY --from=tflint-builder /tflint /usr/local/bin/tflint
COPY --from=terraform-docs-builder /terraform-docs /usr/local/bin/terraform-docs
COPY --from=terragrunt-builder /terragrunt /usr/local/bin/terragrunt
COPY --from=terraform-builder /terraform-go-licenses.csv /usr/share/licenses/aws-archi/go-dependencies/
COPY --from=tflint-builder /tflint-go-licenses.csv /usr/share/licenses/aws-archi/go-dependencies/
COPY --from=terraform-docs-builder /terraform-docs-go-licenses.csv /usr/share/licenses/aws-archi/go-dependencies/
COPY --from=terragrunt-builder /terragrunt-go-licenses.csv /usr/share/licenses/aws-archi/go-dependencies/
COPY --from=git-builder /opt/git/ /opt/git/
COPY --from=sqlite-builder /opt/sqlite/ /opt/sqlite/
COPY --chmod=0755 scripts/python-sqlite.sh /usr/local/bin/python-sqlite
COPY tooling/python/aws_archi_xml.py /usr/local/lib/python3.14/site-packages/

# Debian package versions intentionally follow the patched Trixie repositories;
# pinning exact revisions here would prevent the weekly security rebuild from updating them.
# Select only openssh-client from backports for the 10.4+ host-key rekey fix.
ARG RUNTIME_REFRESH=stable
# hadolint ignore=DL3008
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt/lists,sharing=locked \
    test -n "${RUNTIME_REFRESH}" \
    && sed -i 's|^URIs: http://deb.debian.org/|URIs: https://deb.debian.org/|' /etc/apt/sources.list.d/debian.sources \
    && echo 'deb [signed-by=/usr/share/keyrings/debian-archive-keyring.gpg] https://deb.debian.org/debian trixie-backports main' > /etc/apt/sources.list.d/backports.list \
    && apt-get update \
    && apt-get upgrade -y \
    && apt-get install -y --no-install-recommends \
      bash-completion ca-certificates curl git jq less openssh-client/trixie-backports procps \
      shellcheck sudo unzip zsh \
    && groupadd --gid "${USER_GID}" "${USERNAME}" \
    && useradd --uid "${USER_UID}" --gid "${USER_GID}" --create-home --shell /usr/bin/zsh "${USERNAME}" \
    && printf '%s ALL=(root) NOPASSWD:ALL\n' "${USERNAME}" > "/etc/sudoers.d/${USERNAME}" \
    && chmod 0440 "/etc/sudoers.d/${USERNAME}"

# Install the remaining prebuilt release archive for the active architecture.
# Its upstream checksum is checked against the value maintained in this file.
RUN set -eux; \
    case "${TARGETARCH}" in \
      amd64) arch=amd64; gh_sha="${GH_SHA256_AMD64}" ;; \
      arm64) arch=arm64; gh_sha="${GH_SHA256_ARM64}" ;; \
      *) echo "Unsupported architecture: ${TARGETARCH}" >&2; exit 1 ;; \
    esac; \
    gh_archive="gh_${GH_VERSION}_linux_${arch}.tar.gz"; curl -fsSLo "/tmp/${gh_archive}" "https://github.com/cli/cli/releases/download/v${GH_VERSION}/${gh_archive}"; echo "${gh_sha}  /tmp/${gh_archive}" | sha256sum -c -; tar -xzf "/tmp/${gh_archive}" -C /tmp; install -m 0755 "/tmp/gh_${GH_VERSION}_linux_${arch}/bin/gh" /usr/local/bin/gh; rm -rf "/tmp/${gh_archive}" "/tmp/gh_${GH_VERSION}_linux_${arch}"

# AWS CLI is versioned and checked against the hashes maintained by the updater.
RUN set -eux; \
    case "${TARGETARCH}" in amd64) aws_arch=x86_64; aws_sha="${AWS_CLI_SHA256_AMD64}" ;; arm64) aws_arch=aarch64; aws_sha="${AWS_CLI_SHA256_ARM64}" ;; *) exit 1 ;; esac; \
    curl -fsSLo /tmp/awscliv2.zip "https://awscli.amazonaws.com/awscli-exe-linux-${aws_arch}-${AWS_CLI_VERSION}.zip"; \
    echo "${aws_sha}  /tmp/awscliv2.zip" | sha256sum -c -; \
    unzip -q /tmp/awscliv2.zip -d /tmp; /tmp/aws/install; rm -rf /tmp/aws /tmp/awscliv2.zip

COPY tooling/python/requirements-tools.txt /tmp/requirements-tools.txt
COPY tooling/node/package.json tooling/node/package-lock.json /opt/aws-cdk/

RUN --mount=type=cache,target=/root/.cache/pip,sharing=locked \
    --mount=type=cache,target=/root/.npm,sharing=locked \
    --mount=type=bind,source=tooling/npm-patches,target=/tmp/npm-patches,rw \
    python -m pip install --require-hashes -r /tmp/requirements-tools.txt \
    && npm install --global --ignore-scripts "npm@${NPM_VERSION}" \
    && npm ci --prefix /tmp/npm-patches --ignore-scripts --no-audit --no-fund \
    && node /tmp/npm-patches/apply.cjs \
    && npm ls --prefix /usr/local/lib/node_modules/npm --all --omit=dev >/dev/null \
    && npm ci --prefix /opt/aws-cdk --omit=dev --ignore-scripts \
    && ln -s /opt/aws-cdk/node_modules/.bin/cdk /usr/local/bin/cdk \
    && rm /tmp/requirements-tools.txt

COPY LICENSE NOTICE THIRD_PARTY_NOTICES.md SOURCE_OFFER.md /usr/share/licenses/aws-archi/
COPY third_party_licenses/ /usr/share/licenses/aws-archi/third_party/

USER ${USERNAME}
WORKDIR /home/${USERNAME}

RUN set -eux; \
    clone_at() { repo="$1" destination="$2" commit="$3"; git init "$destination"; git -C "$destination" remote add origin "$repo"; git -C "$destination" fetch --depth 1 origin "$commit"; git -C "$destination" checkout --detach FETCH_HEAD; rm -rf "$destination/.git"; }; \
    clone_at https://github.com/ohmyzsh/ohmyzsh.git .oh-my-zsh "${OH_MY_ZSH_COMMIT}"; \
    cp .oh-my-zsh/templates/zshrc.zsh-template .zshrc; \
    clone_at https://github.com/zsh-users/zsh-autosuggestions.git .oh-my-zsh/custom/plugins/zsh-autosuggestions "${ZSH_AUTOSUGGESTIONS_COMMIT}"; \
    clone_at https://github.com/zsh-users/zsh-syntax-highlighting.git .oh-my-zsh/custom/plugins/zsh-syntax-highlighting "${ZSH_SYNTAX_HIGHLIGHTING_COMMIT}"; \
    plugins='plugins=(git aws terraform node npm python pip gh zsh-autosuggestions zsh-syntax-highlighting)'; \
    sed -i "s/^plugins=(git)$/$plugins/" .zshrc; \
    grep -Fxq "$plugins" .zshrc

CMD ["sleep", "infinity"]
