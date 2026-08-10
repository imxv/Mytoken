#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="MytokenBar"
DISPLAY_NAME="MytokenBar"
BUNDLE_ID="com.sunmozong.mytokenbar"
# The release workflow injects the version from a vX.Y.Z tag.
VERSION="${VERSION:-1.0.0}"
DIST="$PWD/dist"
APP="$DIST/$APP_NAME.app"

echo "==> 编译 (优化体积)"
# 使用 -Osize 优化体积，仅 arm64 架构（现代 Mac）
if swift build -c release --arch arm64 -Xswiftc -Osize >/dev/null 2>&1; then
    BIN_DIR=$(swift build -c release --arch arm64 -Xswiftc -Osize --show-bin-path)
else
    echo "    优化编译失败，回退到默认"
    swift build -c release --arch arm64
    BIN_DIR=$(swift build -c release --arch arm64 --show-bin-path)
fi

echo "==> 生成图标"
ICON_WORK="$DIST/.iconwork"
rm -rf "$ICON_WORK"
mkdir -p "$ICON_WORK/AppIcon.iconset"
swiftc -O -parse-as-library Tools/make-icon.swift -o "$ICON_WORK/make-icon" 2>/dev/null \
    || swiftc -O Tools/make-icon.swift -o "$ICON_WORK/make-icon"
"$ICON_WORK/make-icon" "$ICON_WORK/base.png"

# 只生成必要的尺寸（减少图标体积）
for spec in "16 16x16" "32 16x16@2x" "32 32x32" "64 32x32@2x" "128 128x128" "256 128x128@2x" "512 256x256@2x"; do
    px=${spec% *}
    name=${spec#* }
    sips -z "$px" "$px" "$ICON_WORK/base.png" --out "$ICON_WORK/AppIcon.iconset/icon_$name.png" >/dev/null
done
iconutil -c icns "$ICON_WORK/AppIcon.iconset" -o "$ICON_WORK/AppIcon.icns"

echo "==> 组装 .app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/$APP_NAME" "$APP/Contents/MacOS/$APP_NAME"

# 去除调试符号，大幅减小体积
strip -x "$APP/Contents/MacOS/$APP_NAME"

cp "$ICON_WORK/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
rm -rf "$ICON_WORK"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>$DISPLAY_NAME</string>
    <key>CFBundleDisplayName</key><string>$DISPLAY_NAME</string>
    <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
    <key>CFBundleExecutable</key><string>$APP_NAME</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$VERSION</string>
    <key>CFBundleVersion</key><string>$VERSION</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>LSUIElement</key><true/>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSSupportsAutomaticTermination</key><false/>
    <key>NSSupportsSuddenTermination</key><false/>
</dict>
</plist>
PLIST

codesign --force --deep --sign - "$APP" >/dev/null 2>&1 || echo "    (ad-hoc 签名跳过)"

echo "==> 完成: $APP"
echo "    安装: cp -R \"$APP\" /Applications/ && open /Applications/$APP_NAME.app"
