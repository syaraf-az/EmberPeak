#!/bin/bash
# Builds build/EmberPeak.app from the Xcode project, in the Release configuration.
set -euo pipefail
cd "$(dirname "$0")"
APP="${APP:-build/EmberPeak.app}"
WORK=$(mktemp -d); trap 'rm -rf "$WORK"' EXIT
xcodebuild -quiet -project EmberPeak.xcodeproj -scheme EmberPeak -configuration Release \
    -destination 'platform=macOS,arch=arm64' -derivedDataPath "$WORK" build
rm -rf "$APP"
mkdir -p "$(dirname "$APP")"
ditto "$WORK/Build/Products/Release/EmberPeak.app" "$APP"
echo "Built $APP"
