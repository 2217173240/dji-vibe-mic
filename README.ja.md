# dji-vibe-mic

<img align="right" width="92" src="Docs/Icon.png" alt="白く光るプロンプトと緑のカーソルをあしらった黒い送信機">

[简体中文](README.md) · [English](README.en.md) · **日本語** · [한국어](README.ko.md)

**ボタンはひとつ。操作は3つ。どのアプリでも。**

初代 DJI Mic Mini のペアリングボタンで、Codex やほかの入力欄に少しずつ話して書き、取り消し、送信できます。集音はマイクに、文字起こしはデスクトップの音声入力機能に、編集は手元のアプリに。メニューバーのこのツールは、三者をつなぎます。

**独立したオープンソースプロジェクトです。** DJI、OpenAI、Apple との提携関係はなく、各社の公認製品でもありません。

https://github.com/user-attachments/assets/f3b2d592-d40e-4134-9ace-d2b3f686f45a

[インストール](#install) · [初期設定](#setup) · [更新と削除](#update) · [Mac での検証結果](Docs/Verification.md) · [実機チェックリスト](Docs/Hardware.md) · [MIT](LICENSE)

| ペアリングボタン | 初期設定 | 操作 |
| --- | --- | --- |
| 1 回 | ⌃⌥D | 音声入力を開始。もう一度押すと終了 |
| 2 回 | Return ↩ | アプリに応じて送信、改行、または確定 |
| 3 回 | ⌘Z | エディタで直前の操作を取り消す |

**初代送信機と USB レシーバーでの動作確認はこれからです。** まず「試し押し」で、次に空のローカル文書で間隔を確かめてください。3 回目の信号が丸ごと届かなかった場合、2 回押しとして認識されることがあります。

<a id="install"></a>
## Homebrew でインストール

Apple シリコン搭載 Mac、macOS 26 以降、標準の場所にインストールした [Homebrew](https://brew.sh/)、Swift 6.2 以降と macOS 26 以降の SDK を含む Xcode または Command Line Tools が必要です。ツールがなければ、先に `xcode-select --install` を実行します。

```sh
brew install --cask misakago/tap/dji-vibe-mic
```

[Tap](https://github.com/Misakago/homebrew-tap) がタグに対応するソースの SHA256 を検証し、一般ユーザー権限で次の 2 点をローカルビルドして署名します。

- `/Applications/dji-vibe-mic.app` — Finder または Spotlight で `dji-vibe-mic` を検索して起動できます。
- `/Library/Audio/Plug-Ins/HAL/DictationInput.driver` — 「听写麦克风」という専用の仮想マイクを追加します。

オーディオプラグインの書き込み時に macOS が管理者の承認を求めます。ローカルのアドホック署名を使用し、**Apple の公証は受けていません**。Gatekeeper は有効のまま、Homebrew は通常のユーザーで実行してください。インストーラはオーディオサービスを再起動しません。「待加载」と表示されたら、都合のよいときに Mac を再起動してください。

以前のローカル版から移行する場合も、音声入力を終えて同じコマンドを実行します。`~/Applications` 内の同名アプリも確認し、設定を引き継ぎます。手動で複製した場合は「アプリケーション」の 1 つだけを残してください。署名が変わると macOS が再度許可を求めることがあります。

<a id="setup"></a>
## 初期設定

アプリの表示言語は簡体字中国語です。以下では画面と同じラベルを併記します。

1. 「设备」（デバイス）で「启动监听」を選びます。レシーバーはケースに入れたまま、送信機を 1 台だけ取り出します。ペアリングボタンを約 2 秒間押し、macOS の Bluetooth 設定で DJI Mic Mini に接続して、アプリの Bluetooth アクセスを許可します。
2. 「试按」（試し押し）で、ボタンから指の力を抜きながら約 0.3 秒間隔で押します。実機がなくても画面の 3D マイクをクリックできます。側面ボタンと下のカードに動作が反映されます。この画面ではショートカットを送信しません。
3. 「待机」（待機中）になったら、**音声入力を行うクライアントだけで「听写麦克风」を選択**します。例えば ChatGPT デスクトップ版の音声入力設定でマイクを指定し、1 回押すと開始、もう 1 回で終了するグローバルショートカットを ⌃⌥D に設定します。両方の機能に対応する Codex を使う場合も、割り当ては 1 アプリだけにします。macOS のデフォルト入出力はそのままにします。
4. 「辅助功能」（アクセシビリティ）を許可し、「试按」を終了してメニューを閉じます。空の文書でキーボードから試してから、実機のボタンを使ってください。「快捷键」で 3 つの割り当てを変更できます。Esc でキャンセルします。1 回押しは音声入力と同じキーにします。

入力欄にカーソルを置き、1 回押して話し、もう一度押します。文字が表示されたら、次の段落を追加できます。3 回押すと取り消し、内容を確認して 2 回押すと送信です。取り消す範囲はエディタによって異なります。このツールは本文を読まず、挿入の完了も判定しません。

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/Menu-dark.png"><img src="Docs/Screenshots/Menu.png" width="236" alt="メニューバーのショートカットと操作ボタン"></picture>
</p>

<table><tr>
<td width="33%" valign="top"><picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/Device-dark.png"><img src="Docs/Screenshots/Device.png" width="320" alt="デバイス、権限、音声入力用マイク、ソフトウェア更新"></picture></td>
<td width="33%" valign="top"><picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/Shortcuts-dark.png"><img src="Docs/Screenshots/Shortcuts.png" width="320" alt="ショートカットと連続押しの間隔"></picture></td>
<td width="33%" valign="top"><picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/Practice-dark.png"><img src="Docs/Screenshots/Practice.png" width="320" alt="3D 送信機を 3 回押すと「取り消し」が点灯"></picture></td>
</tr></table>

実際の画面は GitHub の表示モードに合わせて切り替わります。メニューは一時停止中、デバイス画面は許可前、試し押しは画面上での操作です。動画の実機操作はアニメーションで、Codex の画面はサンプル文書を使った再現です。

## オーディオとプライバシー

- Bluetooth を優先します。接続中はペアリングボタンを監視し、仮想マイクを読み取るアプリがある間だけ音声をデコードまたは転送します。最後のアプリが入力を解放すると処理を止めます。一時停止中は無音です。
- Bluetooth が切れた場合、許可済みの対応する DJI USB レシーバーがあれば切り替え、復帰後は Bluetooth に戻ります。両方使えない場合は無音です。送信機とレシーバーは事前にペアリングしてください。ソフトウェアでペアリングは変更できません。
- 直接接続には Bluetooth、ショートカットの送信にはアクセシビリティが必要です。このアプリが入力監視を使うのは USB ボタン、マイク権限を使うのは USB 音声の転送時だけです。音声入力クライアントの権限は別です。
- システムのデフォルト入力、出力、サウンドエフェクトの出力を変更しません。内蔵マイクにも切り替えません。仮想マイクは許可されたほかのアプリも利用できます。使用状況は全利用者の合計で、特定のアプリや音声入力の意図は判別できません。
- 音声の保存やアップロード、入力欄やクリップボードの読み取り、システム全体のキー入力の記録は行いません。文字起こしは選んだクライアントが担当します。通信は更新確認とインストール時に限ります。「软件更新」を右クリックすると匿名の診断情報をコピーできます。自動送信はありません。

検出できたパケット欠落、フォーカスの移動、キーボードやマウスの操作、接続の切り替えがあると、判定中の操作を取り消します。USB HID では複数の送信機を区別できない場合があるため、レシーバー 1 台につき送信機 1 台を推奨します。[プロトコル](Docs/Protocol.md)と[インターフェイスの確認](Docs/Interface.md)も参照してください。

<a id="update"></a>
## 更新と削除

「设备 → 软件更新」（ソフトウェア更新）でバージョン番号をクリックするとリリースノートが開きます。正式版の自動確認は 1 日に最大 1 回です。失敗時は間隔を延ばします。手動確認はいつでも可能です。「更新」をクリックすると、使用が終わるのを待って Homebrew 経由で更新し、設定を引き継いで再起動します。正常で同じバージョンのドライバは維持し、変更が必要な場合は事前にお知らせします。ローカル版は [Homebrew に移行](#install)できます。

ターミナルからも更新できます。

```sh
brew upgrade --cask dji-vibe-mic
```

音声入力を終了し、クライアントで別の入力を選んでから削除してください。次のコマンドでアプリ、ログイン項目、仮想マイクを削除し、設定を残します。

```sh
brew uninstall --cask dji-vibe-mic
```

設定も削除する場合は `brew uninstall --cask --zap dji-vibe-mic` を使います。次回の再起動まで macOS のデバイス一覧に項目が残ることがあります。

<a id="repair"></a>
## 仮想マイクの修復

| 「设备」の表示 | 対処 |
| --- | --- |
| 待机 | 読み込み済みです。クライアントで「听写麦克风」を選んだか確認します。 |
| 静音 | 一時停止、送信機の接続、USB の許可を確認します。 |
| 待加载、待重新加载 | インストール済みです。都合のよいときに Mac を再起動します。再インストールは不要です。 |
| 组件缺失、组件损坏、版本不匹配 | 音声入力を終了し、`brew reinstall --cask misakago/tap/dji-vibe-mic` を実行して「重新检查」をクリックします。 |
| 不可用 | 「重新检查」で再確認します。解決しない場合は[確認手順](Docs/Hardware.md)を参照してください。 |

## ソースからビルド

リポジトリのルートで `./Scripts/build.sh` を実行します。ビルドだけではシステムにインストールされません。両方のコンポーネントをインストールするには次を実行します。

```sh
./build/Delivery.noindex/Deploy install /Applications "$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)"
```

ソース版は `./build/Delivery.noindex/Deploy remove-source /Applications` で削除します。Homebrew 版は Homebrew で管理してください。別途コーデックや Blender を用意する必要はありません。[テストと配布](Docs/Distribution.md)も参照してください。

## ライセンスとクレジット

独自コードは [MIT](LICENSE) で公開しています。[Google liblc3](Vendor/liblc3/UPSTREAM.txt) と [Apache 2.0 ライセンス](Vendor/liblc3/LICENSE)を同梱しています。アプリアイコンのターミナル記号は独自のデザインです。モデル上の銘板は機器を識別するためのものです。商標はそれぞれの権利者に帰属します。

- プロトコルとレシーバーの参考資料は [MicFlow](https://github.com/Lucas-learner/MicFlow) · [dji-mic-mini](https://github.com/josh-vincent/dji-mic-mini) · [mickey](https://github.com/shaanguan/mickey) です。
- 動画の親指には [WebXR Input Profiles](https://github.com/immersive-web/webxr-input-profiles/tree/f4992299601614adbfefd398dc8e281556bb7444/packages/assets/profiles/generic-hand)（[MIT © 2019 Amazon](https://github.com/immersive-web/webxr-input-profiles/blob/f4992299601614adbfefd398dc8e281556bb7444/packages/assets/LICENSE.md)）を使い、ポーズを調整してレンダリングしました。デモ画面は [codex-web](https://github.com/0xcaff/codex-web) を参考に描き直しました。
