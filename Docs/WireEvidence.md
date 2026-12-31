# 一代 Mic Mini 的链路证据

适用范围与固件见[硬件依据](HardwareEvidence.md)。以下协议分析基于公开样本、接口文档和本仓库代码。蓝牙实机观察见[硬件验收](Hardware.md)。USB 实测仅覆盖下述电源键场景。

## 电源键是否能独立监听

一代 TX 蓝牙直连 Mac，DJI Mimo 中关闭电源键切换降噪。在用户持续短按电源键期间选取连续 32 秒，标准 SPP 通道收到 1,280 个包、290 份校验通过的状态报告。报告中未发现按键变化，包尾附加控制区长度始终为零。临时诊断版已禁用快捷键输出，仅统计状态字段变化和包长度，没有保存原始包或音频。蓝牙测试当时未核实固件版本。

USB 接收器模式下，接收器和唯一在线的 TX 均报告固件 `02.03.17.00`。关闭电源键切换降噪，用户在 TX 上单击三次、双击两组，指示灯未变色。退出常驻应用释放独占接口后，仅监听该接收器 HID 和接口 6 的 Bulk IN `0x86`。正式测试窗口约 36 秒，HID 报告和输入值事件均为 0，无回调错误。428 次 USB 读取解析出 458 个校验通过的 DUML 帧，35 份 73 字节状态载荷一致，未见降噪切换。窗口开始前的连接初始化不计入按键样本。

本次未按配对键做 USB 阳性对照，约每秒一份状态也不能排除两次报告之间的瞬态。此结果只说明该配置下没有捕获到可用的电源键事件，不能据此判断其他固件或开启降噪切换时的行为。

[MicFlow 的两版固件记录](https://github.com/Lucas-learner/MicFlow/blob/75ca29a2a9c84d8db4403dfbefaeff70bc04291f/DEVELOPMENT.md#L14-L16)同样未观察到独立蓝牙电源键事件。其 USB 测试使用 Mini 2 接收器，不能替代对一代套装的验证。降噪开关配置、降噪状态和实际按压是不同的信号，不能据前两项触发发送。

## 最容易漏掉的第一击

[DJI 中文手册 v1.0](https://dl.djicdn.com/downloads/DJI_Mic_Mini/20251230/DJI_Mic_Mini_User_Manual_CHS.pdf#page=15)第 15 页说明，关闭发射器指示灯后，短按任意键可点亮。[jtc268 的一代 Android 测试](https://github.com/jtc268/dji-mic-mini-action-button/blob/bb53a4f977e8e55b5d3525016059f448be3b021c/README.md#L73)中，首击曾只唤醒灯。若首击完全没有上报，余下两击和真正的双击可能给出完全相同的字节流。延长双击等待也无法区分。

**建议保持 TX 指示灯开启。** 若已关闭，在「试按」中单独唤醒，等选择条消失，再短按唤醒并按高亮确认。分别记录灯开、灯关、长时间空闲后的首组结果，先在 Mac 验证识别稳定，再启用实际发送。

## 蓝牙直连

- **身份。** 手册第 13 页给出的手机配对示例是 `DJI Mic Mini-XXXXXX`。macOS 的[设备名称](https://developer.apple.com/documentation/iobluetooth/iobluetoothdevice/name)可能缺失。名称仅作筛选，连接还应核对配对状态、选定地址和服务。不能把 `DJI Mic Mini 2`、`2S` 或任意含 Mini 的名称判为一代。
- **通道。** [Bluetooth SIG §3.3](https://www.bluetooth.com/wp-content/uploads/Files/Specification/Assigned_Numbers.pdf)定义串口服务 `0x1101`。[MicFlow 的实机记录](https://github.com/Lucas-learner/MicFlow/blob/75ca29a2a9c84d8db4403dfbefaeff70bc04291f/DEVELOPMENT.md#L7-L23)给出 RFCOMM 12，报告了 HFP 占用时停流，以及同时打开私有通道 10、11 后卡死。按 Apple 文档，尚未查询 SDP 时 [services](https://developer.apple.com/documentation/iobluetooth/iobluetoothdevice/services) 可为空，只有 [getRFCOMMChannelID](https://developer.apple.com/documentation/iobluetooth/iobluetoothsdpservicerecord/getrfcommchannelid(_:)) 成功才能确认端口。验收应区分缓存缺失和明确不匹配，禁止扫描备用端口。
- **帧。** [Android 布局](https://github.com/jtc268/dji-mic-mini-action-button/blob/bb53a4f977e8e55b5d3525016059f448be3b021c/README.md#L20-L47)与 [MicFlow 解析器](https://github.com/Lucas-learner/MicFlow/blob/75ca29a2a9c84d8db4403dfbefaeff70bc04291f/PacketDecoder.swift#L20-L64)均按版本 0、0–8 个 125 字节帧、10 位尾部长度解析。8 是公开实现的上限。每帧偏移 11 提供一个状态字节，偏移 12 是音频序号。**组装后的 22 字节状态**中的偏移 12 才是按键。

逐字节核对[本仓库样本](../Tests/RadioFixtures/RadioFixtures.swift)与 [MicFlow 样本及出处](https://github.com/Lucas-learner/MicFlow/blob/75ca29a2a9c84d8db4403dfbefaeff70bc04291f/tests/DecoderTest.swift#L6-L16)，三对均一致。首对与上述 Android 记录相同，只计一次。以下偏移从 0 起算，字节用十六进制。

| 来源 | 偏移 3 | 偏移 9 复算 CRC | 偏移 12 |
| --- | --- | --- | --- |
| Android，固件未标明 | 2D → 2C | 59 → 97 | 00 → 01 |
| macOS，01.01.00.56 | 04 → 07 | E6 → 28 | 00 → 01 |
| macOS，02.03.17.00 | 01 → 08 | 94 → 5A | 00 → 01 |

每对仅这三处不同。按初值 `77`、反射多项式 `8C` 重算偏移 10–21 的 CRC，分别翻转其中一位并保留原校验字节，6 × 12 × 8 = 576 次全部检出。CRC 未覆盖偏移 3、音频序号或音频净荷。六条状态不能证明所有固件的时间间隔、按下持续时间或真实音频格式。

### 分包时的按键时间

三组样本的按键状态都在从零计数的偏移 12。按每帧提供一个状态字节计算，后面尚有 `22 − 1 − 12 = 9` 帧，名义时长为 `9 × 5 ms = 45 ms`。外层包和 RFCOMM 回调可以拆分或合并这些帧。该数值不能用来反推物理按下时间，也不能从回调时间固定减去 45 ms。

[解析器](../Sources/RemoteCore/Radio.swift)保留承载按键字节的回调时间，等完整外层包和状态校验通过后才发布。按下时，用该字节的到达时间检查试按入口、模式切换、事件新鲜度和期间的用户输入。空闲报告的新鲜度、节拍与校准仍按完整报告到达时间计算。[分包回放](../Tests/MenuAppTests/ReconnectTests.swift)中，按键字节在 5150 ms 到达，报告在 5200 ms 收齐。5175 ms 切入试按时，随后松开不应点亮，下一次有效短按仍应点亮一次。

**中断后的首按。** 以标准节奏为例，保护期为 880 + 110 = 990 ms。若中断和首份有效空闲报告在 6540 ms 到达，6560 ms 才处理，中断保护截止于 7550 ms。按键字节在 7549 ms 到达、7560 ms 才校验通过，仍须丢弃。恰在 7550 ms 到达的按下，在其余条件满足时可用。除原有的设备时钟与整份报告时间，还要从首份空闲报告的按键字节起检查间隔。两次都延后 45 ms 校验时，这段延迟自然抵消。只在恢复阶段做这项检查，选择窗口保持原样。见[分包与恢复回放](../Tests/MenuAppTests/ReconnectTests.swift)。

**确认不能早于高亮。** 标准节奏、默认顺序下，若唤醒报告在 5000 ms 收齐，发送格在 6550 ms 才亮。按键字节在 6549 ms 到达、整份报告在 6600 ms 才收到，校准值为 5 ms 时，设备、收齐和处理时钟都可能落在发送格。字节已在亮起前出现，这一击必须取消。恰在 6550 ms 到达则仍可通过其他检查。字节时间只用于排除不可能的选择，不能对它再减一次按整份报告校准的延迟。校准采样、复核、试按和正式选择共用这条下界。见[分包回放](../Tests/MenuAppTests/ReconnectTests.swift)和[校准回放](../Tests/MenuAppTests/CalibrationTests.swift)。

## 语音与时延

[ETSI TS 103 634 V1.4.1 表 5.1、5.2、5.4](https://www.etsi.org/deliver/etsi_ts/103600_103699/103634/01.04.01_60/ts_103634v010401p.pdf#page=20)列出 LC3plus 在 48 kHz、5 ms 时普通模式每声道 20–200 字节，HR 模式推荐 93–375 字节。111 字节落在两区间内，单凭长度不能判断模式。下表使用项目自带的 [liblc3 v1.1.3](https://github.com/google/liblc3/blob/96a3af0beb5487aca3b98a4b992a539a1f6d80d1/include/lc3.h#L259-L324) 编译并调用普通模式接口获得。

| 调用 | 返回值 |
| --- | --- |
| `lc3_frame_samples(5000, 48000)` | 240 个采样 |
| `lc3_resolve_bitrate(5000, 111)` | 177,600 bit/s |
| `lc3_delay_samples(5000, 48000)` | 120 个采样，即 2.5 ms |

按标准计入一帧采集时间，编解码算法延迟为 5 + 2.5 = 7.5 ms。端到端还受无线传输、批量回调、缓冲与客户端影响。真机应对照已知测试音，检查音调、失真和解码器丢包隐藏次数。合成信号通过同一库回环，只能验证软件内部一致性。

<a id="pcm-age"></a>
### 分包时的音频时间

每个 125 字节帧中，压缩音频占从零计数的偏移 13–123。以包含 5 帧、3 字节附加区的合成包为例，整包为 `3 + 5 × 125 + 3 + 1 = 632` 字节。若前 631 字节已到，延迟 150 ms 才收到结束字节，按包尾重新计时会将 5 × 240 个旧采样当成新输入。首个压缩字节到达主机的时间只反映已知的最短等待时间，不能推算发射器的采集时刻。

[收包](../Sources/MenuApp/Bluetooth.swift)时记录主机时钟，[解析器](../Sources/RemoteCore/Radio.swift)等外层包校验通过后才交付相应时间。[工作队列](../Sources/MenuApp/StreamWorker.swift)在每次读取时检查暂存帧和待解码帧，[写入队列](../Sources/MenuApp/AudioWriter.swift)在提交前按每批首帧复查。两处均用 [Core Audio](https://developer.apple.com/documentation/coreaudio/audioconverthosttimetonanos(_:)) 将主机时间差转换为纳秒，达到 120 ms 即丢弃。此限值是应用策略，与固件时序、按键校验和 260 ms 的流中断检查相互独立。

## USB 接收器

- [MicTrigger 设备记录](https://github.com/josh-vincent/dji-mic-mini/blob/e00f7183c513b889d3da06692dec8696a505ed9c/README.md#L71-L79)给出 `2CA3:4011` 与 `Wireless Mic Rx`。[mickey](https://github.com/shaanguan/mickey/blob/469618382ce8a32ddda813d30fa0f04c9db26032/mickey.m#L731-L798)只计 `E9` 按下，[MicTrigger](https://github.com/josh-vincent/dji-mic-mini/blob/e00f7183c513b889d3da06692dec8696a505ed9c/Sources/MicTrigger/Services/DJIButtonMonitor.swift#L112-L125)识别 `E9/EA` 的按下与松开。[USB HID 1.5 §15](https://www.usb.org/sites/default/files/hut1_5.pdf)定义二者为音量增减。项目按两用量的并集计一次按压，需实测同时、交错、重复与缺失松开报告。按 [Apple IOHIDValue.h](https://github.com/apple-oss-distributions/IOKitUser/blob/323ead896d04424f87184d8f6ff0cce811aab106/hid.subproj/IOHIDValue.h#L126-L135) 使用系统绝对时间。缺失时间戳时无法证明事件足够新鲜。
- [Core Audio UID](https://developer.apple.com/documentation/coreaudio/audiohardwareclock/uid) 应视为不透明字符串，[modelUID](https://developer.apple.com/documentation/coreaudio/audiohardwaredevice/modeluid) 用于比较型号。USB 枚举中唯一匹配与音频清单中唯一同名输入，仍有可能来自两个设备。验收应加入同名 USB 输入、热拔插和多接收器场景。若有可交叉核对的硬件标识，冲突时保持静音。不得解析 UID 猜测 VID/PID。
- [AVCaptureAudioDataOutput.audioSettings](https://developer.apple.com/documentation/avfoundation/avcaptureaudiodataoutput/audiosettings) 可在输出前转换格式。应分别记录 RX 的原生声道模式和回调的实际 PCM 布局。即使转换后为单声道 Float32，也无法由此判断 TX 数量、原始位深或安全轨是否保留。
