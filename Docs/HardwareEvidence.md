# 一代 DJI Mic Mini 的硬件依据

验收对象为一枚 **DMMT01 发射器（TX）**，USB 路径另配 **DMMR01 接收器（RX）**。先核对实物型号。[一代规格](https://www.dji.com/mic-mini/specs)还列出了手机版接收器 DMMR02。[二代规格](https://www.dji.com/mic-mini-2/specs)与 [2S 产品页脚注 4](https://www.dji.com/mic-mini-2s)显示，DMMT02 和 DMMT03 也可搭配 DMMR01。仅凭 USB 接收器标识无法判断发射器代次或数量。

查阅[系列对照表与中英文资料索引](HardwareFamily.md)，核对混连、声道、按键差异、指示灯、配件和固件冲突。应用的链路限制见[协议观测](WireEvidence.md)和[平台接口](PlatformEvidence.md)。

## 可复核的约束

[一代约束表](MicMiniConstraints.json)随源码固定一份可离线核对的记录。[硬件单元测试](../Tests/RemoteCoreTests/HardwareTests.swift)将固件记录和手册路径关联到[原始下载清单](DJIReferences.csv)，并用生产代码、HID 边沿和实际 liblc3 调用核对数据。测试不获取网络数据，不依赖设备或麦克风权限。

| 字段 | 来源及使用边界 |
| --- | --- |
| `target` | 单枚 DMMT01 搭配 DMMR01 是本项目的测试配置。M 模式是听写建议。型号不能从 HID 事件反推 |
| `manufacturer` | 规格和对比表。以 dBV 表示的灵敏度针对 1 kHz、94 dB SPL。标称 24 bit 不规定 Mac 转换后的位深 |
| `observedTransport` | [独立项目的协议观测](WireEvidence.md)。遇到未知端口或多个串口时拒绝开启。不能外推至其他代次 |
| `application` | 项目选定的 Float32、丢包隐藏上限、分片长度和中断时限。这些参数可以随实现变更 |
| `derived` | 用整数单位换算的采样数、净荷码率、状态间隔和每包字节数。字节数包含入口时间戳 |

更新固件时，先将新文件的来源、版本、页码及 SHA-256 记入清单，保留旧版本的证据。若硬件行为有变，再补充对应链路的[真机验收](Hardware.md)结果与回归案例。测试通过只说明代码与所列约束一致。

## 官方参数与适用条件

声学参数见 [DJI 麦克风对比表](https://www.dji.com/products/comparison-mic)中的 **DJI Mic Mini** 栏和[一代规格](https://www.dji.com/mic-mini/specs)。工作模式见[产品页及脚注 3、4、9](https://www.dji.com/mic-mini)和[一代 FAQ](https://www.dji.com/mic-mini/faq)。

| 项目 | 官方数据 | 对本项目的影响 |
| --- | --- | --- |
| 拾音 | 全指向，低切关闭时 20 Hz–20 kHz，开启时 100 Hz–20 kHz。48 kHz、24 bit | 48 kHz 的奈奎斯特频率为 24 kHz，可覆盖标称频带。逐路核对实际格式，产品位深不能决定 macOS 回调的字节布局。 |
| 灵敏度 | 咪芯在 1 kHz、94 dB SPL 时为 −40 ± 3 dBV。信噪比 70 dB，等效噪声 24 dBA，最大声压级 120 dB SPL | 咪芯电压、声压与数字满量程的参考值不同。缺少通道增益与校准数据时，不能将软件电平换算为声压或按 120 dB SPL 推算削波阈值。 |
| 增益与处理 | RX 拨轮有 5 档增益。TX 搭配 RX 时默认自动限幅，可在 DJI Mimo 调整。降噪有强、弱两档 | 比较音量和失真时固定档位、限幅、降噪与低切。手机蓝牙直连的设置限制不直接套用到 Mac。 |
| 声道 | RX 最多连接两枚 TX。M 混合为单声道，S 分开两路，Ms 提供原音和低 6 dB 的安全轨 | 听写建议只配一枚 TX 并使用 M。转成单声道后无法单独保留安全轨或按声道区分发射器。 |
| 无线 | TX、RX 均列出 GFSK 2 Mbps、蓝牙 5.3、2.400–2.4835 GHz、EIRP 小于 20 dBm | 400 m 是无遮挡、无干扰的开阔环境下 TX 与 RX 的最大传输距离。不能据此推算 Mac 蓝牙距离、有效吞吐或延迟。 |
| 续航 | TX 约 11.5 小时，RX 约 10.5 小时 | 测试条件为一发一收、近距无干扰、关闭降噪、RX 经 3.5 mm TRS 接相机。Mac 直连与 USB 需分别实测。 |

### 实物与供电核对

下表采用一代规格中的尺寸、约重和标称值。三者均为 3.87 V 锂离子电池，充电电压上限 5 V。充电盒标注 1.5–2 A，满电可为两枚 TX 和一台 RX 同时充满约 3.6 次。

| 型号 | 长 × 宽 × 高（mm） | 约重 | 容量与能量 | 工作 / 充电温度（°C） | 充满约需 |
| --- | --- | --- | --- | --- | --- |
| TX DMMT01 | 26.55 × 26.06 × 15.96 | 10 g，不含背夹磁铁 | 114 mAh，0.44 Wh | −10 至 45 / 5 至 45 | 90 分钟 |
| RX DMMR01 | 46.50 × 29.61 × 19.32 | 17.8 g，含接口保护盖 | 170 mAh，0.66 Wh | −10 至 45 / 5 至 45 | 100 分钟 |
| 充电盒 DMMC01 | 96.10 × 41.00 × 59.35 | 139 g，空盒 | 1,950 mAh，7.55 Wh | 5 至 45 / 5 至 40 | 2 小时 |

## 实物控制与连接

依据[中文用户手册 v1.0（2024 年 11 月）](https://dl.djicdn.com/downloads/DJI_Mic_Mini/20251230/DJI_Mic_Mini_User_Manual_CHS.pdf)第 5–7、10–15 页。

- **按 TX 的配对键。** 长按 2 秒触发配对，短按在支持的拍摄场景可控制录制。短按 TX 电源键控制降噪。双击 **RX** 的配对键会切换单声道和立体声。手册未定义电脑上的单击、双击、三击快捷键。
- **先确认配对目标。** TX 配对中蓝绿交替闪烁，正常电量下连接蓝牙设备后蓝灯常亮，连接 DMMR01 后绿灯常亮。英文 FAQ 与手册对灯色的描述有出入，需同时确认系统连接和实体响应。DMMC01 充电盒可自动配对 TX 与 RX。无 RX 信号时 TX 可进入省电模式，启用自动关机的设备在无配对信号 15 分钟后可关机。
- **电脑用法见手册 §2.7。** RX 通过线缆或连接头接电脑。§2.8 的 TX 蓝牙直连示例为手机和 DJI 拍摄设备。Mac 端切换软件路由无法改变实体配对，也不能保证同一枚 TX 同时向两个目标传音。

## 协议依据与可计算边界

以下数值来自[项目协议及第三方记录](Protocol.md)、[状态样本](../Tests/RadioFixtures/RadioFixtures.swift)和代码。上述 DJI 文档未给出 macOS 串口帧格式、按键报告周期、USB HID 映射、时钟偏差或抖动上限。

- [Bluetooth SIG Assigned Numbers §3.3](https://www.bluetooth.com/wp-content/uploads/Files/Specification/Assigned_Numbers.pdf) 定义 SDP 串口服务 UUID `0x1101`。RFCOMM 通道 12 是[应用限定](../Sources/MenuApp/Bluetooth.swift)。[USB HID Usage Tables 1.5 §15](https://www.usb.org/sites/default/files/hut1_5.pdf) 定义消费控制页 `0x0C`、集合 `0x01` 和音量增减 `0xE9/0xEA`。将这两个用量合并成 `2CA3:4011` 接收器上的一个键是[项目规则](../Sources/RemoteCore/Gestures.swift)。
- [解析器](../Sources/RemoteCore/Radio.swift)每帧取 111 字节音频，[解码器](../Sources/MicAudio/MicAudio.c)按 5 ms 处理。连续流每秒 200 帧，压缩音频净荷为 177.6 kbit/s，每帧 240 个采样。每 22 帧组成一份状态，即 110 ms 的流内时间。系统可将多帧合并回调。一次完整漏报若未留下可检测的断点，软件无法还原真实按压次数。
- [虚拟输入](../Sources/MicAudio/include/MicAudio.h)使用 48 kHz 单声道 Float32，每毫秒 48 个采样、192 字节。3,840 个采样占 80 ms，加 8 字节时间戳共 15,368 字节。[USB 转接](../Sources/MenuApp/ReceiverAudio.swift)请求本地转换并检查输出格式。缓冲时长只描述采样量，实际端到端时延还包括传输、调度和客户端处理。

## 固件回归

[官方下载页](https://www.dji.com/mic-mini/downloads)的[固件记录](https://dl.djicdn.com/downloads/DJI_Mic_Mini/20260421/DJI_Mic_Mini_Release_Notes_EN_20260421.pdf)列有 V01.01.00.39、.51、.56 和 V02.03.17.00。2026 年 4 月 21 日的 V02.03.17.00 仅说明修复已知问题。用 DJI Mimo 的「关于设备」分别记录 TX、RX 版本。升级后按[真机验收](Hardware.md)先在「试按」复测按键和断连，再测 USB 音量、声道、音频中断和恢复。记录固件、系统版本、模式和计数即可，无需保存声音、序列号或蓝牙地址。
