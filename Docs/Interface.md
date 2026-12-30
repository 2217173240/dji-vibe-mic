# macOS 界面检查

按 Apple Human Interface Guidelines 检查本项目的交互。核对范围包括菜单栏弹窗、设备、快捷键、试按、授权和安装提示。以下是实现选择与可复查的测试，不代表 Apple 认证。

| 范围 | 实现与验证 |
| --- | --- |
| [菜单栏](https://developer.apple.com/design/human-interface-guidelines/the-menu-bar#Menu-bar-extras) | 15 点圆角方形机身与三维模型共用 DJI 铭牌轮廓。右下角只有两种状态。虚拟麦克风正被读取且已接通 DJI 音频时显示麦克风，其余情况显示带斜线的麦克风。按键连接状态另见菜单底部。两种[模板图像](https://developer.apple.com/documentation/appkit/nsimage/istemplate)均为 21 × 19 点，颜色随系统切换。默认弹窗为 236 × 150 点，上面三行显示操作与键帽，下方只有启动或暂停、状态文字、设置和退出。长组合键可以自然撑宽。面板可见期间不向前台应用发键。 |
| [菜单栏控件](https://developer.apple.com/documentation/swiftui/menubarextra) | HIG 优先建议简单菜单。本面板有实时击次、组合键提示和一行可独立操作的控件，采用系统提供的 `MenuBarExtra` 窗口样式。菜单栏空间不足时可从 Finder 打开设置。 |
| [设置窗口](https://developer.apple.com/design/human-interface-guidelines/settings) | 菜单收起后激活应用，把设置移到当前空间并置于前景。窗口使用普通层级，切换到编辑器后不会一直遮挡。窗口高度和辅助功能标题随页面变化，重新打开时恢复上次标签。 |
| [标签](https://developer.apple.com/design/human-interface-guidelines/tab-views)与[材质](https://developer.apple.com/design/human-interface-guidelines/materials) | 三个简短文字标签位于上沿，用[系统玻璃材质](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views)铺满导航栏背景。macOS 27 与相应 SDK 使用原生[标签选择器](https://developer.apple.com/documentation/swiftui/pickerstyle/tabs)，macOS 26 使用原生分段控件。「设备」和「快捷键」使用固定分组，按行数和说明文字的实际高度确定窗口尺寸。两页都没有滚动容器，录入快捷键和显示冲突提示时保留原来的说明区域。 |
| [按钮](https://developer.apple.com/design/human-interface-guidelines/buttons)与[辅助功能](https://developer.apple.com/design/human-interface-guidelines/accessibility) | 底栏控件至少 28 点高，图标按钮 28 × 28 点，映射行 31 点高。状态用文字表达，试按结果有文字、描边与选中语义。使用系统文字色和材质，尊重深浅色、提高对比度、降低透明度以及减弱动态效果设置。 |
| [旁白](https://developer.apple.com/design/human-interface-guidelines/voiceover) | 图标按钮有功能标签，装饰圆点不参与朗读。组合键使用 Control、Option、Command、Return 等可读名称。试按完成与快捷键冲突会发出辅助功能通知。已检查原生辅助功能树中的标签角色、名称和值。 |
| [键盘](https://developer.apple.com/design/human-interface-guidelines/keyboards) | 保留设置、退出与系统关闭窗口的标准操作。录入只在设置窗口获得焦点且选中录入项时生效，Esc 取消。切换页面、失去焦点或关闭时中止录入。自定义组合键按 Control、Option、Shift、Command 排列。 |
| [隐私](https://developer.apple.com/design/human-interface-guidelines/privacy)与[提醒](https://developer.apple.com/design/human-interface-guidelines/alerts) | 按功能提供授权入口，首次打开不会批量请求权限。安装、修复或移除音频组件由系统请求管理员授权。仅在组件状态异常时显示修复或重启说明。 |
| 听写设置 | 输入就绪后，「配置 Codex ↗」打开[设置首页](https://learn.chatgpt.com/docs/app/commands#deep-links)和一个可拖动的小窗口。按三步图解手动选择「语音」、麦克风和当前单击快捷键，可在同一窗口查看随应用打包的单击快捷键原图。即使无法打开客户端也能查看指引。配置不需要辅助功能权限，不读取或操作客户端控件。 |
| 界面语言 | 简体中文、英语、日语、韩语随 macOS 偏好切换。标签按各语言的固有宽度布局。保留原来的设置键和标签标识。权限说明、旁白、更新状态和修复链接使用同一种界面语言。系统设备名固定为「dji-vibe-mic」，UID 沿用旧版。 |
| [应用图标](https://developer.apple.com/design/human-interface-guidelines/app-icons)与名称 | Finder 显示 `dji-vibe-mic.app`。图标、短片和试按模型共用带金属铭牌的发射器模型。多分辨率 ICNS 在小尺寸时调整裁切，设置窗口和菜单不显示应用名或应用图标。 |
| [动效](https://developer.apple.com/design/human-interface-guidelines/motion)与试按 | 打开试按，模型从正面转到能看见配对键的位置后停住。屏幕点按和设备按键共用同一路反馈，键帽下沉，动作卡片高亮。开启「减少动态效果」后直接显示侧键并保留高亮。关闭或换页后销毁视图。 |
| 视觉节拍 | 首按唤醒，目标高亮时再按确认。112 × 30 点选择条不接受点击和焦点。当前胶囊上下各留 4 点，亮起时从左向右填充，填满后未确认就跳过。两拍之间不高亮任何动作。开启减弱动态效果时使用静态高亮。「快捷键」页提供每拍时长和六种预设高亮色，默认蓝色，图标按亮度切换黑白。校准时选择条固定在窗口内的提示下方。普通试按与正式操作在每组按键开始时异步匹配当前屏幕下方的窗口尺寸和位置，不读取标题、像素或应用身份。匹配不唯一时，按可用区域底部居中语音条的右侧定位。 |
| 虚拟麦克风 | 空闲时显示客户端要选的设备名，采集时显示音源和电平。只有磁盘组件正常，但服务未加载或仍在使用旧版时才提供「重启音频…」。用户确认且检测到系统音频空闲后才发起管理员授权。 |
| 测试听写 | 仅在用户点击后短时检查属于 Codex 的听写条、Core Audio 输入归属及写入成功的音频电平。手动测试不自动发键。切换前台窗口、断开设备或切换标签后不得补发。 |
| 软件更新 | 「设备」最后一行提供版本链接、检查、确认更新和进度。检查失败不打断用户。没有单独窗口、通知、红点或更新页。右键此行可复制诊断摘要。 |

## 菜单栏首次定位

双屏切换时，图标和弹窗可能先沿用上一块屏幕的右边距，图标稍后才移动到新位置。本机在 macOS 27.4 复现过图标横坐标从 1351 变为 1160，弹窗仍停在 1351 的情况。SwiftUI 的 [onAppear](https://developer.apple.com/documentation/swiftui/view/onappear%28perform%3A%29) 发生在首帧绘制前，延后一轮检查仍可能早于图标移动。

[NSScreen.main](https://developer.apple.com/documentation/appkit/nsscreen/main) 跟随键盘焦点。鼠标直接移到另一块屏幕点击时，焦点可能仍在原屏。菜单开始展开时只取一次 [NSEvent.mouseLocation](https://developer.apple.com/documentation/appkit/nsevent/mouselocation)，用 [NSMouseInRect](https://developer.apple.com/documentation/foundation/nsmouseinrect%28_%3A_%3A_%3A%29) 判断所在菜单栏。上下排列的屏幕共用边界时，内屏最上沿的点击归内屏。多屏副本和合成点击事件的背景见 [MenuBarExtraAccess 的讨论](https://github.com/orchetect/MenuBarExtraAccess/discussions/1) 和 [macOS 27 状态栏点击实测](https://actondon.com/blog/macos-27-status-item-clicks)。

系统按钮位置尚未更新时，先用点击位置及按钮宽度定位。菜单展开期间只认这块屏幕上本应用的 `NSStatusBarButton`，按[移动](https://developer.apple.com/documentation/appkit/nswindow/didmovenotification)、[尺寸变化](https://developer.apple.com/documentation/appkit/nswindow/didresizenotification)、[跨屏](https://developer.apple.com/documentation/appkit/nswindow/didchangescreennotification)及可见性变化校正弹窗。键盘打开时沿用系统选择的屏幕。菜单关闭或显示器重排后丢弃本次点击坐标，不监听全局鼠标事件。

## 复核方法

- 运行 `./Scripts/screenshots.sh`，检查 [Screenshots](Screenshots) 中深浅外观下的八张图。导出工具使用独立配置，不打开实际音频或按键设备。只在调试构建里捕获自身设置窗口，菜单由相同的 SwiftUI 视图在固定系统背景上绘制。实际菜单的半透明效果会随桌面变化。
- 运行 `./Scripts/verify.sh`，检查应用名称、签名、归档、依赖、许可证与调试组件隔离。单元测试还检查快捷键朗读、页面恢复和试按隔离。
- 保持焦点在外屏窗口，直接点击内屏菜单栏图标，收起后反向操作。分别点图标左右边缘、中心和屏幕上沿。第一次打开就应对齐，移入菜单后弹窗不跟随鼠标。再检查靠近屏幕右缘、较宽快捷键、仅听写模式及菜单栏图标重新排列的情况。
- 手动检查时，分别打开三个标签并关闭窗口，从 Finder 再打开。确认标题与选中项匹配，暂停状态保持不变。检查最宽按键组合、Esc、重复映射和窗口失焦。安装更多设备或授权后，连接、权限与音频提示仍应在对应行内。
- 更改单击快捷键，检查「配置 Codex」图解、提示和旁白读法同步变化。指引打开时不发送快捷键，关闭时丢弃未完成的按键序列。切换到其他应用、切换标签或锁屏时收起指引。设备页的「打开设置…」一次直达系统辅助功能列表，开启权限后自动刷新状态。未获得发键权限时，胶囊应正常唤醒并阻止实际发键。设备页「诊断…」显示上次确认的结果。
- 本机以 macOS 27.4 验证。macOS 26 兼容路径、完整旁白听读、所有系统辅助功能偏好组合和不同屏幕缩放仍需在对应环境复核。
