# 构建、更新与发布

## 分发选择

同一份源代码经 [Homebrew Cask](https://docs.brew.sh/Cask-Cookbook) 编译，终端和应用内都由 Homebrew 管理安装收据。这里需要实际写入「应用程序」和系统 HAL 目录、保留旧版本直至构建通过，并区分显式移除和升级。普通 Formula 的版本目录不适合作为这两处固定路径的所有者。

- [Cask 模板](../Distribution/dji-vibe-mic.rb.in) 校验 GitHub 标签归档的 SHA256。编解码库随源码提供，构建在 Homebrew 的无网络沙箱内完成，不更改 Gatekeeper。
- [Homebrew](https://docs.brew.sh/Installation) 在 Apple 芯片上可以安装普通二进制 Cask，因此能运行 `brew` 并不能证明本机有编译器。安装前先确认开发工具目录、Clang、Swift 6.2+ 和 macOS 26+ SDK。这些检查不会修改当前开发工具目录或安装系统软件。缺少工具时可按 [Apple 指引](https://developer.apple.com/documentation/xcode/installing-the-command-line-tools/)安装独立命令行工具。
- 正式构建根据实际 SDK 版本选择标签栏和辅助功能接口。编译时只有 SDK 提供声明才引用新接口，运行时仍按系统版本检查。虚拟设备及按键协议与此无关。
- Homebrew 和手动打包使用同一个[正式构建脚本](../Scripts/compile-release.sh)。它通过 `xcrun` 调用 Apple 的 Swift 和 Clang 编译器。应用、部署工具、图标工具和驱动中互不依赖的任务并行运行。Swift 任务共享本次构建的 SDK 模块缓存，提前准备 AVFoundation 和 MetalKit，保留 `-O` 与全模块优化。每个子任务都必须成功。Homebrew 安装结束时清理暂存源码和缓存。调试与测试仍用 SwiftPM。
- 参考 [PR #4](https://github.com/Misakago/dji-vibe-mic/pull/4)，仅在 Homebrew 模式且 `xcrun` 解析到完整版 Xcode 默认工具链时，对主应用的 Swift 编译传入 `-disable-sandbox`，避免重复创建宏插件沙盒。保留 Homebrew 对整个构建的限制。独立 CLT、手动构建、驱动和安装工具不使用这一参数。
- [构建脚本](../Scripts/build.sh) 拒绝以 root 编译，核对架构、系统、SDK、应用与驱动版本，签名后检查产物。安装包只有输入驱动，没有安装钩子。安装收据的副本只含压缩的应用、驱动包、校验值、驱动版本与一次性部署工具。
- [部署工具](../Scripts/Deploy.swift) 在应用目标目录准备新副本，核对标识和签名，通过同卷原子替换保留旧副本。驱动缺失、损坏或版本改变时才用系统授权对话框操作固定的系统目录。授权后先在受保护的临时目录复核包摘要。拒绝授权或安装失败时恢复旧应用。不会重启 Core Audio。
- 当前 Homebrew 在升级或重装的准备阶段也会调用卸载脚本。脚本只在直接父进程的 Homebrew 命令明确为卸载时移除文件，不记录参数。命令无法识别时停止并保留组件。Homebrew 更改此接口时需重新做安装、升级、回滚和删除实测。
- 交互式 `brew install` 首次安装通过校验后，部署工具用系统的 `open` 打开「设备」页。未加载的驱动仍显示待加载状态。迁移、升级、覆盖重装、非交互式部署和源码安装不触发首次打开。原来正在运行的应用按既有规则恢复。打开窗口失败时可从 Finder 启动。
- 版本检查使用 [GitHub 最新正式 Release 的固定资源](https://docs.github.com/en/repositories/releasing-projects-on-github/linking-to-releases) `update.json`。应用只接受三个非负整数的稳定版本、配套的驱动版本和两个 SHA256。限定 HTTPS 重定向，核对资源所属标签与清单版本，即使命中 ETag 缓存也重新核对。响应限 4096 字节，超时 18 秒。自动检查间隔至少 24 小时，连续失败最多退避到 8 天。暂停设备监听不影响每日更新检查。
- 1.0.4 起，清单附带多语言纯文本摘要，随清单一起缓存，无额外网络请求。新版本等听写、按键和校准空闲后自动提醒一次。手动检查始终显示结果。只有点击「更新」才会安装。
- 用户点「更新」后核对应用路径、收据、Tap 远端和工作树。仅对本项目的 Tap 获取 main 并验证指定配方后快进。通过固定参数运行一次 `brew upgrade --cask misakago/tap/dji-vibe-mic`，禁用全局自动更新。CLI 和 GUI 都不设置 `auto_updates true`，从而保留标准 Homebrew 升级语义。
- 构建前和重新打开前检查虚拟输入占用、待判定手势及系统状态。部署前再次检查实际设备使用情况。运行中的应用以进程锁标识这次更新，校验新应用与收据后由一次性工具等待旧进程退出，重新打开同一路径。系统在进程退出时释放锁。没有驻留更新服务。

对比了 [Sparkle 的发布方式](https://sparkle-project.org/documentation/publishing/)。双轨分发需要额外维护二进制包、签名密钥、更新源和 Cask 版本归属。当前选择源码构建，正式应用不含 Sparkle 或独立下载执行器。信任边界是指定的两个 GitHub 仓库、Homebrew 与本机工具链。摘要能发现不同步或损坏，无法抵御两个发布源同时失陷。本地签名不证明开发者身份。

## 试按模型

[PracticeMic.swift](../Sources/MenuApp/PracticeMic.swift) 用系统 MetalKit 绘制 [随包资源](../Resources/Practice)。模型含 8,120 个三角形。每个顶点按小端序存 4 个 Int16，前三项是归一化到 24 毫米的坐标，最后一项标记是否随配对键移动。各镜位的烘焙贴图在相邻角度间插值。按压动画使用独立的侧键位移，画面上的行程只服务交互演示。

进入试按时才创建视图。视图使用 [按需绘制](https://developer.apple.com/documentation/metalkit/mtkview/enablesetneedsdisplay)，空闲不刷新。无法创建 Metal 设备时显示静态图，屏幕试按仍可用。构建不需要 Blender、另装 Metal 编译工具或联网取材。发布检查逐个比对随包模型与贴图。

## 本地回归检查

macOS 应用和音频驱动都在本机测试。主仓库没有 GitHub Actions 的 Mac 任务，推送分支、标签和提交拉取请求都不会排队申请 Mac。Tap 仅用 Linux 检查标签源码、版本、SHA256 和配方。

在 Mac 上的 Git 工作副本中，提交本次改动后运行完整检查。

```sh
./Scripts/verify.sh --full
```

默认的 `./Scripts/verify.sh` 会运行单元测试、独立 HAL 宿主、打包和安装回退测试。加上 `--full` 会依次检查各语言文档、离线发布归档、优化构建以及应用和驱动的地址与线程安全。发布归档取自当前 Git 提交。检查使用合成音频和临时应用副本，不申请管理员权限，不启动真实音频流，不写入系统音频目录。实机验证方法见[测试记录](Verification.md)。

## 设计文件

[Blender 建模脚本](../Artwork/Transmitter.py) 参考[一代黑色发射器的外观](https://store.dji.com/cn/product/dji-mic-mini-tx-black?vid=177921)与[外形尺寸](https://www.dji.com/mic-mini/specs)。铭牌使用[三维模型的毫米轮廓](../Artwork/Inlay.json)和拉丝金属材质。外壳、背夹、穿孔网格、侧键、灯罩和金属边均为三维几何体。Cycles 使用材质和棚灯渲染，只有发光通道参与柔光合成。

维护者可用 Blender 5.3.1 运行 `./Artwork/render.sh`，在 `build/Art` 得到可编辑工程和透明渲染。全部尺寸使用同一渲染，小尺寸裁切稍紧。若只需创建工程，可给 Blender 脚本传入 --scene-only。导出脚本只保留 sRGB 像素，移除场景与渲染元数据。普通构建从 `Resources` 的透明图合成 macOS 图标。`./Scripts/screenshots.sh` 使用独立的调试构建导出简体中文、繁体中文、英语、日语和韩语的深浅色截图。英文首页为 `README.md`，简体中文、繁体中文、日文和韩文分别使用 `README.zh-Hans.md`、`README.zh-Hant.md`、`README.ja.md` 和 `README.ko.md`。运行 `./Scripts/selector.sh` 可用原生 BeatDial 与真实节拍时间表生成五种语言的深浅色 GIF，需本机安装 FFmpeg，仅文档生成时使用。旧版本的安装与修复入口会直接打开 `README.en.md`，修改英文首页后用 `cp README.md README.en.md` 同步这个兼容地址。

## 本机签名和系统权限

macOS 用[指定要求](https://developer.apple.com/documentation/xcode/creating-distribution-signed-code-for-the-mac/)判断应用身份。临时签名的要求绑定单次构建的哈希，重新编译后可能丢失原有授权。1.0.3 起，Homebrew 和源码安装共用[本机签名流程](../Scripts/LocalSigning.swift)。直接运行构建目录里的临时应用不走安装流程。

- 安装器在普通用户会话中生成专用的自签名代码签名证书。登录钥匙串中的名称为 `dji-vibe-mic Local Signing`。私钥通过匿名管道导入，标为不可导出，仅将系统 codesign 工具列为受信任的签名工具。不改变证书信任设置，不向钥匙串添加根证书，不读写 TCC 数据库。驱动仍单独签名。
- [本地签名](https://developer.apple.com/library/archive/technotes/tn2206/_index.html)用于让设备识别后续版本，不提供开发者身份证明或公证。使用同一账户能调用 codesign 的进程也可能使用该密钥。仅安装可信来源的代码。旧版首次迁移可能仍需重新授权。后续安装在替换前验证新包满足上一版本的指定要求，身份不匹配或钥匙串不可用时停止。
- 卸载及清除偏好保留钥匙串身份，便于重装。彻底停用时可在「钥匙串访问」中删除该专用证书及其关联私钥。已删除身份且无法恢复时，先卸载原应用再安装，重新允许所需权限。
- [独立签名测试](../Tests/Deployment/Signing.sh)使用一次性测试钥匙串，比较两次构建的代码哈希与指定要求，并确认切换签名者会被拒绝。系统仍自行决定各项授权。

## 提交签名

主仓库和 Homebrew Tap 的新提交都必须在 GitHub 显示 **Verified**。使用 GitHub 网页签名或 `createCommitOnBranch` 创建提交。使用本地签名时，先确认提交者邮箱已在 GitHub 验证，且与签名身份匹配。不要为匹配密钥而公开私人邮箱。

提交后在对应仓库核对 GitHub 返回的签名状态。只有 `verified` 为 `true` 且 `reason` 为 `valid` 才能继续发布。若本地验签成功但 GitHub 报 `bad_email`，参见 [GitHub 的邮箱匹配规则](https://docs.github.com/en/authentication/troubleshooting-commit-signature-verification/using-a-verified-email-address-in-your-gpg-key)。不要改写已发布的提交或标签。

```sh
gh api "repos/{owner}/{repo}/commits/$(git rev-parse HEAD)" --jq '.commit.verification | {verified, reason}'
```

## 本地验收

- **快速发布**用于只改外观、布局或文案的小版本。对照上个正式标签确认范围，复现并检查改动处，运行相关测试（如 `swift test --disable-keychain --no-parallel --filter MenuPlacementTests`），再运行 `./Scripts/build.sh` 和 `(cd dist && shasum -a 256 -c SHA256SUMS)`。只刷新受影响的截图。
- **完整发布**用于涉及设备、音频、按键行为、权限、签名、依赖、安装或更新逻辑的变更，以及影响范围不明确的情况。在本机运行 `./Scripts/verify.sh --full`。

两条路径都保留 Verified 提交、标签源码核对、Homebrew 校验和更新清单验证。Mac 构建与测试都在本机完成。

## 发布顺序

1. 更新 `Resources/Info.plist` 的短版本号和递增构建号。同步更新 `Distribution/ReleaseNotes.json` 的版本和五种语言的摘要，每种语言不超过 360 个字符。仅在驱动变动时更新 `Driver/Info.plist` 与 `MicAudio.h`，保持虚拟设备 UID 稳定。按上面的范围完成本地验收，核对提交签名。
2. 在同一提交创建 `vX.Y.Z` 标签并推送。工作树保持干净，运行 `./Scripts/release.sh`。脚本下载该标签的真实归档，与本地 Git 提交逐文件比较，生成 `dist/vX.Y.Z` 下的 Cask、`update.json` 和 `SHA256SUMS`。用 `--check` 可离线演练生成与校验。
3. 将生成的 `dji-vibe-mic.rb` 原样放入 Tap 的 `Casks`，核对版本与 SHA256，提交并推送同名标签，创建对应的 Tap Release。不要手改已发布版本的配方。
4. 在主仓库为该标签发布正式 Release，附上生成的 `update.json`、`SHA256SUMS` 和配方。GitHub 自动提供标签源码。以匿名 HTTPS 下载并重新验证三份摘要。最后检查安装、应用内更新、CLI 状态和保留的配置。

出现版本不同步时先保持原版本可用，确认两个仓库的标签、配方和更新文件完全一致后再重试。已发布的标签保持不变，修复使用新版本号。
