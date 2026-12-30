# dji-vibe-mic

<img align="right" width="10%" src="Docs/Icon.png" alt="黑色发射器、银色 DJI 铭牌和蓝色指示灯">

[English](README.md) · **简体中文** · [繁體中文](README.zh-Hant.md) · [日本語](README.ja.md) · [한국어](README.ko.md)

**一个按钮。三个动作。任意软件。**

用 DJI Mic 的配对键，在任意输入框分段听写、发送、撤销。麦克风收音，听写客户端负责语音识别（ASR），当前应用负责编辑。既可以在 Codex 里用语音编程，也可以搭配其他支持全局听写快捷键的客户端写作。

**独立第三方开源项目**，与 DJI、OpenAI 或 Apple 无隶属、合作或背书关系。

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/Selector-dark.gif">
    <img src="Docs/Screenshots/Selector.gif" width="470" alt="按一下唤醒，在撤销高亮时再按一下确认。第二轮不再按，超时取消。">
  </picture>
</p>

[安装](#install) · [连接设备](#setup) · [配置 Codex](#codex) · [更新与卸载](#update)

**操作方式** · 按一下唤醒胶囊，等高亮完整框住目标图标，再按一下确认。不再按就取消。**Codex 正在用 dji-vibe-mic 听写时，短按一次直接结束**，不弹出胶囊。

| 默认节拍 | 快捷键 | 操作 |
| --- | --- | --- |
| 第一拍 | ⌃⌥D | 开始听写，听写中短按一次结束 |
| 第二拍 | Return ↩ | 当前应用决定是发送、换行还是确认 |
| 第三拍 | ⌘Z | 撤销编辑器的上一步操作 |

默认顺序为**听写 → 发送 → 撤销**。在「快捷键 → 节拍顺序」可选任意排列。升级时保留原顺序，调整顺序不会改变动作绑定的快捷键。

**快捷键 → 仅使用听写** 默认关闭。开启后，短按一次开始，再按一次结束。此模式隐藏胶囊、发送和撤销，无需节拍校准。两种模式下都请避免快速双击。

**为什么放弃快速连击？** 一代 DJI Mic Mini 的固件会把快速双击配对键识别为切换连接模式。[DJI 的说明](https://repair.dji.com/help/content?customId=01700007737&spaceId=17&re=CN&lang=zh-CN&documentType=&paperDocType=ARTICLE)描述了蓝灯闪烁时切回接收器模式的操作。我们在 Mac 蓝牙已连接、蓝灯常亮时也遇到过绿灯闪烁、连接断开的情况。Mac 无法拦截发射器上的这个动作，所以改用「按一下唤醒，等目标亮起再按一下」。若绿灯闪烁，请停止连击并[重新连接](#setup)。

**为什么要校准？** 你在「听写」亮起时按下，Mac 收到蓝牙信号时，可能已经到了下一拍。不同发射器的上报延迟和每个人的按键节奏都有差异。校准用你的实际选择估算时间偏差，让试按和正式操作按同一套时间判定。它只调整按键判定，无法改变固件行为。

[本机验证](Docs/Verification.md) · [真机验收](Docs/Hardware.md) · [硬件对照](Docs/HardwareFamily.md) · [回归与音频测试](Docs/Validation.md)

### 2.0 · 试试手中的 DJI Mic

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/en/Models-dark.png"><img src="Docs/Screenshots/en/Models.png" width="610" alt="DJI Mic Mini · Mini 2 · Mini 2S · Mic · Mic 2 · Mic 3"></picture>
</p>

「试按」会跟随可识别的设备。用左右箭头或机型菜单切换六款 3D 预览，不改变实际连接。共用接收器未必能识别发射器型号。点击机身下方的兼容状态，即可查看进展或反馈结果。

**DJI Mic Mini 一代**是实测基准。下方蓝牙配对步骤以一代为例，其他机型请按对应手册操作。

**DJI Mic Mini 2 · 蓝牙直连实验支持**　只连接一枚发射器，先在「试按」中校准，再用空白文稿测试。感谢 [John15263](https://github.com/John15263/dji-vibe-mic/commit/eefa84fb1ba849228d4b52cfe9f49ecfa65455fb) 提供型号识别思路，感谢 [bruiselea](https://github.com/bruiselea/dji-vibe-mic-mini2/blob/a76c1f260e905130b96c496f134266059bac19c8/Docs/Mini2.ja.md) 在一枚 Mini 2 真机上验证按键上报和音频解码。该型号的完整听写、发送、撤销及接收器链路仍待实机验证。

**DJI Mic Mini 2S、DJI Mic 2、DJI Mic 3 和初代 DJI Mic** 已开放实机试用。识别到兼容蓝牙串口或接收器按键接口后，会尝试一代 Mini 的协议。初代 Mic 请从接收器开始。这四款仍待真机验证，能收音不代表能控制按键。

感谢 [qzz0518](https://github.com/Misakago/dji-vibe-mic/pull/4) 定位使用完整版 Xcode 时的 Homebrew 编译问题。

### 社区共建计划 · WIP

- [更多 DJI 麦克风](https://github.com/Misakago/dji-vibe-mic/issues/5) · 请只连一枚发射器，在「试按」中测试。欢迎提 Issue 或 PR，注明型号、固件、连接方式，以及实体按键、收音、重连的结果。请勿附上录音或设备标识。
- **Windows 11** · 本项目目前仅发布 macOS 版。欢迎用一代 Mic Mini 测试 [USB 接收器](https://github.com/Misakago/dji-vibe-mic/issues/6)或[蓝牙直连](https://github.com/Misakago/dji-vibe-mic/issues/7)。接收器方案可参考 [HYAIPE](https://github.com/HYAIPE/dji-viber-mic/tree/4e1697301d8779942a7da21e3fe2fc1d74ae74ac) 和 [AugmentedCamel](https://github.com/AugmentedCamel/dji-vibe-mic/tree/4530602bc5ab2fd95d5ce81c6d7599c9c981176a/Windows) 的开源 fork。邀请 [@2217173240](https://github.com/2217173240) 和社区伙伴一起开发 Windows 版。

接收器研究致谢 [taka-stack](https://github.com/Misakago/dji-vibe-mic/pull/1) · [JosssphZhou](https://github.com/JosssphZhou/dji-vibe-mic/tree/19999a68efb7a3e627e7ffb2cd94dfa71f75ffc3) · [Mic Control](https://miccontrol.app/blog/dji-receivers-same-usb-id/)

<a id="install"></a>
## 用 Homebrew 安装

需要搭载 Apple 芯片的 Mac、macOS 26 或更高版本，以及安装在标准路径的 [Homebrew](https://brew.sh/)。

```sh
brew install --cask misakago/tap/dji-vibe-mic
```

如果 Homebrew 询问是否信任此 Cask，请先核对名称为 `misakago/tap/dji-vibe-mic` 再确认。

**新 Mac 只需安装 Apple [命令行工具](https://developer.apple.com/documentation/xcode/installing-the-command-line-tools/)，无需完整 Xcode。** 如果缺少工具，运行 `xcode-select --install`，按系统提示安装完成后再执行上面的命令。若工具过旧，可在「系统设置 → 通用 → 软件更新」中更新。构建需要 Swift 6.2 或更高版本和 macOS 26 或更新的 SDK。

[Homebrew Tap](https://github.com/Misakago/homebrew-tap) 校验对应 Git 标签的源码 SHA256，以普通用户身份在本机编译和签名，安装以下两项。

- `/Applications/dji-vibe-mic.app`
- `/Library/Audio/Plug-Ins/HAL/DictationInput.driver`，提供独立的「dji-vibe-mic」。

首次通过 Homebrew 安装完成后，应用会自动打开「设备」页。以后可从 Finder 或 Spotlight 再次打开。

系统会为写入音频组件请求管理员授权。应用在本机签名，**尚未进行 Apple 公证**。不需要关闭 Gatekeeper、改变系统安全设置或用 sudo 运行 Homebrew。安装器不会重启音频服务。若显示「待加载」，请参阅[加载虚拟麦克风](#repair)。

从旧的本机版本迁移时，先结束听写，再执行同一条安装命令。安装程序会核对原有应用并迁移 `~/Applications` 下的同名副本。旧配置保持不变。若自行复制过应用，请只保留「应用程序」中的一份。从 1.0.3 起，安装器在登录钥匙串中保留专用签名身份。首次从旧签名迁移时，macOS 可能要求重新允许蓝牙和辅助功能。后续更新复用同一身份。

<a id="setup"></a>
## 第一次使用

在「设备 → 界面语言」可选择简体中文、繁体中文、英语、日语、韩语或跟随系统。在听写客户端选择「dji-vibe-mic (Virtual)」。驱动 2.1.2 更改了设备名称，UID 保持不变。若仍显示旧名称，请在方便时重启 Mac 并重新打开客户端。

**正式发键必需**　点「设备 → 辅助功能 → 打开设置…」，在系统设置里开启 dji-vibe-mic。列表中没有时，点「+」从「应用程序」添加。授权后状态会自动更新。试按和配置指引不会发送快捷键。如果只需听写，连接前打开「快捷键 → 仅使用听写」，跳过第 2、3 步。

**使用接收器？** 先让发射器与 DJI 接收器对频，再用 USB 数据线将**接收器**接入 Mac。打开「设备 → 连接方式」，选「接收器优先」可在接收器不可用时回退到蓝牙，选「仅接收器」则固定使用接收器。按键需要输入监控权限，接收器音频需要麦克风权限。仅用接收器可跳过蓝牙配对和校准。 实验性接收器每次重新接入后，请先在「试按」里短按一次**实体配对键**以启用快捷键。点击模型只能模拟按键。

1. 如果「设备」页显示「启动监听」，点一下即可。只取出一枚发射器，保持指示灯开启，接收器留在盒内。长按配对键约 2 秒，在 macOS 蓝牙设置里连接 DJI Mic Mini，再允许本应用访问蓝牙。
2. **首次使用蓝牙胶囊菜单必须校准。** 回到应用会自动进入「试按 → 校准…」。若应用在后台，短按一次配对键打开引导。按提示选六次，每次先短按并完全松开，等目标高亮到中段再按一下。最后一轮只唤醒，等选择条自行消失。点「使用此节奏」保存。中途退出不会启用蓝牙快捷键。
3. 在「试按」里用实体键核对三个动作，也可点三维麦克风练习。选「听写」后，短按一次结束模拟听写，再练习发送和撤销。试按不会发出快捷键。第一拍从 550 ms 开始，在两拍之间按下会取消。胶囊跟随系统深浅外观。「快捷键」可调每拍时长和高亮色。校准结果按发射器和节奏档位保存在本机，新组合需单独校准。接收器无需蓝牙校准。
4. 结束「试按」，在「设备」页确认「虚拟麦克风」右侧显示 **dji-vibe-mic**，再把光标放进输入框。找不到设备时参见[修复虚拟麦克风](#repair)。

**默认开启声音输出保护。** 即使只有一声提示音通过 DJI 播放，也可能中断按键上报。连接时若 macOS 把输出切到 DJI，应用会尝试分别恢复之前的声音和提示音输出。若启动时已经选中了 DJI，或原来的耳机已断开，可在「设备 → 声音设置…」选择合适的设备。应用不会自行改用扬声器兜底。使用其他音频管理工具时，可在「设备 → 诊断…」关闭「保护声音输出」。

<details>
<summary>查看蓝牙校准界面（使用模拟按键报告）</summary>

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/Calibration-dark.png"><img src="Docs/Screenshots/Calibration.png" width="420" alt="查看蓝牙校准界面（使用模拟按键报告）"></picture>
</p>

</details>

<a id="codex"></a>
### 配置 Codex

**先弄清声音和按键各走哪条路。** Codex 使用桌面端的全局听写。用户或 Agent 配置时，只需对齐麦克风与快捷键，无需 API 密钥、插件或修改 `config.toml`。

| 环节 | 工作原理 | 要确认的设置 |
| --- | --- | --- |
| 收音 | DJI Mic → dji-vibe-mic → 独立虚拟输入 | 只在 ChatGPT 的「语音」里选择「dji-vibe-mic (Virtual)」，无需更改 macOS 默认输入。 |
| 听写 | 开始或结束听写时，应用发送一次 ⌃⌥D。 | 两边的单击快捷键必须一致。 |
| 编辑 | 桌面端将转写结果写入当前输入框。撤销和发送分别触发 ⌘Z 和 Return | 先把光标放进 Codex。当前编辑器决定撤销范围，以及 Return 是发送还是换行。 |

点击 **设备 → 配置 Codex ↗**，[新版 ChatGPT 桌面端](https://help.openai.com/zh-hans-cn/articles/20001276-moving-to-the-new-chatgpt-desktop-app)会打开设置首页，旁边会弹出可拖动的图文指引。请在侧栏手动选择 **语音**，再按下方两步设置。点击「查看截图」可离线对照单击快捷键原图。

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/Guide-dark.png"><img src="Docs/Screenshots/Guide.png" width="380" alt="配置指引中的虚拟麦克风与单击快捷键"></picture>
</p>

1. 在 **常规 → 麦克风** 中选择 **dji-vibe-mic (Virtual)**。这项设置同时用于 ChatGPT 听写和语音聊天。无需更改 macOS 默认输入。
2. 找到 **听写 → 全局听写 → 单击快捷键**，点击这一行右侧的按钮，录入 **⌃⌥D**（Control + Option + D）。轻按一次开始，再按一次停止。上方的「ChatGPT 语音输入」和按住说话的快捷键都可以保持原样。

回到 dji-vibe-mic，确认「快捷键 → 听写」也是 **⌃⌥D**。更换快捷键时，两处要同步修改。录入时按 Esc 可取消。只在一个听写客户端注册这组按键。

**排查顺序**　先点「测试听写」，必要时再用下方的键盘测试对照。听写条没出现，先核对全局单击快捷键和冲突。听写条出现但没声音，检查客户端的麦克风选择、权限及虚拟输入状态。键盘听写正常而实体键无效，再检查校准、是否已结束试按和辅助功能授权。Agent 验证时请用空白文稿，避免在真实对话中触发发送。

打开「设备 → 诊断…」，可查看按键来源、校准、最近一次确认结果、系统发键权限、已加载驱动、电平和错误计数。电平只在音频实际传输时显示。蓝牙直连时，「设备 → 蓝牙」显示 macOS 上报的发射器电量。仅在设备页可见时约每分钟刷新一次。USB 连接、无读数或无法唯一匹配发射器时隐藏百分比。Codex「运行中」只表示桌面端已打开，只有确认桌面端或其内置辅助进程正在读取此输入时，才显示「正在使用虚拟麦克风」。

**设备 → 全局听写 → 测试听写** 会启动真实的全局听写。保持设置窗口在前，轻触麦克风即可。依次检查 Codex 听写条是否出现、Core Audio 能否确认 Codex 在读取「dji-vibe-mic」、写入该设备的音频是否有电平。声音由听写客户端处理，测试不检查转写文字。

已有听写或录音时不会发键。授权后可自动测试 ⌃⌥D 等 Control–Option–字母组合，其他情况按提示用键盘测试。请保持设置窗口在前。约 3 秒后或点「结束测试」时，应用会确认仍是本次录音，再发一次快捷键，并等待听写条消失、Codex 释放输入。若未确认结束，请先看听写条，仅在仍在听写时按一次快捷键。

快捷键被拦截时，先看「设备 → 诊断… → 最近一次确认」，再检查「系统设置 → 隐私与安全性 → 辅助功能」。从按下到确认，请保持目标输入框在前台。被拦截的动作不会补发。

<details>
<summary>查看单击快捷键截图（红框标注）</summary>

<img src="Docs/Screenshots/Codex/SingleTap.png" width="680" alt="全局听写下方的「单击快捷键」已设为 ⌃⌥D">

</details>

### 验证听写

先在「文本编辑」新建空白文稿，按一次 **⌃⌥D**，说几个字，再按一次 **⌃⌥D**。看到文字后，把光标放进 Codex 输入框，换用发射器配对键试一次。

选择「听写」开始口述。**短按一次即可结束**，停顿时也一样。如果应用无法确认 Codex 正在听写，胶囊会照常出现。此时若仍需结束，选择「听写」即可。等文字出现后再追加下一段。选撤销可撤回上一步，检查内容后再选发送。撤销粒度由编辑器决定，应用无法判断文字是否已插入。

菜单栏图标右下角的麦克风表示 DJI 音频已就绪，听写结束后仍会显示。带斜线表示已暂停或音频暂不可用。只有应用读取虚拟麦克风时才会处理音频。配对键连接状态见菜单底部。

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/Menu-dark.png"><img src="Docs/Screenshots/Menu.png" width="236" alt="菜单栏的快捷键与底栏控制"></picture>
</p>

<table><tr>
<td width="33%" valign="top"><picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/Device-dark.png"><img src="Docs/Screenshots/Device.png" width="320" alt="设备、权限、虚拟麦克风和软件更新"></picture></td>
<td width="33%" valign="top"><picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/Shortcuts-dark.png"><img src="Docs/Screenshots/Shortcuts.png" width="320" alt="三组快捷键、高亮颜色与每拍时长"></picture></td>
<td width="33%" valign="top"><picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/Practice-dark.png"><img src="Docs/Screenshots/Practice.png" width="320" alt="用三维发射器试按"></picture></td>
</tr></table>

截图来自原生应用，随 GitHub 外观切换。设备页的发射器和电量为示例数据。菜单展示暂停状态，试按页展示屏幕点按的结果。

## 音频和隐私

- 只要监听开启，连接后就解析配对键状态。只有客户端实际读取虚拟麦克风时才解码或转接音频。最后一位客户端释放后停止声音处理。暂停期间保持静音。
- 默认「蓝牙优先」。两种优先模式都会在首选连接不可用时尝试另一条连接，恢复后自动切回。「仅蓝牙」和「仅接收器」不会切换。切换时取消未完成的按键操作。两者都不可用时保持静音。应用无法替硬件切换配对。
- 蓝牙直连需要蓝牙权限。试按和配置 Codex 都不需要辅助功能权限，图文指引不会读取或点击 ChatGPT 控件。使用实体键发送快捷键需要辅助功能权限。听写文字由 Codex 插入。发送和撤销默认等同于按键盘上的 Return 和 ⌘Z。应用核对前台窗口，不检查输入框。Return 的效果由当前应用决定，也可能是换行或确认按钮。只有接收器按键需要输入监控，只有接收器音频转接需要本应用的麦克风权限。听写客户端的麦克风权限由 macOS 管理。
- 输出选择只在内存中保留。应用不更改系统默认输入，不启用内置麦克风兜底。虚拟输入可被任何获得权限的音频客户端读取。仅凭麦克风被占用无法判断是否在听写。单击结束前，应用在按下时和松开后核对同一个 Codex 听写条和虚拟输入的读取方，不读取窗口标题、屏幕内容或听写文本。
- 本应用不保存或上传音频，不读输入框、剪贴板内容或系统键盘输入。听写客户端自行处理音频，识别结果由它写入当前应用。除检查和安装更新外，本应用不主动联网。右键「软件更新」可将匿名诊断摘要复制到本机剪贴板，不会自动发送。

检测到丢包、窗口切换、其他键鼠操作或设备切换时会取消未完成的动作。一个接收器下的多枚发射器可能无法通过 HID 区分，建议只配一枚。更多信息见[协议与实现](Docs/Protocol.md)和[界面检查](Docs/Interface.md)。

<a id="update"></a>
## 更新与卸载

打开「设备 → 软件更新」。应用每 24 小时自动检查一次正式版，网络失败会延长间隔。从 1.0.4 起，每个新版本会在空闲时自动弹窗一次，列出更新内容。点「稍后」可继续使用当前版本。手动检查随时可用，即使已是最新版或网络不可用，也会弹窗显示结果。点击版本号查看完整发行说明。发现新版本后点「更新」，等待空闲，应用会通过 Homebrew 更新自身并重新打开。版本不变的健康驱动会保留。驱动需要升级时会事先提示。非 Homebrew 安装可按[上面的步骤迁移](#install)。

也可以只在终端里更新。

```sh
brew upgrade --cask dji-vibe-mic
```

卸载前先结束听写，在听写客户端中选择其他输入。以下命令移除应用、登录项和虚拟麦克风，并保留个人偏好以便重装。

```sh
brew uninstall --cask dji-vibe-mic
```

若同时要清除偏好，改用 `brew uninstall --cask --zap dji-vibe-mic`。系统可能在下次启动后才移除音频设备列表中的旧条目。

<a id="repair"></a>
## 修复虚拟麦克风

| 设备页状态 | 建议 |
| --- | --- |
| dji-vibe-mic | 已加载。确认在听写客户端中选择了「dji-vibe-mic」。 |
| 读取中 · 静音 | 检查监听是否暂停、发射器连接或 接收器权限。 |
| 待加载、待重新加载 | 无需重装。先停止播放、通话和录音，再点「重启音频…」。确认并授权后，所有应用的声音会短暂中断。也可以稍后重启 Mac。 |
| 组件缺失、损坏、版本不匹配 | 结束听写，执行 `brew reinstall --cask misakago/tap/dji-vibe-mic`，再点「重新检查」。 |
| 不可用 | 先点「重新检查」。若仍未恢复，查看[排查步骤](Docs/Hardware.md)。 |

## 从源码构建

在仓库根目录运行 `./Scripts/build.sh`。仅构建不会安装系统组件。要安装编译好的应用和驱动，请执行下面的命令。

```sh
./build/Delivery.noindex/Deploy install /Applications "$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)"
```

本地源码安装可用 `./build/Delivery.noindex/Deploy remove-source /Applications` 卸载。Homebrew 安装请始终用 Homebrew 管理。构建无需下载额外的编解码库，也不要求安装 Blender。参见[测试与发布](Docs/Distribution.md)。

在本机的 Git 工作副本中运行 `./Scripts/verify.sh --full`，可完整测试应用、驱动和安装流程。

## 许可与参考

原创代码按 [MIT](LICENSE) 发布。编解码使用 [Google liblc3](Vendor/liblc3/UPSTREAM.txt)，随应用附带 [Apache 2.0 许可](Vendor/liblc3/LICENSE)。图标和三维模型上的 DJI 铭牌用于辨认所支持的硬件。商标归各自权利人所有，不在本项目 MIT 许可范围内。

- 协议与接收器参考 [MicFlow](https://github.com/Lucas-learner/MicFlow) · [dji-mic-mini](https://github.com/josh-vincent/dji-mic-mini) · [mickey](https://github.com/shaanguan/mickey)。
