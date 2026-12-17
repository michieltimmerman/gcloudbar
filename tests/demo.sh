#!/usr/bin/env bash
# Start GcloudBar with demo data, for screenshots: a fake gcloud (tests/fake-gcloud),
# the account demo@example.com, a session that has seen its policy and lapses in
# about 13 hours. Your real gcloud, its config folder and GcloudBar's state file
# are replaced, but HOME is your real home, so the app still reads its path and
# browser overrides from your real defaults (com.michieltimmerman.gcloudbar).
# Quit your own GcloudBar first if you don't want two icons. Ctrl-C ends the demo.
#
# Usage: tests/demo.sh [extra GcloudBar arguments]
#   APP_BIN=.../GcloudBar.app/Contents/MacOS/GcloudBar   another build
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
APP_BIN="${APP_BIN:-$HOME/Applications/GcloudBar.app/Contents/MacOS/GcloudBar}"
[ -x "$APP_BIN" ] || { echo "demo: no GcloudBar at $APP_BIN; run packaging/build.sh first" >&2; exit 2; }

T=$(mktemp -d "${TMPDIR:-/tmp}/gcloudbar-demo.XXXXXX")
PID=""
cleanup() {
    if [ -n "$PID" ]; then kill "$PID" 2> /dev/null || true; wait "$PID" 2> /dev/null || true; fi
    rm -rf "$T"
}
trap cleanup EXIT
trap 'exit 130' INT TERM

mkdir -p "$T/cfg/logs"
echo demo@example.com > "$T/account"
echo valid > "$T/probe"
echo ok > "$T/login"
printf '{"account": "demo@example.com", "checkUpdates": false, "lastLogin": "%s", "shortestExpired": 57600, "longestValid": 10800}' \
    "$(date -u -v-3H -v-1M +%Y-%m-%dT%H:%M:%SZ)" > "$T/state.json"

echo "GcloudBar demo running (demo@example.com). Click its menu bar item; Ctrl-C to stop."
# Backgrounded and waited for, so the trap stops the app however this script ends.
env -i HOME="$HOME" USER="${USER:-$(id -un)}" TMPDIR="${TMPDIR:-/tmp}" PATH=/usr/bin:/bin \
    GCLOUDBAR_GCLOUD="$HERE/fake-gcloud" CLOUDSDK_PYTHON=/usr/bin/true CLOUDSDK_CONFIG="$T/cfg" \
    GCLOUDBAR_STATE="$T/state.json" GCLOUDBAR_NO_BANNERS=1 GCLOUDBAR_TEST_INBOX="$T/inbox" FAKE_DIR="$T" \
    "$APP_BIN" "$@" &
PID=$!
wait "$PID" || true
PID=""
