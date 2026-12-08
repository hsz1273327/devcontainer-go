# devcontainer-go

[![Verify Image](https://github.com/hsz1273327/devcontainer-go/actions/workflows/verify.yml/badge.svg)](https://github.com/hsz1273327/devcontainer-go/actions/workflows/verify.yml)
[![Release](https://github.com/hsz1273327/devcontainer-go/actions/workflows/release.yml/badge.svg)](https://github.com/hsz1273327/devcontainer-go/actions/workflows/release.yml)

**English** | [简体中文](#简体中文)

Standardized, lightweight, reproducible multi-architecture (`linux/amd64`, `linux/arm64`) Go Dev Container base image built on `golang:1.25-bookworm`. Designed for [`hsz1273327/workspace-mcp`](https://github.com/hsz1273327/workspace-mcp), VS Code Dev Containers, `devcontainer` CLI, and general Go backend services.

---

## Features & Included Tools

| Category | Tool / Component | Default Version / Notes |
| :--- | :--- | :--- |
| **Go Toolchain** | `go`, `gofmt`, `go vet` | `1.25.x` (`ARG GO_VERSION=1.25`) |
| **Go Dev Tools** | `golangci-lint`, `gopls`, `dlv` | `2.15.0`, `v0.21.1`, `1.27.2` (installed in `/usr/local/bin`) |
| **CGO / Race** | `gcc`, `libc6-dev`, `pkg-config`, `make` | Ready for `go test -race ./...` and CGO builds |
| **Local Git** | `git`, `openssh-client` | Global `safe.directory '*'`; supports `-buildvcs`, VS Code Git, and `GOPRIVATE` |
| **Search & CLI** | `ripgrep` (`rg`), `fd`, `jq`, `curl`, `unzip`, `bash` | Preinstalled for fast code search and scripting |
| **User & Cache** | Non-root `dev` (`1000:1000`), passwordless `sudo` | Writable `GOMODCACHE=/go/pkg/mod`, `GOCACHE=/cache/go-build`, `GOLANGCI_LINT_CACHE=/cache/golangci-lint` |

> **Why `/usr/local/bin`?** All preinstalled Go developer binaries (`golangci-lint`, `gopls`, `dlv`) live in `/usr/local/bin` rather than `/go/bin`, so mounting named volumes onto `/go` or `/go/pkg/mod` never shadows preinstalled tools.
>
> **Why no `gh` or `tea`?** Forge CLIs are intentionally kept out of language Dev Containers so platform API tokens stay isolated in the control plane (`workspace-mcp`) or external MCP servers. Perform forge operations (such as creating pull requests or releases) on the host, via the GitHub Web UI, or through the control plane / external MCP server rather than inside the Dev Container.

## Image Tags & Mirror Pulls

Published to `ghcr.io/hsz1273327/devcontainer-go` when a GitHub Release with a tag matching `go<major>.<minor>-v<semver>` is published:

| Trigger | Published Tags (example: `go1.25-v0.1.0`) |
| :--- | :--- |
| Push / PR to `main` | Build & smoke verification only (no push) |
| Publish GitHub Release `go1.25-v0.1.0` | `go1.25-v0.1.0`, `go1.25`, `latest` |

Pin the full version tag in project `.devcontainer/devcontainer.json` files:

```bash
# Official GHCR
docker pull ghcr.io/hsz1273327/devcontainer-go:go1.25-v0.1.0

# Mirror registry examples (for mainland China / low-proxy-traffic pulls)
docker pull ghcr.nju.edu.cn/hsz1273327/devcontainer-go:go1.25-v0.1.0
docker pull ghcr.m.daocloud.io/hsz1273327/devcontainer-go:go1.25-v0.1.0
```

## Build Arguments

| Argument | Default | Description |
| :--- | :--- | :--- |
| `GO_VERSION` | `1.25` | Base `golang:<GO_VERSION>-bookworm` version |
| `BASE_REGISTRY` | `docker.io/library` | Base image registry prefix (override for Docker Hub mirrors) |
| `APT_MIRROR` | `""` | Optional Debian APT mirror (e.g. `https://mirrors.tuna.tsinghua.edu.cn/debian`) |
| `GOPROXY` | `https://proxy.golang.org,direct` | Go module proxy used during image build |
| `GOLANGCI_LINT_VERSION` | `2.15.0` | Pinned `golangci-lint` release version |
| `GOPLS_VERSION` | `v0.21.1` | Pinned `gopls` version (Go 1.25 compatible) |
| `DLV_VERSION` | `1.27.2` | Pinned Delve (`dlv`) release version |
| `USERNAME` / `USER_UID` / `USER_GID` | `dev` / `1000` / `1000` | Default non-root user configuration |

## Local Build & Smoke Test

```bash
# Standard build
docker build -t devcontainer-go:local .

# Build with custom GOPROXY, APT mirror, base registry mirror, or proxy
docker build \
  --build-arg BASE_REGISTRY=docker.m.daocloud.io/library \
  --build-arg APT_MIRROR=https://mirrors.tuna.tsinghua.edu.cn/debian \
  --build-arg GOPROXY=https://goproxy.cn,direct \
  --build-arg HTTP_PROXY="${HTTP_PROXY:-}" \
  --build-arg HTTPS_PROXY="${HTTPS_PROXY:-}" \
  --build-arg NO_PROXY="${NO_PROXY:-localhost,127.0.0.1}" \
  -t devcontainer-go:local .

# Run smoke test with fresh named cache volumes
docker volume create smoke-modcache
docker volume create smoke-buildcache
docker volume create smoke-lintcache
docker run --rm \
  -v "$PWD/test:/test:ro" \
  -v smoke-modcache:/go/pkg/mod \
  -v smoke-buildcache:/cache/go-build \
  -v smoke-lintcache:/cache/golangci-lint \
  devcontainer-go:local \
  bash /test/smoke.sh
docker volume rm -f smoke-modcache smoke-buildcache smoke-lintcache
```

## Integrating with `workspace-mcp` (or Any Go Repo)

1. Copy [`examples/devcontainer.json`](examples/devcontainer.json) to `.devcontainer/devcontainer.json` in your target repository (e.g. `hsz1273327/workspace-mcp`).
2. Optionally swap `ghcr.io` to a mirror prefix (such as `ghcr.nju.edu.cn` or `ghcr.m.daocloud.io`) in `"image"` if your host pulls via a mirror.
3. Start the Dev Container via `workspace-mcp` (`devcontainer_control`) or `devcontainer up --workspace-folder .`. Host `GOPROXY` and `HTTP_PROXY` / `HTTPS_PROXY` / `NO_PROXY` / `ALL_PROXY` variables are forwarded automatically through `remoteEnv`.

## Cutting a Release

Create and publish a GitHub Release on the GitHub Web UI with a tag matching `go<major>.<minor>-v<semver>` (for example `go1.25-v0.1.0`), trigger the `Release` workflow manually via `workflow_dispatch`, or run `gh` on the host (not inside the Dev Container):

```bash
# Run on the host (gh is intentionally not preinstalled in the Dev Container)
gh release create go1.25-v0.1.0 --title "go1.25-v0.1.0" --generate-notes
```

---

## 简体中文

基于 `golang:1.25-bookworm` 构建的标准化、轻量、可复现多架构（`linux/amd64`、`linux/arm64`）Go Dev Container 基础镜像，面向 [`hsz1273327/workspace-mcp`](https://github.com/hsz1273327/workspace-mcp)、VS Code Dev Containers、`devcontainer` CLI 及通用 Go 后端服务。

### 核心特性与预装工具

| 类别 | 组件 / 工具 | 默认版本与说明 |
| :--- | :--- | :--- |
| **Go 工具链** | `go`、`gofmt`、`go vet` | `1.25.x`（通过 `ARG GO_VERSION=1.25` 参数化） |
| **Go 开发工具** | `golangci-lint`、`gopls`、`dlv` | `2.15.0`、`v0.21.1`、`1.27.2`（统一安装至 `/usr/local/bin`） |
| **CGO / Race 依赖** | `gcc`、`libc6-dev`、`pkg-config`、`make` | 开箱支持 `go test -race ./...` 与 CGO 编译 |
| **本地 Git** | `git`、`openssh-client` | 已预置全局 `safe.directory '*'`，满足 `-buildvcs`、VS Code Git 与 `GOPRIVATE` 需求 |
| **检索与脚本工具** | `ripgrep`（`rg`）、`fd`、`jq`、`curl`、`unzip`、`bash` | 满足代码搜索、接口调试与脚本自动化需求 |
| **用户与缓存隔离** | 非 root 用户 `dev`（`1000:1000`），免密 `sudo` | 独立可写目录：`GOMODCACHE=/go/pkg/mod`、`GOCACHE=/cache/go-build`、`GOLANGCI_LINT_CACHE=/cache/golangci-lint` |

> **路径隔离说明**：所有预装 Go 工具均放置在 `/usr/local/bin` 而非 `/go/bin`，业务项目挂载 `/go` 或 `/go/pkg/mod` 命名卷时不会覆盖预装工具。
>
> **关于不包含 `gh` / `tea`**：本镜像定位为纯粹的本地开发/编译/测试沙箱，不包含代码托管平台 CLI，以便将平台 Token 与远端仓库操作统一收敛在控制面（`workspace-mcp`）或外部 MCP 中，保持更小的镜像体积与更清晰的安全边界。涉及 PR、Release 等托管平台操作请在宿主机、GitHub 网页端或控制面/外部 MCP 中执行。

### 镜像标签与镜像源拉取

发布标签格式为 `go<major>.<minor>-v<semver>` 的 GitHub Release 时，GitHub Actions 会自动执行冒烟验证并发布多架构镜像到 `ghcr.io/hsz1273327/devcontainer-go`：

| 触发条件 | 推送标签示例（以 `go1.25-v0.1.0` 为例） |
| :--- | :--- |
| Push / PR 到 `main` | 仅本地构建与冒烟验证，不推送远端 |
| 发布 GitHub Release `go1.25-v0.1.0` | `go1.25-v0.1.0`、`go1.25`、`latest` |

建议在业务项目的 `.devcontainer/devcontainer.json` 中锁定完整版本标签：

```bash
# 官方 GHCR
docker pull ghcr.io/hsz1273327/devcontainer-go:go1.25-v0.1.0

# 镜像加速地址示例（减少代理流量消耗）
docker pull ghcr.nju.edu.cn/hsz1273327/devcontainer-go:go1.25-v0.1.0
docker pull ghcr.m.daocloud.io/hsz1273327/devcontainer-go:go1.25-v0.1.0
```

### 构建参数说明

| 参数 | 默认值 | 说明 |
| :--- | :--- | :--- |
| `GO_VERSION` | `1.25` | 基础镜像 `golang:<GO_VERSION>-bookworm` 的 Go 版本 |
| `BASE_REGISTRY` | `docker.io/library` | 基础镜像仓库前缀（本地构建可替换为镜像源） |
| `APT_MIRROR` | `""` | 可选 Debian APT 镜像源（如 `https://mirrors.tuna.tsinghua.edu.cn/debian`） |
| `GOPROXY` | `https://proxy.golang.org,direct` | 构建阶段使用的 Go 模块代理 |
| `GOLANGCI_LINT_VERSION` | `2.15.0` | 锁定的 `golangci-lint` 版本 |
| `GOPLS_VERSION` | `v0.21.1` | 锁定的 `gopls` 版本（兼容 Go 1.25） |
| `DLV_VERSION` | `1.27.2` | 锁定的 Delve（`dlv`）版本 |
| `USERNAME` / `USER_UID` / `USER_GID` | `dev` / `1000` / `1000` | 默认非 root 用户配置 |

### 本地构建与冒烟测试

```bash
# 默认官方源构建
docker build -t devcontainer-go:local .

# 覆盖基础镜像源、APT 源、GOPROXY 与代理进行构建
docker build \
  --build-arg BASE_REGISTRY=docker.m.daocloud.io/library \
  --build-arg APT_MIRROR=https://mirrors.tuna.tsinghua.edu.cn/debian \
  --build-arg GOPROXY=https://goproxy.cn,direct \
  --build-arg HTTP_PROXY="${HTTP_PROXY:-}" \
  --build-arg HTTPS_PROXY="${HTTPS_PROXY:-}" \
  --build-arg NO_PROXY="${NO_PROXY:-localhost,127.0.0.1}" \
  -t devcontainer-go:local .

# 挂载全新空命名卷运行冒烟测试（验证工具不被覆盖且缓存目录可写）
docker volume create smoke-modcache
docker volume create smoke-buildcache
docker volume create smoke-lintcache
docker run --rm \
  -v "$PWD/test:/test:ro" \
  -v smoke-modcache:/go/pkg/mod \
  -v smoke-buildcache:/cache/go-build \
  -v smoke-lintcache:/cache/golangci-lint \
  devcontainer-go:local \
  bash /test/smoke.sh
docker volume rm -f smoke-modcache smoke-buildcache smoke-lintcache
```

### 在 `workspace-mcp` 中接入 `.devcontainer/devcontainer.json`

1. 将 [`examples/devcontainer.json`](examples/devcontainer.json) 复制到 `workspace-mcp`（或任意 Go 仓库）的 `.devcontainer/devcontainer.json`。
2. 如宿主机使用镜像加速，可将 `"image"` 中的 `ghcr.io` 替换为 `ghcr.nju.edu.cn` 或 `ghcr.m.daocloud.io`。
3. 通过 `workspace-mcp` 的 `devcontainer_control` 或 `devcontainer up --workspace-folder .` 启动容器。宿主机的 `GOPROXY`、`HTTP_PROXY`、`HTTPS_PROXY`、`NO_PROXY`、`ALL_PROXY` 会自动通过 `remoteEnv` 透传进容器。

### 发布新版本

在 GitHub 网页端创建并发布标签格式为 `go<major>.<minor>-v<semver>`（如 `go1.25-v0.1.0`）的 Release、通过 `workflow_dispatch` 手动触发 `Release` 工作流，或在宿主机使用 `gh` 执行（Dev Container 镜像内不含 `gh`）：

```bash
# 在宿主机执行（Dev Container 镜像内故意不预装 gh）
gh release create go1.25-v0.1.0 --title "go1.25-v0.1.0" --generate-notes
```
