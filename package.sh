#!/bin/bash
# Builds a zip to send to someone: dist/EmberPeak-<version>.zip. Signed ad hoc on purpose: an Apple Development
# certificate would put its owner's email address in the app and still not satisfy Gatekeeper on another Mac.
set -euo pipefail
cd "$(dirname "$0")"
WORK=$(mktemp -d); trap 'rm -rf "$WORK"' EXIT
OUT="$WORK/EmberPeak"; mkdir "$OUT"
APP="$OUT/EmberPeak.app" ./build.sh
cp docs/read-me-first.txt "$OUT/Read me first.txt"
V=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$OUT/EmberPeak.app/Contents/Info.plist")
mkdir -p dist
ditto -c -k --norsrc --noextattr --noqtn --keepParent "$OUT" "dist/EmberPeak-$V.zip"
echo "Packed dist/EmberPeak-$V.zip"
