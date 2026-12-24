#!/bin/bash
# 從原始碼編譯，並安裝到 ~/Library/Input Methods。
set -euo pipefail
cd "$(dirname "$0")/.."

Tools/build-app.sh

target="$HOME/Library/Input Methods/OpenArray30.app"
mkdir -p "$(dirname "$target")"
rm -rf "$target"
ditto build/OpenArray30.app "$target"
# 結束舊版；系統會在下次切到輸入法時啟動新版。
killall OpenArray30 2>/dev/null || true
"$target/Contents/MacOS/OpenArray30" install
