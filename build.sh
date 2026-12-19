#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app="build/卷卷有名.app"
contents="$app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources/DesignAssets"
cp Info.plist "$contents/"
cp Resources/卷卷有名.icns "$contents/Resources/"
cp Resources/DesignAssets/*.png "$contents/Resources/DesignAssets/"
xcrun --sdk macosx swiftc -target arm64-apple-macos15.0 -O \
  -module-cache-path build/ModuleCache Sources/Core.swift Sources/mainApp.swift \
  -o "$contents/MacOS/卷卷有名"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
echo "构建完成：$app"
