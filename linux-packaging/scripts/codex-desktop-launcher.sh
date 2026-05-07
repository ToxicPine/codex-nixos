#!/usr/bin/env bash
set -euo pipefail

APP_ROOT="${CODEX_DESKTOP_APP_ROOT:?CODEX_DESKTOP_APP_ROOT is not set}"
APP_ID="${CODEX_DESKTOP_APP_ID:-codex}"
WEBVIEW_PORT="${CODEX_WEBVIEW_PORT:-5175}"
WEBVIEW_DIR="$APP_ROOT/content/webview"
RESOURCES_DIR="$APP_ROOT/resources"
APP_ASAR="$RESOURCES_DIR/app.asar"

case "$WEBVIEW_PORT" in
  ""|*[!0-9]*)
    echo "CODEX_WEBVIEW_PORT must be a TCP port number" >&2
    exit 1
    ;;
esac

LOG_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/$APP_ID"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/$APP_ID"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/$APP_ID"
mkdir -p "$LOG_DIR" "$STATE_DIR" "$CONFIG_DIR"

LOG_FILE="$LOG_DIR/launcher.log"
WEBVIEW_PID_FILE="$STATE_DIR/webview.pid"
APP_PID_FILE="$STATE_DIR/app.pid"
WEBVIEW_ORIGIN="http://127.0.0.1:$WEBVIEW_PORT"

exec >>"$LOG_FILE" 2>&1
echo "[$(date -Is)] starting Codex"

if [ ! -f "$APP_ASAR" ]; then
  echo "Codex app.asar is missing: $APP_ASAR" >&2
  exit 1
fi

port_open() {
  busybox nc -z -w 1 127.0.0.1 "$WEBVIEW_PORT" >/dev/null 2>&1
}

webview_valid() {
  if ! body="$(busybox wget -q -T 2 -O - "$WEBVIEW_ORIGIN/index.html" 2>/dev/null)"; then
    return 1
  fi
  case "$body" in
    *"<title>Codex</title>"*|*"startup-loader"*) return 0 ;;
    *) return 1 ;;
  esac
}

start_webview() {
  if [ ! -d "$WEBVIEW_DIR" ]; then
    return 0
  fi

  if port_open; then
    if webview_valid; then
      echo "reusing existing webview server on :$WEBVIEW_PORT"
      return 0
    fi
    echo "webview port $WEBVIEW_PORT is already in use by non-Codex content" >&2
    exit 1
  fi

  cd "$WEBVIEW_DIR"
  busybox httpd -f -p "127.0.0.1:$WEBVIEW_PORT" -h "$WEBVIEW_DIR" &
  echo "$!" > "$WEBVIEW_PID_FILE"

  for _ in $(seq 1 50); do
    if port_open && webview_valid; then
      echo "webview server ready on :$WEBVIEW_PORT"
      return 0
    fi
    sleep 0.1
  done

  echo "webview server did not become ready" >&2
  exit 1
}

find_codex_cli() {
  if [ -n "${CODEX_CLI_PATH:-}" ] && [ -x "$CODEX_CLI_PATH" ]; then
    echo "$CODEX_CLI_PATH"
    return 0
  fi
  command -v codex 2>/dev/null
}

cleanup() {
  if [ -f "$APP_PID_FILE" ]; then
    if ! current_pid="$(cat "$APP_PID_FILE" 2>/dev/null)"; then
      current_pid=
    fi
    if [ -n "${ELECTRON_PID:-}" ] && [ "$current_pid" = "$ELECTRON_PID" ]; then
      rm -f "$APP_PID_FILE"
    fi
  fi

  if [ -f "$WEBVIEW_PID_FILE" ]; then
    if ! webview_pid="$(cat "$WEBVIEW_PID_FILE" 2>/dev/null)"; then
      webview_pid=
    fi
    if [ -n "$webview_pid" ] && kill -0 "$webview_pid" 2>/dev/null; then
      if ! kill "$webview_pid" 2>/dev/null; then
        echo "failed to stop webview server pid=$webview_pid" >&2
      fi
    fi
    rm -f "$WEBVIEW_PID_FILE"
  fi
}

on_exit() {
  status=$?
  cleanup
  exit "$status"
}

trap on_exit EXIT

start_webview

export CHROME_DESKTOP="${CHROME_DESKTOP:-$APP_ID.desktop}"
export ELECTRON_RENDERER_URL="${ELECTRON_RENDERER_URL:-$WEBVIEW_ORIGIN/}"
export CODEX_ELECTRON_RESOURCES_PATH="${CODEX_ELECTRON_RESOURCES_PATH:-$RESOURCES_DIR}"
if [ -z "${CODEX_CLI_PATH:-}" ]; then
  if ! CODEX_CLI_PATH="$(find_codex_cli)"; then
    CODEX_CLI_PATH=
  fi
fi
export CODEX_CLI_PATH

if [ -z "$CODEX_CLI_PATH" ]; then
  echo "Codex CLI was not found on PATH; install @openai/codex or set CODEX_CLI_PATH." >&2
  exit 1
fi

electron_args=(
  --no-sandbox
  --class="$APP_ID"
  --app-id="$APP_ID"
  --disable-dev-shm-usage
  --disable-gpu-sandbox
  --disable-gpu-compositing
  --ozone-platform-hint=auto
  "$APP_ASAR"
)

electron "${electron_args[@]}" "$@" &
ELECTRON_PID="$!"
echo "$ELECTRON_PID" > "$APP_PID_FILE"
wait "$ELECTRON_PID"
