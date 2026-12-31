# OpenArray30

macOS 上只有行列 30 的輸入法，外加一個拿來救急的注音：忘記字形或拆不出來時，按一下快速鍵切到注音，打出字的同時看到它的行列字根，下次就會拆了。

對照表（`.cin`）與行列的操作方式取自 [OpenVanilla](https://github.com/openvanilla/openvanilla)，注音詞庫取自[小麥注音](https://github.com/openvanilla/McBopomofo)，其他輸入法與模組都拿掉了。

另有 [Android 版](android/README.md)（基本版）。

## 安裝

需要 macOS 13 以上。

1. 到 [Releases](https://github.com/metalnow/openarray30/releases/latest) 下載 `OpenArray30-版本.pkg`。
2. 打開它並照指示安裝，不需要管理者密碼。
3. 從輸入法選單選擇「行列30」。如果沒有出現，請登出再登入，再到「系統設定 → 鍵盤 → 輸入方式」加入。

安裝程式沒有經過 Apple 公證，第一次打開會被 macOS 擋下。請到「系統設定 → 隱私權與安全性」，在下方按「強制打開」。

也可以從原始碼安裝（需要 Xcode 或 Command Line Tools）：

```bash
Tools/install.sh
```

### 更新

輸入法每天檢查一次 GitHub Releases，有新版時會跳出視窗，按「立即更新」就會自動下載、驗證並換成新版。也可以從輸入法選單選「檢查更新…」。自動檢查可在偏好設定關閉。

更新檔會核對 GitHub 公布的 SHA-256、版本號與程式碼簽章的完整性，不符就不會安裝。

### 移除

刪掉 `~/Library/Input Methods/OpenArray30.app` 再重新登入即可。

## 使用

### 切換行列與注音

預設是 **⌥Z**，可在「偏好設定」改成其他組合鍵（例如 ⌃空白鍵、⇧空白鍵、F1），或是單獨按一下左右 Shift、Control、Option。

也可以打開「注音打完一個字後自動切回行列」，臨時查一個字就不必再切回來。

### 行列

| 按鍵 | 作用 |
| --- | --- |
| 字根，再按空白鍵 | 送出；有多個字時進入選字 |
| 字根，再按數字鍵 | 選取提示中的簡碼或候選字 |
| 字根，再按 `'` | 查詞彙，例如 `,,,'` → 米糕 |
| `w` 或 `hg` 加數字 | 符號表 |
| `?`、`*` | 萬用字元，代表一個或任意個字根，候選字旁會顯示完整字根 |

用選字鍵選字或選關聯詞後，會顯示那個字的字根，可在偏好設定關閉。送出的字若有特別碼而你沒用到，會提示特別碼。

### 注音

標準（大千）鍵盤，可以連續打整個詞或句子，聲調可打可不打。例如打 `ㄉㄚㄒㄧㄠ` 就會出現「大小、大笑、打消…」。

| 按鍵 | 作用 |
| --- | --- |
| Enter | 直接送出第一個候選 |
| Shift＋數字鍵 | 邊打邊選候選字（此時數字鍵是注音，所以要加 Shift） |
| 空白鍵或方向鍵 | 進入選字，之後直接按數字鍵選取 |
| 標點 | 連同第一個候選一起送出 |

只選前面幾個字時，剩下的注音會留著繼續選。只打一個音節而沒打聲調時，常用的一聲字排在最前面。

想用傳統逐字輸入（一聲按空白鍵，打完聲調立即選字），可以在輸入法選單關閉「注音連續輸入」。

候選字旁顯示行列字根，選字後再顯示完整拆碼、簡碼與特別碼，例如：

> 溫　3⇣0⇡7⇡ CPU、3⇣0⇣7⇡ C/U　簡碼 3⇣0⇣ C/+7　特別碼 7⇡3⇣ UC

`3⇣` 表示第 3 行下排，`⇡` 是上排，`-` 是中排。字根可以顯示成鍵位、英文字母，或兩者都顯示。

### 選字與關聯詞

- 選字：數字鍵選取，空白鍵翻頁（只有一頁時送出第一個字），方向鍵移動（直列時左右鍵翻頁，橫列時上下鍵翻頁），Enter 送出，Backspace 回到輸入中的字根。
- 排列：預設直列，可在輸入法選單的「候選字橫列」或偏好設定改成橫列；橫列時字根顯示在字的下面。
- 關聯詞：送字後自動出現，按 **Shift＋數字鍵** 選取；不理它繼續打字就會消失。

### 打字音效

從輸入法選單打開「打字音效」後，打字會有肉球輕拍聲，Enter 是長喵，每送出 15–25 個字會隨機喵一聲。預設關閉，音量可在偏好設定調整。

### 英文與數字

按住 Shift 可以直接打小寫英文，Caps Lock 開啟時則是一般英數輸入。

## 開發

```
DataTables/            .cin 對照表
Sources/ArrayCore/     輸入法邏輯，純 Swift，不依賴 macOS
Sources/OpenArray30/   InputMethodKit 外殼、候選字視窗、偏好設定
Tests/                 ArrayCore 的測試
Tools/                 編譯、安裝與產生注音表的腳本
```

`swift test` 跑測試。`OpenArray30 render-preview <目錄>` 會把候選字視窗與偏好設定畫成 PNG，不必安裝就能檢查外觀。

`DataTables/zhuyin.cin` 由 `Tools/build-zhuyin.py` 合併 OpenVanilla 的 `bpmf.cin`（常用字序）與 `bpmf-ext.cin`（罕用字）產生。`DataTables/zhuyin-phrases.tsv` 由 `Tools/build-phrases.py` 從[小麥注音](https://github.com/openvanilla/McBopomofo)的詞庫與詞頻產生。注音模式的標點定義在 `DataTables/zhuyin-punctuation.cin`，可自行修改。

### 釋出新版本

到 GitHub 的 Actions → Release → Run workflow，輸入版本號（例如 `0.2.0`）；或推送 `v0.2.0` 這樣的標籤。測試通過後，會自動建立 Release 並附上安裝程式與更新檔，已安裝的使用者會在一天內收到通知。

`Tools/build-pkg.sh` 可在本機製作安裝程式。

## 授權

MIT，見 [LICENSE.txt](LICENSE.txt)。
