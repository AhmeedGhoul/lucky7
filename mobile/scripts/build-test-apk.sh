#!/usr/bin/env bash
# Builds the debug TEST APK for the run-only setup (CONTRIBUTING.md).
#
#   mobile/scripts/build-test-apk.sh                              # no default server: set it in the app
#   mobile/scripts/build-test-apk.sh http://192.168.1.20:3000     # with a default server address
#
# Debug build: the login screen has a "Server address" setting, so one APK works with any
# computer on the same Wi-Fi. Never publish this APK as a release.
set -euo pipefail

cd "$(dirname "$0")/.."

args=(build apk --debug)
if [[ $# -ge 1 && -n "$1" ]]; then
  args+=("--dart-define=API_BASE_URL=$1")
fi

flutter "${args[@]}"

mkdir -p dist
out="dist/finbardo-test-$(date +%Y-%m-%d).apk"
cp build/app/outputs/flutter-apk/app-debug.apk "$out"
echo ""
echo "Test APK ready: mobile/$out ($(du -h "$out" | cut -f1))"
echo "Send it as described in CONTRIBUTING.md, section 'Install the app on an Android phone'."
