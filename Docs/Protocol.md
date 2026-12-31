# 两条硬件链路与独立音频输入

[一代硬件](HardwareEvidence.md) · [硬件约束表](MicMiniConstraints.json) · [全系列与官网冲突记录](HardwareFamily.md) · [协议样本](WireEvidence.md) · [Apple 接口](PlatformEvidence.md) · [验证与性能](Validation.md)

## 型号边界

Mini 2 的蓝牙名称单独解析，按键、解码和校准仍经过原有校验。参考 [John15263 的命名记录](https://github.com/John15263/dji-vibe-mic/commit/eefa84fb1ba849228d4b52cfe9f49ecfa65455fb) 和 [bruiselea 的实测](https://github.com/bruiselea/dji-vibe-mic-mini2/blob/a76c1f260e905130b96c496f134266059bac19c8/Docs/Mini2.ja.md)。蓝牙名称匹配不能授权采集 USB 音源。未引入伪装虚拟设备类型、指定应用发键或自动发送逻辑。

2.0 将原版 Mini 的处理路径开放给其余候选设备。[名称表](../Sources/RemoteCore/MicModel.swift)区分 Mini、Mini 2、Mini 2S、初代 Mic、Mic 2 和 Mic 3。设备名只决定是否尝试连接及默认预览。不能根据名字或预览得出协议兼容结论。手动浏览模型不会切换输入、修改配对或写入偏好。

- [Mic 2 手册](https://dl.djicdn.com/downloads/DJI_Mic_2/UM0131/DJI_Mic_2__User_Manual_V1.0_EN.pdf#page=22)给出了 `DJI-MIC2-XXXXXX` 的示例。[Mic 3](https://dl.djicdn.com/downloads/DJI%20Mic%203/20250828/UM/DJI_Mic_3_User_Manual_EN.pdf#page=20) 和 [Mini 2](https://dl.djicdn.com/downloads/MIC_MINI_2/20260428/micmini2_UM_de.pdf#page=16) 的示意图都使用 `DJI-MICX-XXXX`。遇到这种通用名时可以尝试同一串口，型号保持未知。
- [一份 Mic 3 真机反馈](https://github.com/Misakago/dji-vibe-mic/issues/5#issuecomment-8247925301)中，macOS 还会显示 `DJI Mic 3 TX-` 加六位字母或数字。这个格式只用于蓝牙候选，不能匹配 USB 接收器。该用户放行名称后，设备虽在 RFCOMM 通道 12 公布了串口服务，仍未收到有效按键报告，音频未测。请分别核对发现、按键与音频。
- 新型号首次连接若一直收不到有效报告，限制连续尝试次数。设备页区分找不到兼容通道和没有有效上报。重新连接设备或点「重试连接」可再试。曾收到有效报告的连接沿用原来的断线恢复策略。
- 可在[兼容性跟踪页](https://github.com/Misakago/dji-vibe-mic/issues/5)逐项反馈。文档或合成回放无法证明其他型号使用相同的固件协议。

## 参考与取舍

| 依据 | 设计取舍 |
| --- | --- |
| [MicFlow 实机记录](https://github.com/Lucas-learner/MicFlow/blob/75ca29a2a9c84d8db4403dfbefaeff70bc04291f/DEVELOPMENT.md) 与[状态样本](https://github.com/Lucas-learner/MicFlow/blob/75ca29a2a9c84d8db4403dfbefaeff70bc04291f/tests/DecoderTest.swift) | 两版一代固件有约 110 ms 配对键脉冲。启用原生蓝牙通话音频时，串口流可能停发。只开标准 SPP，同一条流分出音频和按键。 |
| [jtc268 在 Android 上的状态记录](https://github.com/jtc268/dji-mic-mini-action-button) | 交叉检查配对键偏移与样本。三组公开状态字节放在测试目录，不含原始人声。 |
| [MicTrigger 的接收器监控](https://github.com/josh-vincent/dji-mic-mini/blob/e00f7183c513b889d3da06692dec8696a505ed9c/Sources/MicTrigger/Services/DJIButtonMonitor.swift) | 确认接收器消费控制事件和独占打开方式。独占失败时显示占用，避免按键同时改变系统音量。 |
| [mickey 的原生 HID 处理](https://github.com/shaanguan/mickey/blob/469618382ce8a32ddda813d30fa0f04c9db26032/mickey.m) | 限定接收器与 HID 集合，按事件时间识别连击。只输出用户配置的快捷键，不读写剪贴板。 |
| [Apple 音频服务器插件](https://developer.apple.com/documentation/coreaudio/creating-an-audio-server-driver-plug-in)、[自定义属性](https://developer.apple.com/documentation/coreaudio/audioserverplugincustompropertyinfo)及[设备运行状态](https://developer.apple.com/documentation/coreaudio/audiohardwaredevice/isrunninginaprocess) | 使用输入专用 HAL 插件和 Core Audio 属性传送 PCM。运行状态由系统报告。 |
| [Google liblc3 v1.1.3](https://github.com/google/liblc3/tree/96a3af0beb5487aca3b98a4b992a539a1f6d80d1) | 直接从上游引入编解码库，应用静态链接。来源和许可见 [UPSTREAM.txt](../Vendor/liblc3/UPSTREAM.txt) 与 [LICENSE](../Vendor/liblc3/LICENSE)。 |

这些资料描述的是其他设备或系统接口。解析器、手势状态机、连接管理、插件和界面在此项目中独立实现。具体套装的兼容性以[真机验收](Hardware.md)为准。

## 蓝牙直连

1. [Bluetooth.swift](../Sources/MenuApp/Bluetooth.swift) 在蓝牙授权后查找已配对、已连接且名称符合规则的 DJI Mic，通过 IOBluetooth 打开标准 SPP（UUID 0x1101，RFCOMM 12）。缓存为空时异步查询 SDP 并按原退避时间重试。初次缓存有其他服务却没有串口时也允许刷新一次。只有唯一的 SPP 记录、端口读取成功且为 12 才允许打开。**不探测私有通道 10、11**，参考项目报告过固件卡死。
2. [Radio.swift](../Sources/RemoteCore/Radio.swift) 增量接收字节。外层以 `AA` 开始，跟着两字节大端长度，合法高 6 位为 0 到 8 个 125 字节帧，低 10 位为额外控制区长度，最后是 `A5`。只在完整包到齐后处理。尾部残片跨回调保留。
3. 每帧从 0 开始计数。偏移 12 为循环序号，13 到 123 为 111 字节 LC3plus。偏移 6 和 10 应为 `55`、`10`，取偏移 11 组装状态。22 字节状态以 `55` 起始，长度低 7 位为 22，偏移 7、8 为 `01 77`。偏移 9 存储对 10 到 21 字节计算的 CRC-8（初值 0x77，反射多项式 0x8C）。偏移 12 仅接受 0 或 1。跳号、校验错误、丢失帧头均可中断当前手势。
4. [StreamWorker.swift](../Sources/MenuApp/StreamWorker.swift) 始终处理已连接通道内的按键报告。待机时不创建解码器。客户端开始读取时，如果当前包已有一部分在缓冲区，只继续读取它的按键数据，下一整包才进入解码。一个 5 ms 的 LC3plus 帧解成 240 个浮点采样，一次跳号最多补入 4 个丢失帧。解码器自行处理损坏帧时还可能触发隐藏。满 16 帧立即提交，回调结束时一并提交剩余至少 4 帧的部分。
5. [Bluetooth.swift](../Sources/MenuApp/Bluetooth.swift) 在收到校验通过且足够新的状态后才将串口标记为可用。接收端只读取数据，不向发射器发送控制指令。当其他应用使用 DJI 原生通话输入时，停止蓝牙音频转接。仅播放声音不会单独禁用转接。若连续 850 ms 收不到按键状态，取消未完成操作并等待已有串口恢复。DJI 音频仍在运行时不强制重开已停报的串口，空闲后再给 5 秒恢复时间。真正收到断开通知时按退避策略重连。

## USB 接收器

[USB.swift](../Sources/MenuApp/USB.swift) 只枚举 DJI 的 USB 设备（`2CA3`）。`4011` 是原有接收器标识，`4015`、`4115` 也进入实验路径，其他产品须匹配明确的接收器名称。参考 [taka-stack 的实机工作](https://github.com/Misakago/dji-vibe-mic/pull/1)、[Mic Control 的共用 ID 记录](https://miccontrol.app/blog/dji-receivers-same-usb-id/)与 [DJI 的电脑接入说明](https://support.dji.com/help/content?customId=01700009945&lang=en&paperDocType=ARTICLE&re=US&spaceId=17)。同一 USB 产品可能允许不同的发射器。名称含机型时只按接收器预览，通用名或共享 ID 均不推断 TX。

一个接收器且端口可定位时，按厂商、实际产品号、USB 位置、传输类型、消费控制页 `0x0C` 与主用量 `0x01` 限定独占的 HID 集合。确认输入元素后才接纳按键。`0xE9` 与 `0xEA` 的并集表示同一按键，只有集合从空变为非空或反向变化时才产生边沿。非二值、缺失时间戳、设备替换或重复按压等异常将取消当前手势。不监听系统全局音量事件，不向接收器写入控制命令。若多个发射器配到同一接收器，HID 可能无法区分操作者，请只开一枚。

实验性接收器第一次使用时，必须在「试按」中完成一次短按和松开。只允许当前接收器的实体事件通过检查，模拟点击、长按、仅有音频都无效。验证只留在内存中。拔插后即使 USB 位置相同，新的系统设备实例也必须重新验证。此检查只能证明收到了符合条件的事件，无法证明哪个物理按键造成了该事件。

[ReceiverAudio.swift](../Sources/MenuApp/ReceiverAudio.swift) 只在以下条件同时满足时启动采集。

- 独立输入正在被读取，监听开启，当前路由允许 USB。
- 检测到唯一的 DJI 接收器候选，Core Audio 只列出一个符合名称和传输类型要求的输入，且用户明确允许了麦克风访问。若两个接口均给出具体型号，二者须一致。新增实验路径还要求音频端的厂商或型号 UID 能独立识别 DJI。
- [AVCaptureDevice](https://developer.apple.com/documentation/avfoundation/avcapturedevice/init%28uniqueid%3A%29) 可以用该 UID 解析到已连接的音频设备，设备仍匹配 USB 传输类型及接收器名称。

这条路径没有默认设备兜底。[会话输出](https://developer.apple.com/documentation/avfoundation/avcaptureaudiodataoutput/audiosettings)只在本地转换成 48 kHz、单声道、小端 Float32。校验每包一帧、格式、样本数与字节数，整块复制成功后才按最多 3840 个采样拆包。请求结束时撤销委托并停止会话。使用接收器原生输入的客户端可独立于这条转接路径工作。

## 独立听写输入

### 蓝牙输出保护

[IOBluetoothDevice](https://developer.apple.com/documentation/iobluetooth/iobluetoothdevice) 可以打开 RFCOMM 通道。没有找到公开且稳定的逐设备禁用 HFP 接口。Apple 将[默认输出候选资格](https://developer.apple.com/documentation/coreaudio/audiohardwaredevice/canbedefaultoutputdevice)作为只读属性公开，本机原生 DJI 端点也不允许写入。应用保留系统的设备列表和配对状态。

[AudioRoutes.swift](../Sources/MenuApp/AudioRoutes.swift) 使用 [Core Audio 通知](https://developer.apple.com/documentation/coreaudio/audioobjectaddpropertylistenerblock%28_%3A_%3A_%3A_%3A%29)观察设备清单、服务重启、[运行状态](https://developer.apple.com/documentation/coreaudio/audiohardwaredevice/isrunninginaprocess)、声音和提示音输出。事件合并后，在主线程读取最新状态。[OutputProtection.swift](../Sources/MenuApp/OutputProtection.swift) 只使用 [AudioHardwareSystem](https://developer.apple.com/documentation/coreaudio/audiohardwaresystem) 的两种播放输出设置接口。参考了 [bt-mic-guard](https://github.com/yuhr123/bt-mic-guard) 的事件驱动恢复、[SwitchAudioSource](https://github.com/deweller/switchaudio-osx) 的输出分类以及 [AudioPin](https://github.com/luorenyu/AudioPin) 的设备优先级设计。

- **目标。** 监听时分别学习两个有效输出。UID 与可用的输出数据源标识经临时随机密钥计算摘要，仅在内存中比较。耳机消失后系统临时选择的扬声器不作为恢复依据。无历史、目标不可用或身份不明时不猜测。暂停、仅接收器、关闭保护和退出会清除历史。
- **时机。** 每个新出现的 DJI 蓝牙输出有 6 秒识别窗口。唤醒或音频服务重启时重新识别端点。系统没有提供切换者的身份，窗口内手动选中 DJI 也可能触发一次恢复。窗口外保留选择。仅在写入前再次确认当前输出仍是同一 DJI、原目标可用且有资格时才操作。不会查询或设置默认输入。其他应用直接打开原生 DJI 通话输入仍可能占用链路。
- **限流。** 每个输出角色每个窗口最多尝试一次，写入间隔至少 3 秒。监听回读并在 380 毫秒后补一次核对，只有确认目标才计为恢复。未解决的冲突在设备页给出指引。诊断只包含各角色冲突与确认恢复次数及原因代码。连接和输出切换之间存在时间差，无法拦截已经开始的播放。
- **控制。** 默认开启。使用其他路由管理工具时，可在「设备 → 诊断…」关闭「保护声音输出」。

**为什么提示音也会导致停报？** 本机实测，在虚拟输入空闲时，仅向原生 DJI 输出送约 0.55 秒全零数据就会启动 SCO 通话链路，随后按键串口停报并重连。改用内置扬声器，在两组共 6 轮「读取虚拟输入 3 秒 → 释放 → 静音播放」中均收到非零输入且未出现串口重连。两组为本地 Core Audio 对照实验，未调用在线听写。与 [MicFlow 的实机记录](https://github.com/Lucas-learner/MicFlow/blob/main/DEVELOPMENT.md)一致，不代表所有固件和系统版本。

### 虚拟输入

- **按需传输。** 虚拟设备的 UID 为 `local.dji-vibe-mic.input.v2`。只有设备已加载、写入属性可用且客户端正在读取时，才打开解码或 USB 转接。试按和电平表都不能独立启动声音处理。最后一位读取者退出后，释放源、解码器和暂存 PCM。
- **连接优先级。** 「蓝牙优先」为默认值，保留原有偏好。蓝牙可用时释放接收器的 HID 接口。「接收器优先」保留对匹配接收器的监听，优先使用按键和音频都可用的接收器。接收器缺少权限、音频端点或按键通道时，已就绪的蓝牙继续工作。切换时取消待定动作，清空旧音频，保持虚拟输入 UID 不变。「仅蓝牙」和「仅接收器」不跨链路。没有可用音源时保持静音。
- **可观测范围。** Mac 只能确认接收器接口和权限，无法由此确认发射器已对频。应用不改变硬件配对或系统默认输入。无可用蓝牙且只有接收器音频获准时，虚拟输入仍可独立工作，接收器按键需要输入监控权限。
- **交接边界。** [AudioWriter.swift](../Sources/MenuApp/AudioWriter.swift) 为每次交接更换代次。旧回调即使晚到也不能向新会话写入。串行队列按旧写入、清空、新写入排序，最多接收 4 批待写数据，丢弃达到 120 ms 的积压。蓝牙音频以每帧首个压缩字节所在回调的入口为起点。[包尾迟到](WireEvidence.md#pcm-age)不会刷新旧音频的时间戳。丢弃暂存区已过期的前缀，保留仍新鲜的尾帧。遇到过期的压缩帧时清空暂存和解码状态，继续处理同次回调内的新帧。按键报告独立校验，按键处理不等待跨进程写入。
- **传输格式。** [MicAudio.c](../Sources/MicAudio/MicAudio.c) 唯一的属性写操作针对虚拟设备的自定义属性 `pcm2`。CFData 的前 8 字节是主机字节序的 `mach_absolute_time`，之后为浮点 PCM。只有时间戳表示清空。读取属性始终返回空数据。
- **写入隔离。** 驱动按 HAL 提供的进程 ID 限制并发写入。当前写入者有 500 毫秒的续期时间，期间拒绝其他进程写入或清空。更换写入者、租期届满或 PCM 入口时间相隔超过 260 ms 时，先清队列。语音包必须在 150 ms 内到达。当前写入者的空包清空指令保留会话、时间顺序与未来时间检查，允许排队超过 150 ms。该机制不鉴别首位写入者的签名，拥有本机 HAL 写入能力的其他进程仍可能先取得写入权。客户端读取虚拟输入的授权由系统管理。
- **只提供输入。** [DictationInput.c](../Driver/DictationInput.c) 仅有一条 48 kHz 单声道输入流，没有输出流。系统默认设备及系统提示音设备的[候选标记](https://developer.apple.com/documentation/coreaudio/kaudiodevicepropertydevicecanbedefaultdevice)均为 0。驱动只接受当前读取会话开始、最近一次清空之后且不在未来的时间戳。无读取者时写入会被忽略。
- **实时回调。** [有界缓冲区](../Driver/Buffer.h) 在生产端串行写入，实时读取端不加互斥锁、不分配内存。名义预缓冲 40 ms。按突发长度和本次读取量补足调度余量，用小幅采样速率补偿时钟漂移。提交前若检测到换源，则整块改为静音并保留新源数据。同一采样时刻的重复读取返回同一块数据。断流后填静音，清空后不再返回上一段音频。

## 重连和功耗

系统的[蓝牙连接通知](https://developer.apple.com/documentation/iobluetooth/iobluetoothdevice/register%28forconnectnotifications%3Aselector%3A%29)、串口关闭事件、HID 移除事件和 Core Audio 属性通知驱动大部分状态变化。连接恢复指的是 macOS 已重新连接到发射器，或接收器可用。程序不会强行抢回已经配给其他设备的发射器。

[WakePlan.swift](../Sources/MenuApp/WakePlan.swift) 只安排最近一次必要检查。通知正常、没有音频客户端时，每 30 秒复核一次设备状态。读取期间复核间隔缩短到 2 秒。通知注册失败时每秒补查。已连接的蓝牙按最后一份有效报告安排轻量心跳检查，不随每个音频帧重扫系统设备。串口失败按 0.6、1.2、2.5、5、10 秒退避。切换、暂停、睡眠及会话失活会清空在途按键和音频。暂停与睡眠不安排设备定时检查。

蓝牙发射器通过同一条串口持续传送压缩数据和按键报告。按需处理节省的是本机解码、写入和 USB 采集开销，不能保证发射器本身停止采音或无线传输。

## 按键时序

默认从菜单选择「听写」开始。正式操作中，蓝牙和 USB 共用[听写状态核对](../Sources/MenuApp/DictationCheck.swift)。按下时只有在虚拟输入已启用、Codex 正在读取该输入，并且只有一个匹配的 Codex 听写条时，才跳过菜单。松开并通过空闲保护后，再核对进程、虚拟设备和听写条的标识，仍然一致才发送一次用户配置的听写快捷键。原本用键盘启动的听写也可以结束。不按响度判定，不持续轮询，不依赖上一次发出的按键。

听写快捷键是切换操作。初次按下无法确认听写时，照常打开菜单。确认菜单和实际发键前都会复核，期间发现听写已经开始则取消本组按键。结束过程中输入停止、听写条更换或确认超时也取消，不改发其他动作。成功发出结束快捷键后，在 1.5 秒内忽略对同一尚未消失的会话的重复结束请求。虚拟输入停止时清除此保护。系统没有提供原子化的「只结束」操作，最后一次检查和客户端处理快捷键之间仍可能发生状态变化。

「试按」只模拟选择和结束，不检查真实听写，不发键。校准独立采样，不把校准时选中的听写当成真实操作。

「仅使用听写」固定触发听写快捷键，不读取 Codex 状态，不显示节拍菜单，不要求蓝牙节拍校准。此模式仍检查按下沿、松开、空闲、焦点、权限和设备状态。丢包、长按、额外按压或切换模式会取消待确认的操作。试按时只改变本地演示状态。

进入菜单路径时，[手势状态机](../Sources/RemoteCore/Gestures.swift)的第一次按下只唤醒选择条，完全松开后，在目标亮起时再短按一次。两个按下沿相隔至少 550 ms，按住达到 700 ms、提前按下、落在保护间隔内、收到额外按压、过期或失去焦点时取消。超时不会触发动作。550 ms 是软件试验值，不能阻止固件切换模式。

新安装默认按听写、发送、撤销排列。升级保留旧顺序。选定「快捷键 → 节拍顺序」后，显示、校准与判定共享同一份节拍表。改动时取消未完成的选择，不改变按键绑定或已保存的延迟。

| 档位 | 第一拍 | 第二拍 | 第三拍 |
| --- | --- | --- | --- |
| 快 | 550–950 ms | 1100–1500 ms | 1650–2050 ms |
| 标准 | 550–1050 ms | 1200–1700 ms | 1850–2350 ms |
| 慢 | 550–1200 ms | 1350–2000 ms | 2150–2800 ms |

上表适用于 USB。屏幕试按按照当前连接方式的显示时长运行，鼠标点击不减去蓝牙补偿。蓝牙实体键正式使用与试按共用下表时序。第二次按下的判定时间减去当前发射器与节奏的补偿量（默认 550 ms），最后一格后保留等长的收包时间，收尾动画不延长可选时段。首次唤醒、松开与防抖均使用原时间。详见[蓝牙校准](Calibration.md)。

| 蓝牙档位 | 第一拍 | 第二拍 | 第三拍 |
| --- | --- | --- | --- |
| 快 | 550–1300 ms | 1450–2200 ms | 2350–3100 ms |
| 标准 | 550–1400 ms | 1550–2400 ms | 2550–3400 ms |
| 慢 | 550–1550 ms | 1700–2700 ms | 2850–3850 ms |

各时段包含起点，不含终点。相邻时段之间有 150 ms 保护间隔。高亮框在此期间滑向下一格，不接受确认。第二次按下时锁定动作，松开后额外等待一个 110 ms 的空闲周期。USB 再留 18 ms 消化排队事件。蓝牙每 22 帧得到一次状态，只有来自设备的新鲜空闲报告能确认动作。连续两个按下状态有歧义，整组取消。按键完全漏报时，软件无法重建真实按压。

[Interaction.swift](../Sources/MenuApp/Interaction.swift) 隔离蓝牙、USB 和屏幕试按。蓝牙确认时，设备时钟、收包时间和主线程处理时间必须指向同一动作，按下确认键和最终提交时，选择条都必须仍在显示。切换链路后，先在设备与主机时钟上确认连续空闲。每 110 ms 匀速上报时，快、标准、慢档分别最早在第一个空闲报告后 880、990、1210 ms 接受唤醒。期间按下、丢帧、乱序或时间异常都要重新确认。

[Keyboard.swift](../Sources/MenuApp/Keyboard.swift) 在第一击与发送前核对前台进程、窗口和焦点对象。使用系统事件计数及距离上一次事件的时间，覆盖按键信号已经抵达、主线程还没开始处理的间隙。焦点查询或发送准备达到 100 ms 就放弃。不会查询输入内容、键码或鼠标坐标。只有完整构造出按键和逆序松开事件后才投递。

## 验证范围

- Swift 测试从三组真实状态字节合成外层包，覆盖任意拆包、粘包、序号回卷、重复帧、校验错误、节拍边界与中断。对唤醒至发送确认的 440 个位置分别移除 1 帧和 22 帧，检查不产生发送动作。
- 合成 1 kHz 信号经实际 LC3plus 编解码与按键流复用。在实际后台队列按 25 ms 一批送入，包含输出阻塞的独立用例。快捷键测试在内存里核对 Core Graphics 事件，不向其他应用发键。
- [路由测试](../Tests/MenuAppTests/RouteTests.swift)覆盖 256 种需求、权限、模式与可用性组合。[USB 格式测试](../Tests/MenuAppTests/ReceiverTests.swift)使用合成的 Core Media 样本，覆盖 8 种缓冲区长度与不兼容的格式。切换测试覆盖无读者时不创建解码器、旧回调失效，以及蓝牙不完整包的 633 个切分位置。
- [独立 C 测试](../Tests/HAL/Buffer.c)检查 224 组到包、读块、相位和漂移组合。测试和假设见[验证报告](Validation.md)。
- [HAL 宿主](../Tests/HAL/Host.c) 用 CFPlugIn 加载归档中的驱动，检查设备描述、输入方向、大小校验、清空及多客户端生命周期。对 128 至 4096 帧的六种缓冲区分别以 ±200 ppm 时钟偏差、约 ±4 ms 抖动模拟 120 秒，合计 24 分钟。
- 本地回归测试使用独立测试宿主和临时应用副本，不往系统音频目录写入。系统实际加载、跨进程写入与真实客户端占用见[本机验证](Verification.md)。硬件按键与听写仍需按[真机清单](Hardware.md)验收。
