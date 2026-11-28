#!/bin/bash
# Builds Mirror.app (universal) and Mirror.dmg in the project root.
set -euo pipefail

cd "$(dirname "$0")/.."

VERSION="${VERSION:-$(git describe --tags --abbrev=0 2>/dev/null | sed "s/^v//" || true)}"
VERSION="${VERSION:-1.0.0}"
APP="Mirror.app"

# One build per architecture, merged with lipo (multi-arch swift build needs full Xcode).
for ARCH in arm64 x86_64; do
    swift build -c release --triple "$ARCH-apple-macosx13.0" --scratch-path ".build/$ARCH"
done

rm -rf "$APP" build
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" build
lipo -create -output "$APP/Contents/MacOS/Mirror" \
    ".build/arm64/release/Mirror" ".build/x86_64/release/Mirror"

swift Scripts/make_icon.swift build/Mirror.iconset
iconutil -c icns build/Mirror.iconset -o "$APP/Contents/Resources/Mirror.icns"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>Mirror</string>
    <key>CFBundleDisplayName</key><string>Mirror</string>
    <key>CFBundleIdentifier</key><string>com.aakash.mirror</string>
    <key>CFBundleVersion</key><string>$VERSION</string>
    <key>CFBundleShortVersionString</key><string>$VERSION</string>
    <key>CFBundleExecutable</key><string>Mirror</string>
    <key>CFBundleIconFile</key><string>Mirror</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>LSUIElement</key><true/>
    <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>NSCameraUsageDescription</key><string>Mirror shows your camera so you can check how you look.</string>
</dict>
</plist>
PLIST

# Ad-hoc signature: a stable code identity so the camera permission sticks.
codesign --force --sign - --timestamp=none "$APP"
codesign --verify --strict "$APP"

# DMG with an Applications shortcut.
rm -f Mirror.dmg
mkdir -p build/dmg
cp -R "$APP" build/dmg/
ln -sf /Applications build/dmg/Applications
hdiutil create -quiet -volname Mirror -srcfolder build/dmg -ov -format UDZO Mirror.dmg

echo "Built $APP $VERSION ($(lipo -archs "$APP/Contents/MacOS/Mirror")) and Mirror.dmg"
