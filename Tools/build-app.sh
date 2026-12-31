#!/bin/bash
# 編譯並組成 build/OpenArray30.app。UNIVERSAL=1 會同時支援 Apple Silicon 與 Intel（需要 Xcode）。
# VERSION=1.2.3 會覆寫 Info.plist 裡的版本號。
set -euo pipefail
cd "$(dirname "$0")/.."

flags=(-c release)
if [[ "${UNIVERSAL:-0}" == 1 ]]; then
    flags+=(--arch arm64 --arch x86_64)
fi

swift build "${flags[@]}" --product OpenArray30
binary="$(swift build "${flags[@]}" --show-bin-path)/OpenArray30"

app=build/OpenArray30.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources/DataTables" "$app/Contents/Resources/Sounds"
cp "$binary" "$app/Contents/MacOS/"
cp Resources/Info.plist "$app/Contents/"
if [[ -n "${VERSION:-}" ]]; then
    plutil -replace CFBundleShortVersionString -string "$VERSION" "$app/Contents/Info.plist"
    plutil -replace CFBundleVersion -string "$VERSION" "$app/Contents/Info.plist"
fi
cp Resources/*.tiff Resources/*.icns "$app/Contents/Resources/"
cp DataTables/*.cin DataTables/*.tsv "$app/Contents/Resources/DataTables/"
if [[ "${UNIVERSAL:-0}" == 1 ]]; then
    # 確認兩種處理器的版本都在裡面。
    lipo "$app/Contents/MacOS/OpenArray30" -verify_arch arm64 x86_64
    lipo -info "$app/Contents/MacOS/OpenArray30"
fi
cp Resources/Sounds/*.wav "$app/Contents/Resources/Sounds/"
codesign --force --sign "${CODESIGN_IDENTITY:--}" "$app"
echo "完成：$app"
