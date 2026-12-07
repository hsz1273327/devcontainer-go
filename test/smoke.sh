#!/usr/bin/env bash
set -euo pipefail

EXPECTED_GO_MINOR="${EXPECTED_GO_MINOR:-1.25}"

echo "==> 1. Checking non-root identity, sudo, and cache directory permissions"
UID_ACTUAL="$(id -u)"
if [ "${UID_ACTUAL}" -ne 1000 ]; then
    echo "ERROR: Expected UID 1000, got ${UID_ACTUAL}" >&2
    exit 1
fi

sudo -n true

for dir in "${GOMODCACHE}" "${GOCACHE}" "${GOLANGCI_LINT_CACHE}"; do
    if [ ! -d "${dir}" ]; then
        echo "ERROR: Cache directory does not exist: ${dir}" >&2
        exit 1
    fi
    if [ ! -w "${dir}" ]; then
        echo "ERROR: Cache directory is not writable by $(whoami): ${dir}" >&2
        exit 1
    fi
    touch "${dir}/.smoke-write-test"
    rm -f "${dir}/.smoke-write-test"
done

echo "==> 2. Checking Go toolchain and preinstalled CLI versions"
GO_VERSION_OUT="$(go version)"
echo "${GO_VERSION_OUT}"
if [[ "${GO_VERSION_OUT}" != *"go${EXPECTED_GO_MINOR}"* ]]; then
    echo "ERROR: Expected Go minor version ${EXPECTED_GO_MINOR}, got: ${GO_VERSION_OUT}" >&2
    exit 1
fi

golangci-lint --version
gopls version
dlv version
git --version
gh --version
tea --version
rg --version
fd --version
jq --version
gcc --version | head -n 1
make --version | head -n 1
pkg-config --version
curl --version | head -n 1

echo "==> 3. Checking tool path isolation (/usr/local/bin)"
for tool in golangci-lint gopls dlv gh tea fd; do
    TOOL_PATH="$(command -v "${tool}")"
    if [ "${TOOL_PATH}" != "/usr/local/bin/${tool}" ]; then
        echo "ERROR: Expected ${tool} at /usr/local/bin/${tool}, got ${TOOL_PATH}" >&2
        exit 1
    fi
done

echo "==> 4. Checking git safe.directory configuration"
if ! git config --global --get-all safe.directory | grep -Fxq '*'; then
    echo "ERROR: Expected global git safe.directory '*' to be configured" >&2
    exit 1
fi

echo "==> 5. Verifying CGO, go test -race, go build, and golangci-lint"
TMP_MOD="$(mktemp -d)"
trap 'rm -rf "${TMP_MOD}"' EXIT

cat <<'EOF' > "${TMP_MOD}/go.mod"
module example.com/smoke

go 1.25.0
EOF

cat <<'EOF' > "${TMP_MOD}/main.go"
package main

import (
	"fmt"
	"sync"
)

func SumParallel(n int) int {
	var (
		mu  sync.Mutex
		wg  sync.WaitGroup
		sum int
	)
	for i := 1; i <= n; i++ {
		wg.Add(1)
		go func(v int) {
			defer wg.Done()
			mu.Lock()
			sum += v
			mu.Unlock()
		}(i)
	}
	wg.Wait()
	return sum
}

func main() {
	fmt.Println(SumParallel(10))
}
EOF

cat <<'EOF' > "${TMP_MOD}/main_test.go"
package main

import "testing"

func TestSumParallel(t *testing.T) {
	if got := SumParallel(10); got != 55 {
		t.Fatalf("SumParallel(10) = %d, want 55", got)
	}
}
EOF

(
    cd "${TMP_MOD}"
    go vet ./...
    go test -race -v ./...
    go build -o "${TMP_MOD}/smoke-bin" ./...
    "${TMP_MOD}/smoke-bin"
    golangci-lint run ./...
)

echo "ALL SMOKE TESTS PASSED!"
