# macOS 接口与解码器的证据边界

[硬件依据](HardwareEvidence.md)列出 DJI 公布的参数，[链路证据](WireEvidence.md)核对公开样本与设备识别。下文对照 Apple 接口和仓库固定版本的 Google liblc3，说明哪些条件还要在目标 Mac 和固件上验证。

## 设备身份和权限

- **USB 音频。** [AVCaptureDevice](https://developer.apple.com/documentation/avfoundation/avcapturedevice/init%28uniqueid%3A%29) 按标识查找，找不到时返回空。[设备名](https://developer.apple.com/documentation/avfoundation/avcapturedevice/localizedname)用于界面显示。[AudioRoutes](../Sources/MenuApp/AudioRoutes.swift) 要求只有一路名称与传输类型匹配的音频输入，[ReceiverAudio](../Sources/MenuApp/ReceiverAudio.swift) 再按 UID 检查连接、音频能力和 USB 传输。两个框架的标识若无法对应，应停止转接。单凭名称无法证明设备身份。
- **USB 按键。** [输入监控授权](https://support.apple.com/guide/mac-help/control-access-to-input-monitoring-on-mac-mchl4cedafb6/mac)与[麦克风授权](https://developer.apple.com/documentation/avfoundation/requesting-authorization-to-capture-and-save-media)分开。[USB.swift](../Sources/MenuApp/USB.swift) 分别设置设备匹配和输入用量过滤。[IOHIDManagerOpen](https://developer.apple.com/documentation/iokit/1438369-iohidmanageropen) 会对当前及后续匹配的 HID 设备应用打开选项。独占范围不能靠回调只接收两个音量用量来界定。Apple 的 [IOHIDKeys.h](https://github.com/apple-oss-distributions/IOHIDFamily/blob/777ccd9698845aadf711e32d843c8c9b777431d9/IOHIDFamily/IOHIDKeys.h#L45-L75) 也说明主用量不能描述多集合设备的所有功能。实机须核对其他按键、正常音量控制和退出后的恢复。
- **蓝牙串口。** Apple 建议[异步打开](https://developer.apple.com/documentation/iobluetooth/iobluetoothdevice/openrfcommchannelasync(_:withchannelid:delegate:))前核对 SDP 服务，调用成功也只表示发起打开或找到已有通道。[应用](../Sources/MenuApp/Bluetooth.swift)还需等到新鲜、校验通过的状态报告。

## 三种不同的时间

| 时间依据 | 可推断内容 | 不能据此推断 |
| --- | --- | --- |
| [IOHIDValueGetTimeStamp](https://developer.apple.com/documentation/iokit/1433286-iohidvaluegettimestamp) | HID 事件的 OS AbsoluteTime，经换算后比较按键间隔 | 主队列收到事件的时间、蓝牙端的按键相位 |
| 串口连续帧和解码样本数 | 48 kHz 下每 240 个样本占 5 ms 流内时间 | 操作系统回调间隔、缺失整圈 8 位序号之前的真实历史 |
| [AudioWriter](../Sources/MenuApp/AudioWriter.swift) 接收的主机时间戳 | 入口之后的排队时间、会话先后关系 | 声音抵达咪芯的时刻、[媒体呈现时间](https://developer.apple.com/documentation/coremedia/cmsamplebuffergetpresentationtimestamp(_:))或端到端时延 |

## 音频块、时钟与隐私

1. [AVCaptureAudioDataOutput.audioSettings](https://developer.apple.com/documentation/avfoundation/avcaptureaudiodataoutput/audiosettings) 指定输出前的转换。按 [ASBD](https://developer.apple.com/documentation/coreaudiotypes/audiostreambasicdescription) 的定义，线性 PCM 一包一帧，单声道 Float32 每帧 4 字节。[就绪标记](https://developer.apple.com/documentation/coremedia/cmsamplebufferdataisready(_:))对没有数据的标记包也可能为真。要另验格式、样本数和字节总长。[复制 API](https://developer.apple.com/documentation/coremedia/cmblockbuffercopydatabytes(_:atoffset:datalength:destination:)) 支持底层内存不连续，失败时不能使用目标数据。
2. 8,192 是项目接受的单次 USB 样本上限。按 3,840 个样本拆分，4,096 分为 3,840 + 256，8,192 分为 3,840 + 3,840 + 512。分片共用同一入口时间。拆分守恒不保证实际传递无损，[采集队列](https://developer.apple.com/documentation/avfoundation/avcaptureaudiodataoutput/setsamplebufferdelegate(_:queue:))过慢会丢样，写入队列也有时限和容量限制。
3. Apple 说明 [DoIOOperation](https://developer.apple.com/documentation/coreaudio/audioserverplugindriverinterface/doiooperation) 的实际帧数可能与标称值不同。[缓冲区](../Driver/Buffer.h) 按本次请求处理。1,920 帧对应 40 ms 名义预缓冲，实际等待还受突发大小和读写相位影响。[GetZeroTimeStamp](https://developer.apple.com/documentation/coreaudio/audioserverplugindriverinterface/getzerotimestamp) 的种子变化提示宿主重新同步。检测换源、睡眠恢复及旧声音重放时，应同时检查样本时间和会话边界。
4. [StartIO](https://developer.apple.com/documentation/coreaudio/audioserverplugindriverinterface/startio) 要求只要还有客户端启动 I/O 就保持运行。[isRunningInAProcess](https://developer.apple.com/documentation/coreaudio/audiohardwaredevice/isrunninginaprocess) 只反映系统中至少一个进程正在使用设备。应用无法据此识别听写客户端或判断听写结束。其他获准的客户端也可以保持输入活跃。
5. [SetPropertyData](https://developer.apple.com/documentation/coreaudio/audioserverplugindriverinterface/setpropertydata) 的进程 ID 在宿主发起时可能为 0。[驱动](../Driver/DictationInput.c) 对自定义 PCM 写入拒绝非正 ID。写入者租期只能隔离并发写入，无法验证首个写入者的签名。写入调用成功也无法证明某个客户端已收到声音。升级系统后仍需用[实机清单](Hardware.md)检查授权、路由和跨进程传输。

## Google liblc3 v1.1.3

[上游说明](https://github.com/google/liblc3/blob/96a3af0beb5487aca3b98a4b992a539a1f6d80d1/README.md#L3-L12)把 5 ms 帧列为 LC3 Plus 功能，构建时不能关闭 `LC3_PLUS`。[解码接口](https://github.com/google/liblc3/blob/96a3af0beb5487aca3b98a4b992a539a1f6d80d1/include/lc3.h#L385-L416)中输出采样率传 0 表示沿用输入流的采样率。解码返回 0 表示正常，1 表示进行了丢包隐藏，−1 表示参数错误。[解码实现](https://github.com/google/liblc3/blob/96a3af0beb5487aca3b98a4b992a539a1f6d80d1/src/lc3.c#L734-L765)对空输入和无法解析的码流均可启动隐藏。因此 [VoiceDecoder](../Sources/RemoteCore/Audio.swift) 的 4 帧（20 ms）限制仅约束一次可识别序号跳变主动补入的空帧，不能给连续损坏码流的总隐藏时间设定上界。听感、实际误码率和固件兼容性仍需独立验证。
