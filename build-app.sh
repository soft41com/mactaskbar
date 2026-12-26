#!/bin/zsh
set -euo pipefail

APP_NAME="MacBar"
BUNDLE_ID="com.macbar.win11taskbar"
ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_DIR="${ROOT_DIR}/${APP_NAME}.app"

echo "🔨 Building ${APP_NAME} (release)..."
cd "${ROOT_DIR}"

# Prefer MacOSX26.5.sdk on CommandLineTools if SwiftUIMacros plugin isn't installed for MacOSX27.0.sdk
if [ -d "/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk" ] && [ ! -f "/Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/libSwiftUIMacros.dylib" ]; then
    export SDKROOT="/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk"
    echo "ℹ️ Using SDK: ${SDKROOT}"
fi

swift build -c release

BIN_PATH="$(swift build -c release --show-bin-path)/${APP_NAME}"
echo "📦 Packaging ${APP_DIR}..."
rm -rf "${APP_DIR}"
mkdir -p "${APP_DIR}/Contents/MacOS" "${APP_DIR}/Contents/Resources"

cp "${BIN_PATH}" "${APP_DIR}/Contents/MacOS/${APP_NAME}"
chmod +x "${APP_DIR}/Contents/MacOS/${APP_NAME}"

cat > "${APP_DIR}/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleDisplayName</key>
    <string>MacBar</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSSupportsAutomaticGraphicsSwitching</key>
    <true/>
    <key>NSAppleEventsUsageDescription</key>
    <string>MacBar uses Apple Events to control Dark Mode, Finder windows, and media playback.</string>
    <key>NSBluetoothAlwaysUsageDescription</key>
    <string>MacBar displays Bluetooth status in the Windows 11 Quick Settings panel.</string>
    <key>NSBluetoothPeripheralUsageDescription</key>
    <string>MacBar displays Bluetooth status in the Windows 11 Quick Settings panel.</string>
    <key>NSDesktopFolderUsageDescription</key>
    <string>MacBar shows recently used Desktop files in the Start Menu Recommended section.</string>
    <key>NSDocumentsFolderUsageDescription</key>
    <string>MacBar shows recently used Documents in the Start Menu Recommended section.</string>
    <key>NSDownloadsFolderUsageDescription</key>
    <string>MacBar shows recently downloaded files in the Start Menu Recommended section.</string>
</dict>
</plist>
EOF

# Ad-hoc sign so macOS permissions remain stable across launches
codesign --force --deep --sign - "${APP_DIR}" 2>/dev/null || true

echo "✅ Built successfully: ${APP_DIR}"
echo "▶ Run with: open \"${APP_DIR}\""
