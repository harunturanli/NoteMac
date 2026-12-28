#!/usr/bin/env bash
set -euo pipefail

APP_NAME="NoteMac"
APP_BUNDLE="${APP_NAME}.app"
BUILD_DIR=".build/release"
DIST_DIR="dist"

swift build -c release

rm -rf "${DIST_DIR}"
mkdir -p "${DIST_DIR}/${APP_BUNDLE}/Contents/MacOS"
mkdir -p "${DIST_DIR}/${APP_BUNDLE}/Contents/Resources"

cp "${BUILD_DIR}/${APP_NAME}" "${DIST_DIR}/${APP_BUNDLE}/Contents/MacOS/${APP_NAME}"
if [ -d "${BUILD_DIR}/NoteMac_NoteMac.bundle" ]; then
  cp -R "${BUILD_DIR}/NoteMac_NoteMac.bundle" "${DIST_DIR}/${APP_BUNDLE}/Contents/Resources/"
fi
cp "Sources/NoteMac/Resources/AppIcon.icns" "${DIST_DIR}/${APP_BUNDLE}/Contents/Resources/AppIcon.icns"
cp "Sources/NoteMac/Resources/logo.png" "${DIST_DIR}/${APP_BUNDLE}/Contents/Resources/logo.png"

cat > "${DIST_DIR}/${APP_BUNDLE}/Contents/Info.plist" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key>
  <string>NoteMac</string>
  <key>CFBundleIdentifier</key>
  <string>com.notemac.swift</string>
  <key>CFBundleName</key>
  <string>NoteMac</string>
  <key>CFBundleDisplayName</key>
  <string>NoteMac</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>1.0.0</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>LSMinimumSystemVersion</key>
  <string>14.0</string>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>CFBundleDocumentTypes</key>
  <array>
    <dict>
      <key>CFBundleTypeName</key>
      <string>Plain Text and Source Code</string>
      <key>CFBundleTypeRole</key>
      <string>Editor</string>
      <key>LSHandlerRank</key>
      <string>Alternate</string>
      <key>LSItemContentTypes</key>
      <array>
        <string>public.plain-text</string>
        <string>public.source-code</string>
        <string>public.text</string>
      </array>
    </dict>
  </array>
</dict>
</plist>
PLIST

xattr -cr "${DIST_DIR}/${APP_BUNDLE}" || true
codesign --force --deep --sign - --timestamp=none "${DIST_DIR}/${APP_BUNDLE}"
codesign --verify --deep --strict "${DIST_DIR}/${APP_BUNDLE}"

hdiutil create -volname "NoteMac" -srcfolder "${DIST_DIR}/${APP_BUNDLE}" -ov -format UDZO "${DIST_DIR}/NoteMac_Swift_aarch64.dmg" >/dev/null

ls -lh "${DIST_DIR}/${APP_BUNDLE}" "${DIST_DIR}/NoteMac_Swift_aarch64.dmg"
