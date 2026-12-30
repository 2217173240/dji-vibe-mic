# dji-vibe-mic

<img align="right" width="10%" src="Docs/Icon.png" alt="黑色發射器、銀色 DJI 銘牌和藍色指示燈">

[English](README.md) · [简体中文](README.zh-Hans.md) · **繁體中文** · [日本語](README.ja.md) · [한국어](README.ko.md)

**一個按鈕。三個動作。任何 App。**

用 DJI Mic 的配對鍵，在各種輸入欄位分段聽寫、送出和還原。麥克風收音，聽寫用戶端負責語音辨識（ASR），使用中的 App 負責編輯。可在 Codex 中用語音寫程式，也可搭配其他支援全域聽寫快捷鍵的用戶端寫作。

**獨立第三方開放原始碼專案**，與 DJI、OpenAI 或 Apple 並無隸屬、合作或背書關係。

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/zh-Hant/Selector-dark.gif">
    <img src="Docs/Screenshots/zh-Hant/Selector.gif" width="470" alt="按一下喚醒，等「還原」亮起再按一下確認。第二輪不再按，等候選單自行消失。">
  </picture>
</p>

[安裝](#install) · [連接裝置](#setup) · [設定 Codex](#codex) · [更新與移除](#update)

**操作方式** · 按一下開啟選單，想要的動作亮起時再按一下確認。等候選單消失即可取消。**Codex 正在使用 dji-vibe-mic 聽寫時，短按一次即可結束**，不會開啟選單。

| 預設節拍 | 快速鍵 | 動作 |
| --- | --- | --- |
| 第一拍 | ⌃⌥D | 開始聽寫，聽寫中短按一次結束 |
| 第二拍 | Return ↩ | 送出、換行或確認，視使用中的 App 而定 |
| 第三拍 | ⌘Z | 還原編輯器中的上一個動作 |

預設順序為 **聽寫 → 送出 → 還原**。可在「快速鍵 → 節拍順序」調整。升級會保留原有順序。變更順序不會影響各動作的快速鍵。

**快速鍵 → 僅使用聽寫** 預設關閉。開啟後，短按一次開始，再按一次結束。此模式不顯示選單，也不會觸發送出或還原，無須校正節拍。兩種模式都請避免快速連按兩下。

**為什麼不用快速連按？** 第一代 DJI Mic Mini 的韌體可能將快速連按兩下配對鍵解讀為切換連線模式。[DJI 的說明](https://repair.dji.com/help/content?customId=01700007737&spaceId=17&re=CN&lang=zh-CN&documentType=&paperDocType=ARTICLE)提到，在藍燈閃爍時這麼做會切回接收器模式。我們在 Mac 已透過藍牙連線、藍燈恆亮時也遇過綠燈閃爍、連線中斷的情況。Mac 無法攔截韌體的動作，因此選單採用兩次分開的短按。若綠燈閃爍，請停止連按並[重新連線](#setup)。

**為什麼要校正？** 你在「聽寫」亮起時按下按鍵，Mac 收到藍牙訊號時可能已是下一拍。不同發射器的延遲和每個人的按鍵節奏都有差異。校正會依照你實際按下的時間估算偏差，讓試按與日常操作共用同一套判定方式。校正無法改變韌體的行為。

[本機驗證](Docs/Verification.md) · [實機測試](Docs/Hardware.md) · [硬體比較](Docs/HardwareFamily.md) · [回歸與音訊測試](Docs/Validation.md)

### 2.0 · 試試手上的 DJI Mic

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/en/Models-dark.png"><img src="Docs/Screenshots/en/Models.png" width="610" alt="DJI Mic Mini · Mini 2 · Mini 2S · Mic · Mic 2 · Mic 3"></picture>
</p>

「試按」會跟隨可辨識的裝置。用左右箭頭或機型選單切換六款 3D 預覽，不會變更連線。共用接收器未必能辨識發射器機型。點選機身下方的相容性狀態，即可查看進度或回報結果。

**第一代 DJI Mic Mini** 是實測基準。下方藍牙配對步驟以第一代為例，其他機型請依各自的手冊操作。

**DJI Mic Mini 2 · 實驗性藍牙支援**　只連接一個發射器，先在「試按」中校正，再用空白文件測試。感謝 [John15263](https://github.com/John15263/dji-vibe-mic/commit/eefa84fb1ba849228d4b52cfe9f49ecfa65455fb) 提供辨識型號的方法，以及 [bruiselea](https://github.com/bruiselea/dji-vibe-mic-mini2/blob/a76c1f260e905130b96c496f134266059bac19c8/Docs/Mini2.ja.md) 在一部 Mini 2 上驗證按鍵回報和音訊解碼。此型號的完整聽寫、送出、還原與接收器連線仍待實機驗證。

**DJI Mic Mini 2S、DJI Mic 2、DJI Mic 3 與初代 DJI Mic** 已開放實機試用。偵測到相容的藍牙序列埠或接收器按鍵介面後，會嘗試第一代 Mini 的通訊協定。初代 Mic 請先試接收器。這四款仍待實機驗證，能收音不代表能控制按鍵。

感謝 [qzz0518](https://github.com/Misakago/dji-vibe-mic/pull/4) 找出使用完整版 Xcode 時的 Homebrew 編譯問題。

### 社群開發計畫 · WIP

- [更多 DJI 麥克風](https://github.com/Misakago/dji-vibe-mic/issues/5) · 請只連接一枚發射器，在「試按」中測試。歡迎提交 Issue 或 PR，註明機型、韌體、連線方式，以及實體按鍵、收音和重新連線的結果。請勿附上錄音或裝置識別碼。
- **Windows 11** · 本專案目前僅提供 macOS 版。歡迎使用第一代 Mic Mini 測試 [USB 接收器](https://github.com/Misakago/dji-vibe-mic/issues/6)或[藍牙直連](https://github.com/Misakago/dji-vibe-mic/issues/7)。接收器的實作可參考 [HYAIPE](https://github.com/HYAIPE/dji-viber-mic/tree/4e1697301d8779942a7da21e3fe2fc1d74ae74ac) 和 [AugmentedCamel](https://github.com/AugmentedCamel/dji-vibe-mic/tree/4530602bc5ab2fd95d5ce81c6d7599c9c981176a/Windows) 的開源 fork。邀請 [@2217173240](https://github.com/2217173240) 和社群夥伴一起開發 Windows 版。

接收器研究感謝 [taka-stack](https://github.com/Misakago/dji-vibe-mic/pull/1) · [JosssphZhou](https://github.com/JosssphZhou/dji-vibe-mic/tree/19999a68efb7a3e627e7ffb2cd94dfa71f75ffc3) · [Mic Control](https://miccontrol.app/blog/dji-receivers-same-usb-id/)

<a id="install"></a>
## 用 Homebrew 安裝

需要配備 Apple 晶片的 Mac、macOS 26 或以上版本，以及安裝在標準路徑的 [Homebrew](https://brew.sh/)。

```sh
brew install --cask misakago/tap/dji-vibe-mic
```

如果 Homebrew 詢問是否信任此 Cask，請先核對名稱為 `misakago/tap/dji-vibe-mic` 再確認。

**新 Mac 只需安裝 Apple [命令列工具](https://developer.apple.com/documentation/xcode/installing-the-command-line-tools/)，無須安裝完整的 Xcode。** 若尚未安裝，請執行 `xcode-select --install`，依照系統提示完成安裝後再執行上方指令。若工具版本過舊，可到「系統設定 → 一般 → 軟體更新」更新。編譯需要 Swift 6.2 或以上版本，以及 macOS 26 或更新版本的 SDK。

[Homebrew Tap](https://github.com/Misakago/homebrew-tap) 會驗證對應 Git 標籤的原始碼 SHA256，再以一般使用者身分在本機編譯、簽署並安裝以下兩項。

- `/Applications/dji-vibe-mic.app`
- `/Library/Audio/Plug-Ins/HAL/DictationInput.driver`，提供獨立的「dji-vibe-mic」音訊輸入。

首次透過 Homebrew 安裝後，App 會自動開啟「裝置」頁面。之後可以從 Finder 或 Spotlight 開啟。

將音訊元件寫入系統目錄時需要管理者授權。App 在本機簽署，**尚未經 Apple 公證**。無須關閉 Gatekeeper、更改系統安全性設定或使用 sudo 執行 Homebrew。安裝程式不會重新啟動音訊服務。若顯示「待載入」，請參閱[修復虛擬麥克風](#repair)。

從本機舊版移轉時，請先結束聽寫，再執行相同的安裝指令。安裝程式會檢查現有的 App，移轉 `~/Applications` 中的同名副本並保留偏好設定。若曾自行拷貝 App，請只保留「應用程式」中的一份。從 1.0.3 起，安裝程式會在登入鑰匙圈中保留專用簽署識別資訊。首次從舊簽章移轉時，macOS 可能會要求重新允許藍牙和輔助使用。之後的更新會沿用相同的簽署識別資訊。

<a id="setup"></a>
## 第一次使用

在「裝置 → 介面語言」可選擇繁體中文、簡體中文、英文、日文、韓文或跟隨系統。請在聽寫 App 選擇「dji-vibe-mic (Virtual)」。驅動程式 2.1.2 更改了裝置名稱，UID 維持不變。若仍顯示舊名稱，請在方便時重新啟動 Mac，然後重新開啟聽寫 App。

**送出快速鍵需要輔助使用權限。** 按一下「裝置 → 輔助使用 → 開啟設定…」，在「系統設定」中允許 dji-vibe-mic。若清單中找不到，請按「＋」從「應用程式」加入。授權後狀態會自動更新。試按和設定指南不會送出快速鍵。若只要聽寫，請在連接前開啟「快速鍵 → 僅使用聽寫」，並略過第 2、3 步。

**使用接收器？** 先將發射器與 DJI 接收器配對，再用 USB 傳輸線將**接收器**接上 Mac。在「裝置 → 連線方式」選取「接收器優先」，接收器無法使用時會改用藍牙。若要固定使用接收器，請選「僅接收器」。按鍵需要輸入監控權限，接收器音訊需要麥克風權限。只用接收器時可略過藍牙配對與校正。 實驗性接收器每次重新接上後，請先在「試按」中短按一次**實體配對鍵**以啟用快捷鍵。點選模型只能模擬按鍵。

1. 若「裝置」頁面顯示「開始監聽」，請按一下。只取出一個發射器，讓指示燈保持開啟，接收器留在充電盒內。按住配對鍵約 2 秒，在 macOS 的藍牙設定中連接 DJI Mic Mini，並允許 App 取用藍牙。
2. **首次使用藍牙選單時必須校正。** 回到 App 會自動進入「試按 → 校正…」。若 App 在背景執行，短按一次配對鍵即可開啟指南。依照提示選擇六次。每次先短按並完全放開，等目標亮起、進度到一半時再按一下。最後一輪只喚醒選單，等候選單自行消失。按一下「使用此節奏」儲存。若中途離開，藍牙快速鍵仍會停用。
3. 在「試按」用實體按鍵確認三個動作，也可按一下 3D 麥克風練習。選擇「聽寫」後，短按一次結束模擬聽寫，再練習送出和還原。試按不會送出快速鍵。第一拍從 550 ms 開始，在兩拍之間按下會取消。選單會配合系統的深色或淺色外觀。在「快速鍵」可調整每拍長度和提示顏色。每個發射器與節拍長度的組合都會在本機保留各自的校正結果。接收器無須校正。
4. 結束「試按」，確認「裝置 → 虛擬麥克風」顯示 **dji-vibe-mic**，再將游標移到輸入欄位。找不到裝置時，請參閱[修復虛擬麥克風](#repair)。

**聲音輸出保護預設開啟。** 即使只有一聲提示音透過 DJI 播放，也可能中斷按鍵回報。連線時若 macOS 將輸出切換到 DJI，App 會嘗試分別回復先前的聲音和提示音輸出。若啟動時已選擇 DJI，或原本的耳機已中斷連線，請在「裝置 → 聲音設定…」選擇適合的裝置。App 不會自行改用揚聲器。使用其他音訊管理工具時，可在「裝置 → 診斷…」關閉「保護聲音輸出」。

<details>
<summary>檢視藍牙校正介面（使用模擬按鍵資料）</summary>

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/zh-Hant/Calibration-dark.png"><img src="Docs/Screenshots/zh-Hant/Calibration.png" width="420" alt="檢視藍牙校正介面（使用模擬按鍵資料）"></picture>
</p>

</details>

<a id="codex"></a>
### 設定 Codex

**按鍵與聲音是兩條獨立的路徑。** Codex 使用桌面版的全域聽寫。使用者或 Agent 只要確認麥克風與快速鍵設定一致，無須 API 金鑰、外掛模組或修改 `config.toml`。

| 步驟 | 運作方式 | 請確認 |
| --- | --- | --- |
| 收音 | DJI Mic → dji-vibe-mic → 獨立虛擬輸入 | 只在 ChatGPT 的「語音」選擇「dji-vibe-mic (Virtual)」，無須更改 macOS 預設輸入。 |
| 聽寫 | 開始或結束聽寫時，App 送出一次 ⌃⌥D。 | 兩邊的單按快速鍵必須一致。 |
| 編輯 | 桌面版將文字插入目前的輸入欄位。還原和送出分別觸發 ⌘Z 和 Return。 | 先將游標移到 Codex。使用中的編輯器決定還原範圍，以及 Return 是送出還是換行。 |

按一下 **裝置 → 設定 Codex ↗**，[新版 ChatGPT 桌面版](https://help.openai.com/en/articles/20001276-moving-to-the-new-chatgpt-desktop-app)會開啟設定首頁，旁邊會顯示可拖移的圖文指南。請在側邊欄手動選擇 **語音**，再完成下列兩項設定。按一下「檢視螢幕截圖」即可離線參照簡體中文的原始畫面。

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/zh-Hant/Guide-dark.png"><img src="Docs/Screenshots/zh-Hant/Guide.png" width="380" alt="設定指南中的虛擬麥克風與單按快速鍵"></picture>
</p>

1. 在 **一般 → 麥克風** 選擇 **dji-vibe-mic (Virtual)**。這項設定同時適用於 ChatGPT 聽寫和語音聊天。無須更改 macOS 預設輸入。
2. 找到 **聽寫 → 全域聽寫 → 單按快速鍵**，按一下這一列右側的按鈕，設定為 **⌃⌥D**（Control + Option + D）。輕按一次開始，再按一次停止。上方的「ChatGPT 語音輸入」和按住說話的快速鍵都可以維持原樣。

回到 dji-vibe-mic，確認「快速鍵 → 聽寫」也是 **⌃⌥D**。若要更改，請同步更新兩邊的設定。設定時按 Esc 可取消。只在一個聽寫 App 註冊這組快速鍵。

**疑難排解**　先按「測試聽寫」，必要時再用下方的鍵盤測試比對。若聽寫列沒有出現，請檢查全域聽寫的單按快速鍵是否正確或與其他快速鍵衝突。若聽寫列出現但沒有聲音，請檢查所選麥克風、權限及虛擬輸入狀態。若鍵盤操作正常，只有實體按鍵無效，請確認已完成校正、結束試按並允許輔助使用。使用 Agent 測試時，請用空白文件，以免送出真實訊息。

開啟「裝置 → 診斷…」可檢視按鍵來源、校正、最近一次確認結果、送出按鍵的權限、已載入的驅動程式、音量及錯誤次數。只有實際傳送音訊時才顯示音量。透過藍牙直接連線時，「裝置 → 藍牙」會顯示 macOS 回報的發射器電量。只有在裝置頁面顯示時才會約每分鐘更新一次。使用 USB、沒有讀數或無法辨識唯一的發射器時，會隱藏百分比。「執行中」只代表已開啟 Codex。只有在確認 Codex 或內建的輔助程式正在讀取此輸入時，才會顯示「正在使用虛擬麥克風」。

**裝置 → 全域聽寫 → 測試聽寫** 會啟動真正的全域聽寫。請讓設定視窗保持在最前方，輕觸麥克風即可。測試會依序檢查 Codex 聽寫列是否出現、Core Audio 能否確認 Codex 正在讀取「dji-vibe-mic」，以及寫入該裝置的音訊是否有訊號。聲音由聽寫 App 處理，測試不會檢查聽寫文字。

若已有聽寫或錄音進行中，測試不會送出按鍵。授權後可自動測試 ⌃⌥D 等 Control–Option–字母組合，其他情況請依照提示用鍵盤測試。請讓設定視窗保持在最前方。約 3 秒後或按「結束測試」時，App 會確認仍是同一次錄音，再送出一次快速鍵，並等候聽寫列消失、Codex 釋放輸入。若無法確認是否結束，請先查看聽寫列，僅在仍在聽寫時按一次快速鍵。

若快速鍵遭到攔截，請先查看「裝置 → 診斷… → 最近一次確認」，再檢查「系統設定 → 隱私權與安全性 → 輔助使用」。從按下到確認，請讓目標輸入欄位保持在最前方。遭攔截的動作不會補送。

<details>
<summary>檢視單按快速鍵的螢幕截圖（簡體中文，紅框標示）</summary>

<img src="Docs/Screenshots/Codex/SingleTap.png" width="680" alt="全域聽寫下方的「單按快速鍵」已設為 ⌃⌥D">

</details>

### 驗證聽寫

先在「文字編輯」建立空白文件，按一次 **⌃⌥D**，說幾個字，再按一次 **⌃⌥D**。看到文字後，將游標移到 Codex 的輸入欄位，改用發射器的配對鍵試一次。

選擇「聽寫」開始口述。**短按一次即可結束**，暫停說話時也一樣。如果 App 無法確認 Codex 正在聽寫，選單會照常出現。此時若仍需結束，請選擇「聽寫」。等文字出現後再補充下一段。若需更正，請選「還原」，檢查內容後再選「送出」。還原範圍由編輯器決定。App 無法判斷文字是否已插入。

選單列圖像右下角的麥克風表示 DJI 音訊已就緒，聽寫結束後仍會顯示。帶有斜線則表示已暫停或音訊暫時無法使用。只有在 App 讀取虛擬麥克風時才會處理音訊。配對鍵的連線狀態顯示在選單底部。

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/zh-Hant/Menu-dark.png"><img src="Docs/Screenshots/zh-Hant/Menu.png" width="236" alt="選單列的快速鍵與底部控制項"></picture>
</p>

<table><tr>
<td width="33%" valign="top"><picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/zh-Hant/Device-dark.png"><img src="Docs/Screenshots/zh-Hant/Device.png" width="320" alt="裝置、權限、虛擬麥克風和軟體更新"></picture></td>
<td width="33%" valign="top"><picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/zh-Hant/Shortcuts-dark.png"><img src="Docs/Screenshots/zh-Hant/Shortcuts.png" width="320" alt="三組快速鍵、提示顏色與每拍長度"></picture></td>
<td width="33%" valign="top"><picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/zh-Hant/Practice-dark.png"><img src="Docs/Screenshots/zh-Hant/Practice.png" width="320" alt="用3D 發射器試按"></picture></td>
</tr></table>

螢幕截圖來自原生 App，會配合 GitHub 的外觀切換。裝置頁面的發射器和電量為範例資料。選單顯示暫停狀態，試按頁面顯示模擬聽寫中的操作。

## 音訊與隱私權

- 開啟監聽後，只要保持連線就會解析配對鍵狀態。只有在 App 實際讀取虛擬麥克風時才會解碼或轉送音訊。最後一個 App 停止讀取後便會停止處理音訊。暫停時保持靜音。
- 預設為「藍牙優先」。兩種優先模式都會在首選連線無法使用時嘗試另一條連線，待首選連線恢復後自動切回。「僅藍牙」和「僅接收器」不會切換。切換時會取消尚未完成的操作。沒有可用音源時保持靜音。App 無法更改硬體配對。
- 藍牙直連需要藍牙權限。試按與設定 Codex 不需要輔助使用權限，圖文指南也不會讀取或操控 ChatGPT 的介面。透過實體按鍵送出快速鍵需要輔助使用權限。文字由 Codex 插入。送出和還原預設相當於按下 Return 和 ⌘Z。App 會確認最前方的視窗，不會檢查輸入欄位。Return 也可能是換行或確認按鈕，視使用中的 App 而定。只有接收器按鍵需要輸入監控，本 App 也只在轉送接收器音訊時需要麥克風權限。聽寫 App 的麥克風權限由 macOS 管理。
- App 只在記憶體中保留輸出選擇。不會更改系統預設輸入，也不會自行切換到內建麥克風。任何獲得授權的音訊 App 都能讀取虛擬輸入。只憑麥克風使用狀態無法判斷是否正在聽寫。單按結束前，App 會在按下時和放開後確認同一個 Codex 聽寫列和虛擬輸入的讀取來源，不讀取視窗標題、螢幕內容或聽寫文字。
- 本 App 不會儲存或上傳音訊，不讀取輸入欄位、剪貼簿內容或鍵盤輸入。聽寫 App 自行處理音訊並將結果寫入使用中的 App。除了檢查及安裝更新，本 App 不會主動連上網路。在「軟體更新」按滑鼠右鍵可將匿名診斷摘要拷貝到本機剪貼簿，不會自動送出。

偵測到封包遺失、切換視窗、其他鍵盤或滑鼠操作，以及切換裝置時，會取消尚未完成的動作。同一個接收器下的多個發射器可能無法透過 HID 區分，建議只配對一個。詳見[通訊協定與實作](Docs/Protocol.md)及[介面檢查](Docs/Interface.md)。

<a id="update"></a>
## 更新與移除

開啟「裝置 → 軟體更新」。App 每 24 小時自動檢查一次正式版，若網路連線失敗會延長間隔。從 1.0.4 起，每個新版本會在閒置時自動提醒一次，列出更新內容。按「稍後」可繼續使用目前版本。隨時可手動檢查，即使已是最新版或網路無法使用，也會顯示結果。按版本號可檢視完整版本說明。發現新版本後按「更新」，待閒置後，App 會透過 Homebrew 更新並重新開啟。運作正常且版本未變的驅動程式會保留。如需更新驅動程式，會事先提示。非 Homebrew 安裝可依照[上方步驟移轉](#install)。

也可以在「終端機」中更新。

```sh
brew upgrade --cask dji-vibe-mic
```

移除前請先結束聽寫，在聽寫 App 中改用其他輸入。下列指令會移除 App、登入項目和虛擬麥克風，並保留個人偏好設定，以便重新安裝。

```sh
brew uninstall --cask dji-vibe-mic
```

若要一併清除偏好設定，請改用 `brew uninstall --cask --zap dji-vibe-mic`。舊的音訊裝置可能要等到下次重新啟動 Mac 後才會從清單中消失。

<a id="repair"></a>
## 修復虛擬麥克風

| 裝置頁面的狀態 | 建議 |
| --- | --- |
| dji-vibe-mic | 已載入。請確認已在聽寫 App 中選擇「dji-vibe-mic」。 |
| 讀取中 · 靜音 | 檢查是否暫停監聽、發射器的連線狀態或 接收器權限。 |
| 待載入、待重新載入 | 無須重新安裝。請先停止播放、通話和錄音，再按「重新啟動音訊…」。確認並授權後，所有 App 的聲音會短暫中斷。也可以稍後重新啟動 Mac。 |
| 找不到元件、元件損壞、版本不符 | 結束聽寫，執行 `brew reinstall --cask misakago/tap/dji-vibe-mic`，再按「重新檢查」。 |
| 無法使用 | 先按「重新檢查」。若仍未恢復，請參閱[疑難排解步驟](Docs/Hardware.md)。 |

## 從原始碼編譯

在儲存庫根目錄執行 `./Scripts/build.sh`。單純編譯不會安裝系統元件。若要安裝編譯好的 App 和驅動程式，請執行下列指令。

```sh
./build/Delivery.noindex/Deploy install /Applications "$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)"
```

在本機從原始碼安裝的版本可用 `./build/Delivery.noindex/Deploy remove-source /Applications` 移除。透過 Homebrew 安裝的版本請繼續用 Homebrew 管理。編譯無須下載額外的編解碼程式庫，也不需要安裝 Blender。詳見[測試與發佈](Docs/Distribution.md)。

在本機的 Git 工作目錄執行 `./Scripts/verify.sh --full`，可完整測試 App、驅動程式與安裝流程。

## 授權與參考資料

原創程式碼依 [MIT](LICENSE) 授權。編解碼使用 [Google liblc3](Vendor/liblc3/UPSTREAM.txt)，隨 App 附上 [Apache 2.0 授權條款](Vendor/liblc3/LICENSE)。圖像和 3D 模型上的 DJI 銘牌用於辨識支援的硬體。商標歸各自權利人所有，不在本專案 MIT 授權範圍內。

- 通訊協定與接收器參考 [MicFlow](https://github.com/Lucas-learner/MicFlow) · [dji-mic-mini](https://github.com/josh-vincent/dji-mic-mini) · [mickey](https://github.com/shaanguan/mickey)。
