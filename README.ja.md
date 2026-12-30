# dji-vibe-mic

<img align="right" width="10%" src="Docs/Icon.png" alt="銀色の DJI 銘板と青いランプが付いた黒い送信機">

[English](README.md) · [简体中文](README.zh-Hans.md) · [繁體中文](README.zh-Hant.md) · **日本語** · [한국어](README.ko.md)

**ボタンはひとつ。操作は3つ。どのアプリでも。**

DJI Mic のリンクボタンで、入力中のアプリに少しずつ話して書き、送信や取り消しができます。集音はマイク、音声認識（ASR）は音声入力アプリ、編集は使用中のアプリが担当します。Codex での音声コーディングにも、グローバルショートカットに対応する別の音声入力アプリでの執筆にも使えます。

**独立したオープンソースプロジェクトです。** DJI、OpenAI、Apple との提携関係はなく、各社の公認製品でもありません。

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/ja/Selector-dark.gif">
    <img src="Docs/Screenshots/ja/Selector.gif" width="470" alt="1 回押して呼び出し、取り消しが光ったらもう 1 回押して確定。押さずに待つとキャンセル。">
  </picture>
</p>

[インストール](#install) · [接続](#setup) · [Codex の設定](#codex) · [更新と削除](#update)

**操作方法** · 1 回押してメニューを開き、目的のアイコンが光ったらもう一度押して確定します。待つとキャンセルされます。**Codex が dji-vibe-mic で音声入力中なら、1 回押すだけで終了します。** メニューは開きません。

| 既定の順序 | 初期設定 | 操作 |
| --- | --- | --- |
| 1 拍目 | ⌃⌥D | 音声入力を開始。入力中は 1 回押して終了 |
| 2 拍目 | Return ↩ | アプリに応じて送信、改行、または確定 |
| 3 拍目 | ⌘Z | エディタで直前の操作を取り消す |

初期設定は **音声入力 → 送信 → 取り消し** です。「ショートカット → アクションの順序」で自由に並べ替えられます。アップデート時は以前の順序を維持します。並べ替えても各操作のキーは変わりません。

**ショートカット → 音声入力のみ** は初期設定でオフです。オンにすると 1 回押して開始し、もう 1 回で終了します。メニュー、送信、取り消しは使わず、拍の調整も不要です。どちらのモードでも素早い 2 回押しは避けてください。

**なぜ連打をやめたのか。** 初代 DJI Mic Mini のファームウェアは、ペアリングボタンの素早い 2 回押しをレシーバーモードへの切り替えとして扱うことがあります。[DJI の説明](https://repair.dji.com/help/content?customId=01700007737&spaceId=17&re=CN&lang=zh-CN&documentType=&paperDocType=ARTICLE)は青色点滅時の操作ですが、Mac に接続して青色に点灯している状態でも、緑色の点滅に変わり切断された例がありました。Mac 側でこの動作は止められません。1 回押してから、目的のアイコンが光るのを待ってもう一度押します。緑色に点滅したら連打をやめ、[再接続](#setup)してください。

**なぜ調整が必要なのか。** 「音声入力」の点灯中に押しても、Bluetooth の信号が Mac に届く頃には次の拍に移っていることがあります。送信機の遅延や押すタイミングには個人差があります。普段どおりに選んだ結果から時間のずれを推定し、試し押しと通常操作に同じ補正を適用します。ファームウェアの動作は変わりません。

[Mac での検証結果](Docs/Verification.md) · [実機チェックリスト](Docs/Hardware.md)

### 2.0 · お使いの DJI Mic を試す

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/en/Models-dark.png"><img src="Docs/Screenshots/en/Models.png" width="610" alt="DJI Mic Mini · Mini 2 · Mini 2S · Mic · Mic 2 · Mic 3"></picture>
</p>

「試し押し」では、識別できた機種を自動表示します。矢印や機種名から 6 機種の 3D プレビューを切り替えても、接続先は変わりません。共通レシーバーの場合、送信機の機種を特定できないことがあります。機種名の隣から対応状況を確認し、結果を報告できます。

**初代 DJI Mic Mini** が実機検証の基準です。以下の Bluetooth ペアリング手順は初代用です。他機種は各マニュアルに従ってください。

**DJI Mic Mini 2 · Bluetooth 接続に試験対応**　送信機を 1 台だけ接続し、「試し押し」で調整してから空の書類でお試しください。機種名の判定方法を示した [John15263](https://github.com/John15263/dji-vibe-mic/commit/eefa84fb1ba849228d4b52cfe9f49ecfa65455fb) さん、Mini 2 実機 1 台でボタン信号と音声の復号を確認した [bruiselea](https://github.com/bruiselea/dji-vibe-mic-mini2/blob/a76c1f260e905130b96c496f134266059bac19c8/Docs/Mini2.ja.md) さんに感謝します。音声入力全体、送信、取り消し、レシーバー接続は Mini 2 では未検証です。

**DJI Mic Mini 2S、DJI Mic 2、DJI Mic 3、初代 DJI Mic** も実機で試せます。互換性のある Bluetooth シリアルポートまたはレシーバーのボタン入力を検出すると、初代 Mini の通信方式を試します。初代 Mic はレシーバーからお試しください。4 機種は実機検証待ちです。音声とボタンは個別に確認してください。

フル版 Xcode での Homebrew ビルド問題を特定した [qzz0518](https://github.com/Misakago/dji-vibe-mic/pull/4) さんにも感謝します。

### コミュニティ開発計画 · WIP

- [DJI マイクの対応機種を拡大](https://github.com/Misakago/dji-vibe-mic/issues/5) · 送信機を 1 台だけ接続して「試し押し」でお試しください。機種、ファームウェア、接続方法、ボタン・音声・再接続の結果を Issue や PR でお知らせください。録音や機器の識別情報は不要です。
- **Windows 11** · 本プロジェクトでは現在 macOS 版のみを配布しています。初代 Mic Mini の [USB レシーバー接続](https://github.com/Misakago/dji-vibe-mic/issues/6)と [Bluetooth 直接接続](https://github.com/Misakago/dji-vibe-mic/issues/7)の検証にご協力ください。Windows でのレシーバー接続については、[HYAIPE](https://github.com/HYAIPE/dji-viber-mic/tree/4e1697301d8779942a7da21e3fe2fc1d74ae74ac) と [AugmentedCamel](https://github.com/AugmentedCamel/dji-vibe-mic/tree/4530602bc5ab2fd95d5ce81c6d7599c9c981176a/Windows) のオープンソースのフォークをご覧ください。[@2217173240](https://github.com/2217173240) さんをはじめ、皆さんと一緒に Windows 版を開発できればうれしいです。

レシーバー調査に感謝 [taka-stack](https://github.com/Misakago/dji-vibe-mic/pull/1) · [JosssphZhou](https://github.com/JosssphZhou/dji-vibe-mic/tree/19999a68efb7a3e627e7ffb2cd94dfa71f75ffc3) · [Mic Control](https://miccontrol.app/blog/dji-receivers-same-usb-id/)

<a id="install"></a>
## Homebrew でインストール

Apple シリコン搭載 Mac、macOS 26 以降、標準の場所にインストールした [Homebrew](https://brew.sh/) が必要です。

```sh
brew install --cask misakago/tap/dji-vibe-mic
```

Homebrew で Cask を信頼するか尋ねられたら、名前が `misakago/tap/dji-vibe-mic` であることを確認してください。

**新しい Mac では Apple の [Command Line Tools](https://developer.apple.com/documentation/xcode/installing-the-command-line-tools/) だけでビルドできます。** Xcode 本体は不要です。ツールがない場合は `xcode-select --install` を実行し、インストールが終わったら上のコマンドを実行してください。古い場合は「システム設定 → 一般 → ソフトウェアアップデート」で更新します。Swift 6.2 以降と macOS 26 以降の SDK が必要です。

[Tap](https://github.com/Misakago/homebrew-tap) がタグに対応するソースの SHA256 を検証し、一般ユーザー権限で次の 2 点をローカルビルドして署名します。

- `/Applications/dji-vibe-mic.app`
- `/Library/Audio/Plug-Ins/HAL/DictationInput.driver` — 「dji-vibe-mic」という専用の仮想マイクを追加します。

Homebrew で初めてインストールすると、自動で「デバイス」が開きます。次回からは Finder または Spotlight で起動できます。

オーディオプラグインの書き込み時に macOS が管理者の承認を求めます。アプリは Mac 上で署名され、**Apple の公証は受けていません**。Gatekeeper は有効のまま、Homebrew は通常のユーザーで実行してください。インストーラはオーディオサービスを再起動しません。「読み込み待ち」と表示されたら[修復手順](#repair)をご覧ください。

以前のローカル版から移行する場合も、音声入力を終えて同じコマンドを実行します。`~/Applications` 内の同名アプリも確認し、設定を引き継ぎます。手動で複製した場合は「アプリケーション」の 1 つだけを残してください。1.0.3 以降はログインキーチェーンに専用の署名用 ID を保存します。旧署名からの移行時には Bluetooth とアクセシビリティの許可を再度求められることがあります。以降の更新には同じ ID を使います。

<a id="setup"></a>
## 初期設定

「デバイス → 言語」で、日本語、簡体字中国語、繁体字中国語、英語、韓国語またはシステム設定を選べます。音声入力アプリで「dji-vibe-mic (Virtual)」を選んでください。ドライバ 2.1.2 では名前を変更し、UID は維持しています。旧名が残る場合は、都合のよいときに Mac を再起動し、アプリを開き直してください。

**キー送信に必要な設定**　「デバイス → アクセシビリティ → 設定を開く…」を選び、dji-vibe-mic をオンにします。一覧になければ「+」から「アプリケーション」内のアプリを追加します。許可の状態は自動で更新されます。試し押しと設定ガイドはキーを送りません。音声入力だけを使う場合は接続前に「ショートカット → 音声入力のみ」をオンにして、手順 2 と 3 を省略します。

**レシーバーを使う場合**　送信機と DJI レシーバーをペアリングし、**レシーバー**を USB ケーブルで Mac に接続します。「デバイス → 接続方法」で「レシーバー優先」を選ぶと、レシーバーが使えないときに Bluetooth に切り替わります。「レシーバーのみ」では切り替わりません。ボタン操作には入力監視、音声にはマイクの許可が必要です。レシーバーだけを使う場合、Bluetooth のペアリングと調整は不要です。 試験対応のレシーバーでは、接続のたびに「試し押し」で送信機の**実際のリンクボタン**を一度短く押すとショートカットが有効になります。モデルのクリックは練習専用です。

1. 「デバイス」に「待ち受けを開始」が表示されたらクリックします。レシーバーはケースに入れたまま、送信機を 1 台だけ取り出し、LED はオンにしておきます。ペアリングボタンを約 2 秒間押し、macOS の Bluetooth 設定で DJI Mic Mini に接続して、アプリの Bluetooth アクセスを許可します。
2. **Bluetooth でメニューを初めて使うときは調整が必要です。** アプリに戻ると「試し押し → 調整…」が自動で開きます。バックグラウンドではペアリングボタンを一度押して開きます。指示に従って 6 回選択します。毎回一度押して離し、目標の点灯時間の中ほどでもう一度押します。最後は一度だけ押し、バーが消えるのを待ちます。「この設定を使う」で保存するまで Bluetooth のショートカットは無効です。
3. 「試し押し」で実機の 3 つの操作を確認します。3D マイクでも練習できます。「音声入力」を選んだら、1 回押して音声入力の練習を終了し、送信や取り消しを試します。練習中はショートカットを送りません。最初の拍は 550 ms 後に始まり、拍の間で押すとキャンセルされます。バーはシステムの外観に合わせて切り替わります。「ショートカット」で拍の長さと色を変更できます。送信機と拍の長さの組み合わせごとに調整結果を Mac に保存します。レシーバーでは調整は不要です。
4. 「試し押し」を終了し、「デバイス」の「仮想マイク」に **dji-vibe-mic** と表示されることを確認して、入力欄にカーソルを置きます。見つからない場合は[修復手順](#repair)をご覧ください。

**サウンド出力の保護は初期設定でオンです。** DJI から短い通知音が鳴るだけでもボタン信号が途切れることがあります。接続時に macOS が出力を DJI に切り替えると、アプリは通常の出力とサウンドエフェクトの出力をそれぞれ元に戻そうとします。起動時にすでに DJI が選ばれていた場合やヘッドフォンが外れた場合は「デバイス → サウンド設定…」で出力先を選んでください。代わりにスピーカーを自動で選ぶことはありません。ほかの音声管理ツールを使う場合は「デバイス → 診断…」で「サウンド出力を保護」をオフにできます。

<details>
<summary>Bluetooth の調整画面（模擬ボタン入力）</summary>

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/ja/Calibration-dark.png"><img src="Docs/Screenshots/ja/Calibration.png" width="420" alt="Bluetooth の調整画面（模擬ボタン入力）"></picture>
</p>

</details>

<a id="codex"></a>
### Codex の設定

**音声とボタンの流れ。** Codex ではデスクトップアプリのグローバル音声入力を使います。ユーザーやエージェントが設定するのはマイクとショートカットです。API キー、拡張機能、`config.toml` の変更は不要です。

| 段階 | 仕組み | 確認すること |
| --- | --- | --- |
| 集音 | DJI Mic → dji-vibe-mic → 専用の仮想入力 | ChatGPT の音声設定だけで「dji-vibe-mic (Virtual)」を選び、macOS のデフォルト入力はそのままにします。 |
| 音声入力 | 音声入力を開始・終了するときに ⌃⌥D を 1 回送信します。 | 両方のアプリで同じショートカットを設定します。 |
| 編集 | デスクトップアプリがカーソル位置に文字を挿入します。取り消しは ⌘Z、送信は Return です。 | 先に Codex の入力欄を選びます。取り消す範囲や Return で送信するか改行するかはエディタによります。 |

**「デバイス → Codex を設定 ↗」** をクリックすると、[Codex を含む新しい ChatGPT デスクトップアプリ](https://help.openai.com/ja-jp/articles/20001276-moving-to-the-new-chatgpt-desktop-app)の設定トップ画面が開き、移動できる小さなガイドが表示されます。サイドバーで **「音声」** を選び、次の 2 項目を設定してください。「スクリーンショット」から中国語のショートカット設定画面をオフラインで確認できます。

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/ja/Guide-dark.png"><img src="Docs/Screenshots/ja/Guide.png" width="380" alt="仮想マイクとシングルタップのショートカットを示す設定ガイド"></picture>
</p>

1. **一般 → マイク** で **dji-vibe-mic (Virtual)** を選びます。ChatGPT の音声入力と音声チャットの両方に適用されます。macOS のデフォルト入力はそのままにします。
2. **音声入力 → すべてのアプリで音声入力** の下にある **ワンタップショートカット** を **⌃⌥D**（Control + Option + D）に設定します。1 回押すと開始し、もう 1 回押すと停止します。「ChatGPT での音声入力」と長押し用のショートカットはそのままで構いません。

dji-vibe-mic の「ショートカット → 音声入力」も同じキーにします。Esc でキーの登録をキャンセルできます。キーを変える場合は両方の設定をそろえ、同じキーを複数の音声入力アプリに登録しないでください。

**ユーザーとエージェント向けの切り分け。** まず「音声入力をテスト」を押し、必要に応じて下記のキーボードテストと比較します。バーが出なければキー設定と競合、無音ならマイクの選択、権限、仮想入力の状態を確認します。実機でだけ失敗する場合は、調整が完了し、試し押しを終了していて、アクセシビリティが許可されているか確認します。誤送信を防ぐため、空の書類で試してください。

「デバイス → 診断…」で接続先、調整、直近の確定操作、キー送信権限、ドライバ、レベル、エラー件数を確認できます。レベル表示は音声転送中のみ有効です。Bluetooth 直結時は「デバイス → Bluetooth」に macOS が報告した送信機の電池残量を表示します。画面を表示している間だけ約 1 分ごとに更新します。USB 接続時や残量・送信機を特定できない場合は表示しません。Codex の「起動中」はアプリが開いていることを示します。アプリ本体または内蔵ヘルパーの入力が確認できた場合だけ「仮想マイクを使用中」と表示します。

**デバイス → すべてのアプリで音声入力 → 音声入力をテスト** で実際のグローバル音声入力が始まります。設定を前面に保ち、マイクに軽く触れてください。Codex の音声入力バー、Core Audio による Codex の「dji-vibe-mic」使用状況、仮想入力への音声信号を順に確認します。音声は音声入力アプリが処理し、文字起こしの結果は検査しません。

録音中はキーを送りません。許可があれば ⌃⌥D など Control–Option と英字の組み合わせを自動送信します。それ以外は画面の案内に従ってください。設定画面を前面に保ちます。約 3 秒後、または「テストを終了」を押すと、同じ録音が続いていることを確認してからショートカットを一度だけ送り、バーが消えて Codex が入力を解放するまで待ちます。終了を確認できない場合は、音声入力が続いているときだけショートカットを押してください。

送信できないときは「デバイス → 診断…」で直前の結果を調べ、「システム設定 → プライバシーとセキュリティ → アクセシビリティ」を確認してください。確定まで入力欄からフォーカスを移さないでください。中止した操作は再送しません。

<details>
<summary>ショートカット設定を画像で確認する（中国語表示）</summary>

<img src="Docs/Screenshots/Codex/SingleTap.png" width="680" alt="「すべてのアプリで音声入力」のワンタップショートカットを ⌃⌥D に設定した画面">

</details>

### 音声入力を試す

テキストエディットで空の書類を開き、**⌃⌥D** を押して少し話し、もう一度 **⌃⌥D** を押します。文字が表示されたら、Codex の入力欄にカーソルを置いて、今度は送信機のペアリングボタンで試します。

「音声入力」を選んで開始します。話していない間も **1 回押すだけで終了** できます。Codex の音声入力を確認できない場合は通常どおりメニューが開きます。まだ入力中であれば「音声入力」を選んで終了してください。文字が表示されてから次の段落を追加します。必要なら取り消し、内容を確認してから送信を選びます。

メニューバーのアイコン右下のマイクは、DJI の音声入力が可能な状態を示します。音声入力を終えても表示は変わりません。一時停止中や音声入力が利用できないときは斜線が付きます。音声を処理するのは、アプリが仮想マイクを使用している間だけです。ペアリングボタンの接続状態はメニュー下部で確認できます。

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/ja/Menu-dark.png"><img src="Docs/Screenshots/ja/Menu.png" width="236" alt="メニューバーのショートカットと操作ボタン"></picture>
</p>

<table><tr>
<td width="33%" valign="top"><picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/ja/Device-dark.png"><img src="Docs/Screenshots/ja/Device.png" width="320" alt="デバイス、権限、仮想マイク、ソフトウェア更新"></picture></td>
<td width="33%" valign="top"><picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/ja/Shortcuts-dark.png"><img src="Docs/Screenshots/ja/Shortcuts.png" width="320" alt="ショートカット、ハイライトの色、1 拍の長さ"></picture></td>
<td width="33%" valign="top"><picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/ja/Practice-dark.png"><img src="Docs/Screenshots/ja/Practice.png" width="320" alt="3D 送信機で試し押し"></picture></td>
</tr></table>

スクリーンショットは GitHub の外観に合わせて切り替わります。デバイス画面の送信機とバッテリー残量は表示例です。メニューは一時停止中の状態、試し押しは画面上で操作した結果です。

## オーディオとプライバシー

- 接続中はペアリングボタンを監視し、仮想マイクを読み取るアプリがある間だけ音声をデコードまたは転送します。最後のアプリが入力を解放すると処理を止めます。一時停止中は無音です。
- 初期設定は「Bluetooth 優先」です。どちらの優先モードでも、優先する接続が使えない間はもう一方を試し、復帰時に戻ります。「Bluetooth のみ」と「レシーバーのみ」では切り替わりません。切り替え時は未確定の操作を取り消します。音源がなければ無音になります。機器のペアリングは変更しません。
- 直接接続には Bluetooth が必要です。試し押しと Codex の設定にはアクセシビリティは不要です。ガイドが ChatGPT の画面を読み取ったり操作したりすることはありません。キー送信にはアクセシビリティが必要です。音声入力のテキストは Codex が挿入します。送信と取り消しは、標準ではキーボードの Return と ⌘Z に相当します。前面のウインドウだけを確認し、入力欄は調べません。アプリによっては Return で改行したり、ボタンが押されたりします。このアプリが入力監視を使うのは レシーバーのボタン、マイク権限を使うのは レシーバー音声の転送時だけです。音声入力クライアントの権限は別です。
- 出力先の履歴はメモリ内だけに保持します。システムのデフォルト入力は変更せず、内蔵マイクにも切り替えません。仮想マイクは許可されたほかのアプリも利用できます。マイクの使用状況だけでは音声入力かどうかを判断できません。1 回の操作で終了する前に、ボタンを押した時と離した後の両方で、同じ Codex の音声入力バーが表示され、Codex が仮想マイクを使用していることを確認します。ウィンドウのタイトル、画面の内容、入力した文章は読み取りません。
- 音声の保存やアップロード、入力欄やクリップボードの読み取り、システム全体のキー入力の記録は行いません。文字起こしは選んだクライアントが担当します。通信は更新確認とインストール時に限ります。「ソフトウェアアップデート」を右クリックすると匿名の診断情報をコピーできます。自動送信はありません。

検出できたパケット欠落、ウインドウの切り替え、キーボードやマウスの操作、接続の切り替えがあると、判定中の操作を取り消します。USB HID では複数の送信機を区別できない場合があるため、レシーバー 1 台につき送信機 1 台を推奨します。[プロトコル](Docs/Protocol.md)と[インターフェイスの確認](Docs/Interface.md)も参照してください。

<a id="update"></a>
## 更新と削除

「デバイス → ソフトウェアアップデート」でバージョン番号をクリックするとリリースノートが開きます。正式版を 24 時間ごとに確認し、失敗時は間隔を延ばします。1.0.4 以降では、使用していないときに新しいバージョンごとに 1 回、変更点を表示します。「あとで」を選ぶと今のバージョンを使い続けられます。手動で確認すると、最新版の場合やオフラインでも結果が表示されます。「更新」をクリックすると、使用が終わるのを待って Homebrew 経由で更新し、設定を引き継いで再起動します。正常で同じバージョンのドライバは維持し、変更が必要な場合は事前にお知らせします。ローカル版は [Homebrew に移行](#install)できます。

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

| 「デバイス」の表示 | 対処 |
| --- | --- |
| dji-vibe-mic | 読み込み済みです。クライアントで「dji-vibe-mic」を選んだか確認します。 |
| 使用中 · 無音 | 一時停止、送信機の接続、レシーバーのアクセス許可を確認します。 |
| 読み込み待ち、再読み込み待ち | 再インストールは不要です。再生、通話、録音を終了して「オーディオを再起動…」を選びます。承認するとすべてのアプリの音声が一時的に途切れます。後で Mac を再起動することもできます。 |
| 未インストール、破損、バージョン不一致 | 音声入力を終了し、`brew reinstall --cask misakago/tap/dji-vibe-mic` を実行して「再確認」をクリックします。 |
| 利用不可 | 「再確認」で再確認します。解決しない場合は[確認手順](Docs/Hardware.md)を参照してください。 |

## ソースからビルド

リポジトリのルートで `./Scripts/build.sh` を実行します。ビルドだけではシステムにインストールされません。両方のコンポーネントをインストールするには次を実行します。

```sh
./build/Delivery.noindex/Deploy install /Applications "$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)"
```

ソース版は `./build/Delivery.noindex/Deploy remove-source /Applications` で削除します。Homebrew 版は Homebrew で管理してください。別途コーデックや Blender を用意する必要はありません。[テストと配布](Docs/Distribution.md)も参照してください。

Mac 上の Git 作業ツリーで `./Scripts/verify.sh --full` を実行すると、アプリ、ドライバ、インストーラをローカルで検証できます。

## ライセンスとクレジット

独自コードは [MIT](LICENSE) で公開しています。[Google liblc3](Vendor/liblc3/UPSTREAM.txt) と [Apache 2.0 ライセンス](Vendor/liblc3/LICENSE)を同梱しています。アイコンと 3D モデルの DJI 銘板は対応機器の識別用です。商標は各権利者に帰属し、本プロジェクトの MIT ライセンスの対象外です。

- プロトコルとレシーバーの参考資料は [MicFlow](https://github.com/Lucas-learner/MicFlow) · [dji-mic-mini](https://github.com/josh-vincent/dji-mic-mini) · [mickey](https://github.com/shaanguan/mickey) です。
