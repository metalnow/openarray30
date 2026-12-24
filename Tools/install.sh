#!/bin/bash
# 安裝到 ~/Library/Input Methods。
# 旁邊有 OpenArray30.app（下載的壓縮檔）就直接安裝，否則先從原始碼編譯。
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
app="$here/OpenArray30.app"
if [[ ! -d "$app" ]]; then
    "$here/build-app.sh"
    app="$here/../build/OpenArray30.app"
fi

target="$HOME/Library/Input Methods/OpenArray30.app"
mkdir -p "$(dirname "$target")"
rm -rf "$target"
ditto "$app" "$target"
# 下載來的版本沒有經過 Apple 公證，移除隔離標記才能執行。
xattr -dr com.apple.quarantine "$target" 2>/dev/null || true
# 結束舊版；系統會在下次切到輸入法時啟動新版。
killall OpenArray30 2>/dev/null || true
"$target/Contents/MacOS/OpenArray30" install
