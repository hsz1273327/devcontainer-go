# syntax=docker/dockerfile:1.7

ARG BASE_REGISTRY=docker.io/library
ARG GO_VERSION=1.25

# Stage 1: Cross-compile gopls natively on the build host for fast multi-arch builds
FROM --platform=$BUILDPLATFORM ${BASE_REGISTRY}/golang:${GO_VERSION}-bookworm AS gopls-builder

ARG TARGETOS
ARG TARGETARCH
ARG GOPLS_VERSION=v0.21.1
ARG GOPROXY=https://proxy.golang.org,direct

ENV GOPROXY=${GOPROXY} \
    GOTOOLCHAIN=local \
    CGO_ENABLED=0

RUN set -eux; \
    GOOS="${TARGETOS}" GOARCH="${TARGETARCH}" go install "golang.org/x/tools/gopls@${GOPLS_VERSION}"; \
    mkdir -p /out; \
    if [ -f "/go/bin/${TARGETOS}_${TARGETARCH}/gopls" ]; then \
        cp "/go/bin/${TARGETOS}_${TARGETARCH}/gopls" /out/gopls; \
    else \
        cp "/go/bin/gopls" /out/gopls; \
    fi

# Stage 2: Final Go Dev Container image
FROM ${BASE_REGISTRY}/golang:${GO_VERSION}-bookworm

LABEL org.opencontainers.image.source="https://github.com/hsz1273327/devcontainer-go" \
      org.opencontainers.image.description="Multi-arch Go Dev Container image with golangci-lint, gopls, dlv, gh & tea for VS Code and workspace-mcp." \
      org.opencontainers.image.licenses="MIT"

ARG TARGETOS
ARG TARGETARCH
ARG APT_MIRROR=""
ARG GOLANGCI_LINT_VERSION=2.15.0
ARG DLV_VERSION=1.27.2
ARG GH_VERSION=2.106.1
ARG TEA_VERSION=0.11.0
ARG USERNAME=dev
ARG USER_UID=1000
ARG USER_GID=1000

# Layer 1: Core system packages, CGO/race dependencies, and search/CLI utilities
RUN set -eux; \
    if [ -n "${APT_MIRROR}" ]; then \
        if [ -f /etc/apt/sources.list.d/debian.sources ]; then \
            sed -i "s|http://deb.debian.org|${APT_MIRROR}|g; s|https://deb.debian.org|${APT_MIRROR}|g" /etc/apt/sources.list.d/debian.sources; \
        elif [ -f /etc/apt/sources.list ]; then \
            sed -i "s|http://deb.debian.org|${APT_MIRROR}|g; s|https://deb.debian.org|${APT_MIRROR}|g" /etc/apt/sources.list; \
        fi; \
    fi; \
    apt-get update; \
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        bash \
        ca-certificates \
        curl \
        fd-find \
        gcc \
        git \
        jq \
        libc6-dev \
        make \
        openssh-client \
        pkg-config \
        ripgrep \
        sudo \
        unzip; \
    ln -sf /usr/bin/fdfind /usr/local/bin/fd; \
    rm -rf /var/lib/apt/lists/*

# Layer 2: Repository CLIs (gh & tea) installed to /usr/local/bin
RUN set -eux; \
    curl -fsSL "https://github.com/cli/cli/releases/download/v${GH_VERSION}/gh_${GH_VERSION}_${TARGETOS}_${TARGETARCH}.tar.gz" -o /tmp/gh.tar.gz; \
    mkdir -p /tmp/gh; \
    tar -xzf /tmp/gh.tar.gz -C /tmp/gh; \
    install -m 0755 "/tmp/gh/gh_${GH_VERSION}_${TARGETOS}_${TARGETARCH}/bin/gh" /usr/local/bin/gh; \
    rm -rf /tmp/gh /tmp/gh.tar.gz; \
    curl -fsSL "https://dl.gitea.com/tea/${TEA_VERSION}/tea-${TEA_VERSION}-${TARGETOS}-${TARGETARCH}" -o /usr/local/bin/tea; \
    chmod 0755 /usr/local/bin/tea

# Layer 3: Go developer tools (golangci-lint, dlv, gopls) installed to /usr/local/bin
# Kept separate from GOPATH/bin so mounting /go or /go/pkg/mod never shadows preinstalled tools
RUN set -eux; \
    curl -fsSL "https://github.com/golangci/golangci-lint/releases/download/v${GOLANGCI_LINT_VERSION}/golangci-lint-${GOLANGCI_LINT_VERSION}-${TARGETOS}-${TARGETARCH}.tar.gz" -o /tmp/golangci-lint.tar.gz; \
    mkdir -p /tmp/golangci-lint; \
    tar -xzf /tmp/golangci-lint.tar.gz -C /tmp/golangci-lint; \
    find /tmp/golangci-lint -type f -name golangci-lint -exec install -m 0755 {} /usr/local/bin/golangci-lint \;; \
    rm -rf /tmp/golangci-lint /tmp/golangci-lint.tar.gz; \
    curl -fsSL "https://github.com/go-delve/delve/releases/download/v${DLV_VERSION}/dlv_${DLV_VERSION}_${TARGETOS}_${TARGETARCH}.tar.gz" -o /tmp/dlv.tar.gz; \
    mkdir -p /tmp/dlv; \
    tar -xzf /tmp/dlv.tar.gz -C /tmp/dlv; \
    find /tmp/dlv -type f -name dlv -exec install -m 0755 {} /usr/local/bin/dlv \;; \
    rm -rf /tmp/dlv /tmp/dlv.tar.gz

COPY --from=gopls-builder /out/gopls /usr/local/bin/gopls

# Layer 4: Non-root user, writable cache directories, and git safe.directory
ENV GOPATH=/go \
    GOMODCACHE=/go/pkg/mod \
    GOCACHE=/cache/go-build \
    GOLANGCI_LINT_CACHE=/cache/golangci-lint \
    PATH=/usr/local/go/bin:/usr/local/bin:/go/bin:/usr/sbin:/usr/bin:/sbin:/bin

RUN set -eux; \
    groupadd --gid "${USER_GID}" "${USERNAME}"; \
    useradd --uid "${USER_UID}" --gid "${USER_GID}" -m -s /bin/bash "${USERNAME}"; \
    echo "${USERNAME} ALL=(root) NOPASSWD:ALL" > "/etc/sudoers.d/${USERNAME}"; \
    chmod 0440 "/etc/sudoers.d/${USERNAME}"; \
    mkdir -p /go/pkg/mod /go/bin /cache/go-build /cache/golangci-lint /workspaces; \
    chown -R "${USER_UID}:${USER_GID}" /go /cache /workspaces

USER ${USERNAME}

RUN git config --global --add safe.directory '*'

WORKDIR /workspaces

CMD ["bash"]
