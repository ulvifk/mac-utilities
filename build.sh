#!/bin/bash
# Builds the package and wraps the binary into MacUtilities.app, signed with the "mac-utilities" certificate and the hardened runtime, which
# keeps other code from being loaded into the app and using its Accessibility permission.
set -euo pipefail
cd "$(dirname "$0")"

swift build -c release

APP=MacUtilities.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/MacUtilities "$APP/Contents/MacOS/MacUtilities"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key>
    <string>com.ulvifk.mac-utilities</string>
    <key>CFBundleExecutable</key>
    <string>MacUtilities</string>
    <key>CFBundleName</key>
    <string>MacUtilities</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSAppleEventsUsageDescription</key>
    <string>A command you bound to a hotkey wants to control this app.</string>
</dict>
</plist>
PLIST

# The hardened runtime blocks Apple events, which hotkey commands such as osascript send in the app's name, unless the entitlement allows them.
codesign -s mac-utilities --force --options runtime --entitlements Resources/MacUtilities.entitlements "$APP"
echo "built $APP"
