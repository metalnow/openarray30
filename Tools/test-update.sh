#!/bin/bash
# CI 用：真的安裝 pkg，再用已安裝的程式更新到 99.0.0。會動到目前帳號的輸入法。
set -euo pipefail
cd "$(dirname "$0")/.."

installed="$HOME/Library/Input Methods/OpenArray30.app"
version() { plutil -extract CFBundleShortVersionString raw "$installed/Contents/Info.plist"; }

installer -pkg "$(ls build/dist/OpenArray30-*.pkg)" -target CurrentUserHomeDirectory
before="$(version)"
echo "已安裝 $before"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
ditto "$installed" "$work/OpenArray30.app"
plutil -replace CFBundleShortVersionString -string 99.0.0 "$work/OpenArray30.app/Contents/Info.plist"

update() { "$installed/Contents/MacOS/OpenArray30" install-update "$1" "$2" 99.0.0; }
sha() { shasum -a 256 "$1" | cut -d' ' -f1; }
expect_rejection() {
    if update "$1" "$2"; then echo "應該拒絕：$3"; exit 1; fi
    [[ "$(version)" == "$before" ]]
}

# Info.plist 改過但沒有重新簽章，等同被竄改。
ditto -c -k --keepParent "$work/OpenArray30.app" "$work/tampered.zip"
expect_rejection "$work/tampered.zip" "$(sha "$work/tampered.zip")" "簽章無效"

codesign --force --sign - "$work/OpenArray30.app"
ditto -c -k --keepParent "$work/OpenArray30.app" "$work/good.zip"
expect_rejection "$work/good.zip" 0000 "雜湊值不符"

update "$work/good.zip" "$(sha "$work/good.zip")"
[[ "$(version)" == 99.0.0 ]]
codesign --verify --strict "$installed"
echo "更新測試通過：$before → $(version)"
