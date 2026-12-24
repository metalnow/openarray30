#!/bin/bash
# 把 build/OpenArray30.app 包成安裝程式與自動更新用的壓縮檔，放在 build/dist。
set -euo pipefail
cd "$(dirname "$0")/.."

app=build/OpenArray30.app
version="$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

mkdir -p build/dist "$work/root" "$work/resources"
ditto "$app" "$work/root/OpenArray30.app"
cp Resources/Installer/*.html LICENSE.txt "$work/resources/"

# 安裝範圍是使用者的家目錄，所以這個路徑會落在 ~/Library/Input Methods。
pkgbuild --root "$work/root" --component-plist Resources/Installer/component.plist \
    --scripts Resources/Installer/scripts --install-location "/Library/Input Methods" \
    --identifier org.openarray30.pkg --version "$version" "$work/component.pkg"
productbuild --distribution Resources/Installer/distribution.xml --resources "$work/resources" \
    --package-path "$work" --version "$version" "build/dist/OpenArray30-$version.pkg"

# 檔名需與 Release.updateAssetName 一致。
rm -f build/dist/OpenArray30.zip
ditto -c -k --keepParent "$app" build/dist/OpenArray30.zip
echo "完成：build/dist/OpenArray30-$version.pkg"
