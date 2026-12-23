#!/bin/bash
# Builds build/EmberPeak.app. Shaders are compiled by Metal at launch, so the separate Metal toolchain is not needed.
set -euo pipefail
cd "$(dirname "$0")"
APP="${APP:-build/EmberPeak.app}"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
xcrun --sdk macosx swiftc -O -swift-version 5 -target arm64-apple-macos15.0 Sources/*.swift -o "$APP/Contents/MacOS/EmberPeak"
cp Resources/Shaders.metal "$APP/Contents/Resources/"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>EmberPeak</string>
  <key>CFBundleIdentifier</key><string>local.atelier.emberpeak</string>
  <key>CFBundleExecutable</key><string>EmberPeak</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.4.1</string>
  <key>CFBundleVersion</key><string>5</string>
  <key>LSMinimumSystemVersion</key><string>15.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$APP" 2>/dev/null
echo "Built $APP"
