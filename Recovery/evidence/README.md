# DJI Vibe Mic 硬件与软件独立核验

基准为 [v2.0.2](https://github.com/Misakago/dji-vibe-mic/releases/tag/v2.0.2) 的源码快照。打开同目录 `index.html` 可离线阅读报告、搜索全部 36 张表、按页定位图纸、导出筛选结果和调整 6 组计算参数。只有点击资料链接才会访问外站。交互页中的 Windows 记录为空表，仅供手动实机试验，数据不自动提交。

本轮没有连接 DJI 设备。测试使用合成字节流、合成音频、假时钟和受限的系统替身。未发送真实按键、安装音频驱动、录制音频或改变系统设备。报告中来自社区的实机观察、维护者在 macOS 上的复核、本地 Linux 结果和基于公式的估算分别标明。

## 入口

| 目录或文件 | 用法 |
| --- | --- |
| `DJI-Mic-Engineering-20261231.pdf` | 18 页中文报告。链接指向公开来源，交互检索和计算器请用同目录的 HTML。 |
| `PR-SNAPSHOT.json` | 复核时的主线、提交、评审链接、CI 和讨论截止位置。仅保留公开元数据。 |
| `pdf-index.csv` | 238 个 PDF 来源，按 SHA-256 去重为 233 份，7,652 页。相同内容保留不同入口和 `same_as`。 |
| `data/drawings.csv` | 84 条尺寸图、手册部位图、送测内外照、保密申请及器件参考图。用 `source` 连接 PDF 索引，`pages` 为文件页序。 |
| `data/web-index.csv` | 140 条网页、标准及配套资源入口，含 6 份中英历史规格快照。当前索引列取得时刻、请求网址、最终网址与摘要。历史快照以原网页的 canonical 地址和文件修改时间标记，抓取时间留空。 |
| `data/regional.csv` | 另列 37 个地区登记来源的 43 条转录，含地区、注册编号与原文件摘要。第三方索引供查找原记录。 |
| `data/specs-zh.csv`、`acoustic.csv`、`firmware.csv` | 官方规格、对比表、固件发行记录。保留使用条件与地区原字段。空白表示未列或不适用。Mini 2 最大声压的 1% THD 条件见中英规格快照，法语移动页未列这一条件。 |
| `data/parts.csv` | 单样机拆解中报告的器件和读数。原报道与参考器件分别留存来源及摘要。图片顺序按报道正文，定位号为报道内资源标记。 |
| `data/antenna*.csv`、`conducted.csv`、`bandwidth.csv`、`sar.csv` | 天线、功率、带宽与吸收率报告。按型号、路径、调制、频点和测试条件读取。不得合并不同天线和不同工况的极值。 |
| `replay/` | 独立复跑脚本和测试桩。运行时从指定本地 Git 对象读取项目源码。 |
| `SHA256SUMS` | 本包文件摘要。内容摘要用于复核文件身份，不保证外站内容永不变化。 |

三代 Mini 发射器为 DMMT01、DMMT02、DMMT03。Mic 2、Mic 3 使用 DMT02、DMT03。接收器跨代复用，不能只靠名称、VID/PID 或通道号判断按键和音频兼容。FCC 展品经 fccid.io 镜像取得。DMMT02 的直接 FCC 材料、部分后续型号内部照片、完整整机电路图和固件时序仍缺乏直接证据。未分发原始 PDF、第三方代码与硬件日志。外部来源许可由各权利人规定。

## 快速核对

在解压后的目录中执行。只需 Python 3，摘要命令为 Linux 示例。

```bash
sha256sum --check SHA256SUMS
python3 replay/check.py
python3 replay/physics.py ./calculated
```

`check.py` 检查索引关联、单位、页数、边界决策及结果总数，不访问网络。`physics.py` 仅使用 Python 标准库，输出 9 张推导表。声压到电压采用 94 dB SPL 的产品参考值。传播常量 299,792,458 m/s，声速假设 343 m/s，双路径模型假设同幅同源。瞬时按键采样模型不含固件锁存或消抖。

## 从源码重跑

本轮 Linux x86-64 环境为 Swift 6.2.4、Clang 17、.NET SDK 10.0.405、Python 3.12、NumPy 2.3.5、SciPy 1.17.0、Git、Bash、GNU make。使用小端、IEEE 754 浮点。构建工具、系统数学库、BLAS 和 CPU 不同可能造成末位差异。`check.py` 按字节比较并列出有差异的表，不会把不同数据悄悄视为等价。

需要正常 Git 克隆和相应提交。以下命令在新目录准备源码。若已具备这些对象，可使用现有仓库。拉取 PR 引用只用于找到历史提交，实际运行固定在下表的对象。若上游重写分支，请从保存的本地克隆查找对应对象，不用新提交替代。

```bash
git clone https://github.com/Misakago/dji-vibe-mic.git ./source
git -C source fetch origin refs/pull/24/head refs/pull/25/head
git -C source fetch origin refs/pull/9/head
bash replay/all.sh ./source ./results
```

| 快照 | 提交 |
| --- | --- |
| #19 与 #20 已合入，作为解析差分的旧基准 | `e389c3723505b6cd27208f2e4934ddcace7080c6` |
| 2.0.2，含 #19–22 | `19cae4f2bf710b5c840a35df827162d86387ea44` |
| [#24](https://github.com/Misakago/dji-vibe-mic/pull/24) 高亮边界 | `e74e072913c0b4ca9fcf9f29a3a0fc1eaaa4b1fd` |
| [#25](https://github.com/Misakago/dji-vibe-mic/pull/25) Mic 3 蓝牙名 | `6b27db72fb6f99d4d6967d6d0a43d53d026afc40` |
| [#9](https://github.com/Misakago/dji-vibe-mic/pull/9) 另一贡献者的旧原型，可选 | `4530602bc5ab2fd95d5ce81c6d7599c9c981176a` |

`all.sh` 需要一个尚不存在的结果目录。它核对各 Git 树并在临时目录解出文件，不切换调用者的分支。没有 #9 对象时跳过单独的原型检查。没有提供 ETSI 工具时跳过两张参考互操作表，其余 21 张计算及回放表仍可重跑。

## 可选的发布核对

将 [官方标签对应的源码压缩包](https://github.com/Misakago/dji-vibe-mic/archive/refs/tags/v2.0.2.tar.gz) 以及 [版本页](https://github.com/Misakago/dji-vibe-mic/releases/tag/v2.0.2) 的 `dji-vibe-mic.rb`、`update.json` 放到独立目录 `downloads`，压缩包文件名为 `dji-vibe-mic-2.0.2.tar.gz`。执行 `python3 replay/check-release.py ./source ./downloads`。脚本不解压至磁盘，核对发布时的三个摘要、Git 标签、更新清单、发行说明、驱动版本以及 352 个文件的字节和可执行位。上游若重新生成压缩包，摘要可能发生变化，须重新核定来源。

## 可选的 ETSI 互操作

参考软件由 ETSI 单独发布，需按其许可取得。使用 [TS 103 634 V1.7.1 电子附件](https://www.etsi.org/deliver/etsi_ts/103600_103699/103634/01.07.01_60/ts_103634v010701p0.zip) 的 V1.9.2ETSI 浮点与定点版本。以下示例假定已将附件保存为 `etsi-reference.zip`，并已核对许可和源码。

```bash
echo '0b9de69247d2f24ae782ada4255e31c044a1ab4f14ec6798ccf6dd3651d77f7e  etsi-reference.zip' | sha256sum -c -
unzip -q etsi-reference.zip -d ./reference
ref="$PWD/reference/ETSI_Release/LC3plus_ETSI_src_v78d6b913cb5_20260615/src"
make -C "$ref/floating_point" all OPTIM=2 -j3
make -C "$ref/fixed_point" all OPTIM=2 -j3
bash replay/all.sh ./source ./results-with-etsi "$ref"
```

## 复跑各自覆盖什么

- `confirm.py` 从实际 Swift 解析器喂入分片流，比较 3,024 个确认边界。另查 594 个恢复样例和 1,221,480 个合成时钟组合。包含高亮前一毫秒、相等和高亮之后，提前与合格样本数量故意平衡。
- `comparison.py` 使用 221,229 个合成名称，比较发布版、#25 和假设直接改共用名称表的后果。它不连接蓝牙设备。
- `run-usb.sh` 把上游 11 组共享数据、11,774 个生成场景和 15 组选择器输入分别交给 Swift 识别器与独立 C# 同步参考模型。仓库自带的 C# 示例只验边沿和松开时刻。这里的计数不能代替 [Issue #6](https://github.com/Misakago/dji-vibe-mic/issues/6) 需要的 Windows 实机结果。
- `windows-review.py` 只在 #9 固定对象存在且三个源码摘要匹配时抽取纯逻辑，用假窗口和假接收端复现旧问题。该原型不是主线实现。
- `run-diff.sh` 比较十万条确定性解析流的音频内容、控制、中断与字节到达顺序。随机种子为 0x5064011。它不生成有效物理射频信道。
- `run-dsp.sh` 调用项目的 liblc3 与 VoiceDecoder，生成单音、延迟、丢帧、合成类语音对照。单音残差与主观音质、真人听写准确率须分开理解。
- `run-buffer.sh` 用固定非零 PCM 输入真实 C 队列，统计首次非零之后的静音。输入块长度 0 表示周期性混合块。profile 0 为固定种子的伪随机延迟，1 为每 37 批一次的尖峰，2 为交替延迟。跳样事件是按读指针前进量推算的下界。
- `compare-startup.py` 只在临时副本改启动等待，比较 12,000 个 1 秒样例。改法与逐帧增益候选均为实验，没有进入产品。
- `startup-bounds.py` 运行 `prefix.c` 的同前缀反例，再把 8 种预填参数各自放到原网格及独立网格。每组均有 12,000 个场景，共 192,000 次运行。第二网格更换种子、相位、渲染大小，延迟分布和输入族不变。原表 `startup-alt.csv` 与这里的原网格 20 ms 上限使用相同条件，不重复计样。可通过环境变量 `GRID_CFLAGS` 指定实验编译参数。
- `interop.py` 对比常规和 HR 模式下的 288 组编码与解码组合。`wire.py` 复跑 1,152 组真实 Swift 分片组合，检查每个已发出的采样并单列尚在批内的尾部。HR 错配是有意设置的负对照。

本包没有将任何未知硬件参数补成“实测值”。实际产品的输入来源、设备重连、系统音量、按键、端到端延时和听写会话仍需分别验证。


### 启动扫描字段

`startup-bounds.csv` 中 0–9 号输入族依次为指定周期、4–8 帧、4–6 帧、4–11 帧、4–16 帧的伪随机块、4 / 8 帧交替、三次 4 帧后一次 8 帧、三次 1,920 采样后一次 8,192 采样、固定 1,200 及固定 960 采样。每帧 240 个采样。所有场景均为合成压力试验。原网格的渲染块为 128 / 256 / 480 / 512 / 1024，独立网格为 64 / 192 / 384 / 960 / 2048。延迟上限为 0 / 4 / 8 / 10 / 16 ms。

`added_burst_cap_ms` 是在不等长起始队列中提高估计突发长度的上限，最终估计不超过 40 ms。它与真实多等的时间不同，后者见 `mean_shift_ms` 和 `max_shift_ms`。可用性仅针对连续单调的输入、双点插值、首个非零之后不跳样且不合成补帧的理想时钟模型。设渲染开始前已发布 H 个采样，读速每输出一帧消耗 r 个采样，连续输出最多 ceil(max(0,H−1)/r) 个。慢速 0.998 的上限被突破时有必然短缺，快速 1.002 仍足够时可排除单纯供给不足。计数不包含 CPU 性能和系统调度保证。
