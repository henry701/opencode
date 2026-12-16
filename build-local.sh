#!/usr/bin/env bash
# build-local.sh - build opencode for current platform and install as opencode-local.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PKG_DIR="$REPO_ROOT/packages/cli"
INSTALL_DIR="$HOME/.local/bin"
BINARY_NAME="opencode-local"
SERVICE_NAME="opencode-server"
BACKEND_SERVICE_NAME="opencode-backend"
RESTART_SERVICE=1
BUILD_WEB=1

usage() {
  cat <<EOF
Usage: $0 [--no-restart-service] [--skip-web-build]

Options:
  --no-restart-service  Install the binary without reloading, restarting, or
                        simulation-starting the user service.
  --skip-web-build      Reuse an existing Rune Web bundle instead of rebuilding
                        packages/desktop/apps/web.

Environment:
  OPENCODE_LOCAL_NO_RESTART=1 has the same effect as --no-restart-service.
  OPENCODE_LOCAL_SKIP_WEB_BUILD=1 has the same effect as --skip-web-build.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --no-restart-service | --no-restart | --skip-restart)
      RESTART_SERVICE=0
      shift
      ;;
    --skip-web-build | --skip-web)
      BUILD_WEB=0
      shift
      ;;
    -h | --help)
      usage
      exit 0
      ;;
    *)
      echo "ERROR: unknown argument: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

if [[ "${OPENCODE_LOCAL_NO_RESTART:-}" == "1" || "${OPENCODE_LOCAL_SKIP_RESTART:-}" == "1" ]]; then
  RESTART_SERVICE=0
fi

if [[ "${OPENCODE_LOCAL_SKIP_WEB_BUILD:-}" == "1" ]]; then
  BUILD_WEB=0
fi

if systemctl --user cat "$BACKEND_SERVICE_NAME.service" 2>/dev/null | grep -F /global/health >/dev/null; then
  echo "ERROR: migrate $BACKEND_SERVICE_NAME.service readiness to authenticated /api/info before installing V2." >&2
  exit 1
fi

if [[ "$BUILD_WEB" == "1" ]] && ! command -v pwsh >/dev/null 2>&1; then
  echo "ERROR: pwsh is required to build the Rune Web bundle. Install PowerShell 7 or pass --skip-web-build with a prebuilt bundle." >&2
  exit 1
fi

source "$REPO_ROOT/script/local-bun.sh"
use_repo_bun "$REPO_ROOT"
export PATH="$PATH:$REPO_ROOT/node_modules/.bin"
cd "$REPO_ROOT"

echo "==> Using Bun $(bun --version) from $(command -v bun)..."

echo "==> Installing dependencies..."
bun install --minimum-release-age 0 --frozen-lockfile

WEB_DIR="${OPENCODE_WEB_DIR:-$REPO_ROOT/packages/desktop/target/web}"
if [[ "$BUILD_WEB" == "1" ]]; then
  echo "==> Building Rune Web bundle..."
  # Current upstream dev exceeds web.ps1's 33.5/10.0 MiB release gate by ~0.1 MiB.
  # Keep the local build usable until upstream adjusts the budget; callers can override.
  (
    cd "$REPO_ROOT/packages/desktop"
    WASM_BUDGET_RAW_MB="${WASM_BUDGET_RAW_MB:-34}" \
      WASM_BUDGET_BR_MB="${WASM_BUDGET_BR_MB:-10.1}" \
      pwsh scripts/web.ps1 -NoServe -Out "$WEB_DIR"
  )
elif [[ ! -f "$WEB_DIR/index.html" ]]; then
  echo "ERROR: Rune Web bundle not found at $WEB_DIR; remove --skip-web-build or set OPENCODE_WEB_DIR." >&2
  exit 1
fi
export OPENCODE_WEB_DIR="$WEB_DIR"

echo "==> Building opencode (native linux-x64, --single)..."
cd "$PKG_DIR"
bun run script/build.ts --single --skip-install

BUILT_BIN="$PKG_DIR/dist/cli-linux-x64/bin/opencode"
if [[ ! -f "$BUILT_BIN" ]]; then
  echo "ERROR: expected binary not found at $BUILT_BIN" >&2
  exit 1
fi

echo "==> Smoke test..."
"$BUILT_BIN" --version

echo "==> Installing to $INSTALL_DIR/$BINARY_NAME..."
mkdir -p "$INSTALL_DIR"
INSTALL_TMP="$(mktemp "$INSTALL_DIR/.$BINARY_NAME.XXXXXX")"
trap 'rm -f -- "$INSTALL_TMP"' EXIT
cp "$BUILT_BIN" "$INSTALL_TMP"
chmod +x "$INSTALL_TMP"
mv -f "$INSTALL_TMP" "$INSTALL_DIR/$BINARY_NAME"
trap - EXIT
echo "    installed: $("$INSTALL_DIR/$BINARY_NAME" --version)"

if [[ "$RESTART_SERVICE" == "0" ]]; then
  echo "==> Skipping service reload/restart because --no-restart-service was set."
  echo "==> Done."
  exit 0
fi

echo "==> Reloading systemd user daemon and restarting $BACKEND_SERVICE_NAME and $SERVICE_NAME..."
if XDG_RUNTIME_DIR="/run/user/$(id -u)" systemctl --user daemon-reload 2>/dev/null; then
  XDG_RUNTIME_DIR="/run/user/$(id -u)" systemctl --user restart "$BACKEND_SERVICE_NAME" "$SERVICE_NAME"
  sleep 1
  XDG_RUNTIME_DIR="/run/user/$(id -u)" systemctl --user status "$BACKEND_SERVICE_NAME" "$SERVICE_NAME" --no-pager
else
  echo "    DBUS unavailable - simulating start on a different port to verify binary works..."
  TEST_PORT=14097
  OPENCODE_SERVER_PASSWORD=test OPENCODE_SERVER_USERNAME=test \
    "$INSTALL_DIR/$BINARY_NAME" serve --port "$TEST_PORT" --hostname 127.0.0.1 &
  SIM_PID=$!
  sleep 2
  if kill -0 "$SIM_PID" 2>/dev/null; then
    echo "    OK: binary started successfully on port $TEST_PORT (pid $SIM_PID)"
    kill "$SIM_PID"
  else
    echo "ERROR: binary failed to stay alive on test port $TEST_PORT" >&2
    exit 1
  fi
  echo ""
  echo "    NOTE: run 'systemctl --user restart $BACKEND_SERVICE_NAME $SERVICE_NAME' from your desktop session to apply."
fi

echo "==> Done."
