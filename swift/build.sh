#!/bin/bash
# Build the native Swift menubar app and install it to ~/Applications.
set -e
DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$DIR"

echo "==> swift build (release)"
swift build -c release
BIN="$DIR/.build/release/LEDControl"

APP="$HOME/Applications/LED Control.app"
echo "==> assembling $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/LEDControl"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>LED Control</string>
  <key>CFBundleDisplayName</key><string>LED Control</string>
  <key>CFBundleIdentifier</key><string>com.pachu.ledcontrol</string>
  <key>CFBundleExecutable</key><string>LEDControl</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleVersion</key><string>1.0</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
  <key>NSBluetoothAlwaysUsageDescription</key><string>Control your LED light over Bluetooth.</string>
</dict>
</plist>
PLIST

echo "==> code signing (ad-hoc)"
codesign --force --deep --sign - "$APP"

echo "==> done: $APP"
