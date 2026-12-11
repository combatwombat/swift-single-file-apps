#!/usr/bin/env bash
# Compiles App.swift into a double-clickable .app. No Xcode project needed.
set -euo pipefail
cd "$(dirname "$0")"

APP="skribl"                    # bundle and binary name
BUNDLE_ID="local.example.$APP"  # change to your own reverse-DNS id
MIN_OS="14.0"

rm -rf "$APP.app"
mkdir -p "$APP.app/Contents/MacOS" "$APP.app/Contents/Resources"

cat > "$APP.app/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>$APP</string>
    <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
    <key>CFBundleName</key><string>$APP</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>1.0</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>$MIN_OS</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSPrincipalClass</key><string>NSApplication</string>
</dict>
</plist>
EOF

# -parse-as-library lets a single file use @main.
xcrun swiftc -O -parse-as-library \
    -target "$(uname -m)-apple-macos$MIN_OS" \
    App.swift -o "$APP.app/Contents/MacOS/$APP"

# Ad-hoc signature: enough to run on this Mac, not to share with others.
codesign --force --sign - "$APP.app"

echo "Built $PWD/$APP.app"
