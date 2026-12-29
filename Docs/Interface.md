# macOS 界面检查

按 Apple Human Interface Guidelines 检查本项目的交互。核对范围包括菜单栏弹窗、设备、快捷键、试按、授权和安装提示。以下是实现选择与可复查的测试，不代表 Apple 认证。

| 范围 | 实现与验证 |
| --- | --- |
| [菜单栏](https://developer.apple.com/design/human-interface-guidelines/the-menu-bar#Menu-bar-extras) | 使用系统单色麦克风与暂停符号。默认映射下弹窗为 236 × 150 点，上面三行显示操作与键帽，下方只有启动或暂停、状态文字、设置和退出。长组合键可以自然撑宽。面板可见期间不向前台应用发键。 |
| [菜单栏控件](https://developer.apple.com/documentation/swiftui/menubarextra) | HIG 优先建议简单菜单。本面板有实时击次、组合键提示和一行可独立操作的控件，采用系统提供的 `MenuBarExtra` 窗口样式。菜单栏空间不足时可从 Finder 打开设置。 |
| [设置窗口](https://developer.apple.com/design/human-interface-guidelines/settings) | 菜单收起后激活应用，把设置移到当前空间并置于前景。窗口使用普通层级，切换到编辑器后不会一直遮挡。窗口高度和辅助功能标题随页面变化，重新打开时恢复上次标签。 |
| [标签](https://developer.apple.com/design/human-interface-guidelines/tab-views)与[材质](https://developer.apple.com/design/human-interface-guidelines/materials) | 三个简短文字标签位于上沿，用[系统玻璃材质](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views)铺满导航栏背景。macOS 27 与相应 SDK 使用原生[标签选择器](https://developer.apple.com/documentation/swiftui/pickerstyle/tabs)，macOS 26 使用原生分段控件。表单使用普通系统分组。 |
| [按钮](https://developer.apple.com/design/human-interface-guidelines/buttons)与[辅助功能](https://developer.apple.com/design/human-interface-guidelines/accessibility) | 底栏控件至少 28 点高，图标按钮 28 × 28 点，映射行 31 点高。状态用文字表达，试按结果有文字、描边与选中语义。使用系统文字色和材质，尊重深浅色、提高对比度、降低透明度以及减弱动态效果设置。 |
| [旁白](https://developer.apple.com/design/human-interface-guidelines/voiceover) | 图标按钮有功能标签，装饰圆点不参与朗读。组合键使用 Control、Option、Command、Return 等可读名称。试按完成与快捷键冲突会发出辅助功能通知。已检查原生辅助功能树中的标签角色、名称和值。 |
| [键盘](https://developer.apple.com/design/human-interface-guidelines/keyboards) | 保留设置、退出与系统关闭窗口的标准操作。录入只在设置窗口获得焦点且选中录入项时生效，Esc 取消。切换页面、失去焦点或关闭时中止录入。自定义组合键按 Control、Option、Shift、Command 排列。 |
| [隐私](https://developer.apple.com/design/human-interface-guidelines/privacy)与[提醒](https://developer.apple.com/design/human-interface-guidelines/alerts) | 按功能提供授权入口，首次打开不会批量请求权限。安装、修复或移除音频组件由系统请求管理员授权。仅在组件状态异常时显示修复或重启说明。 |
| 听写设置 | 输入就绪后，「配置 Codex ↗」出现在状态旁。说明区和按钮提示使用当前单击映射。点击后才打开[官方设置链接](https://learn.chatgpt.com/docs/app/commands#deep-links)。仅在已有辅助功能权限、客户端签名匹配、窗口仍在前台、侧栏按钮唯一时，尝试点一次「语音」。没有权限或无法确认目标时停留在设置页。无法打开客户端时可手动查看相应语言的图文指南。 |
| 界面语言 | 简体中文、英语、日语、韩语随 macOS 偏好切换。标签按各语言的固有宽度布局。保留原来的设置键和标签标识。权限说明、旁白、更新状态和修复链接使用同一种界面语言。系统设备名「听写麦克风」与 UID 保持不变。 |
| [应用图标](https://developer.apple.com/design/human-interface-guidelines/app-icons)与名称 | Finder 显示 `dji-vibe-mic.app`。图标、短片和试按模型共用带金属铭牌的发射器模型。多分辨率 ICNS 在小尺寸时调整裁切，设置窗口和菜单不显示应用名或应用图标。 |
| [动效](https://developer.apple.com/design/human-interface-guidelines/motion)与试按 | 打开试按，模型从正面转到能看见配对键的位置后停住。屏幕点按和设备按键共用同一路反馈，键帽下沉，动作卡片高亮。开启「减少动态效果」后直接显示侧键并保留高亮。关闭或换页后销毁视图。 |
| 软件更新 | 「设备」最后一行提供版本链接、检查、确认更新和进度。检查失败不打断用户。没有单独窗口、通知、红点或更新页。右键此行可复制诊断摘要。 |

## 复核方法

- 运行 `./Scripts/screenshots.sh`，检查 [Screenshots](Screenshots) 中深浅外观下的八张图。导出工具使用独立配置，不打开实际音频或按键设备。只在调试构建里捕获自身设置窗口，菜单由相同的 SwiftUI 视图在固定系统背景上绘制。实际菜单的半透明效果会随桌面变化。
- 运行 `./Scripts/verify.sh`，检查应用名称、签名、归档、依赖、许可证与调试组件隔离。单元测试还检查快捷键朗读、页面恢复和试按隔离。
- 手动检查时，分别打开三个标签并关闭窗口，从 Finder 再打开。确认标题与选中项匹配，暂停状态保持不变。检查最宽按键组合、Esc、重复映射和窗口失焦。安装更多设备或授权后，连接、权限与音频提示仍应在对应行内。
- 更改单击快捷键，检查「配置 Codex」提示和旁白读法同步变化。测试有权限、无权限和中途切换前台应用的情况。导航只在点击后短时运行，跳转期间取消未完成的按键序列。没有快捷键模拟、输入值读取或设置写入。
- 本机以 macOS 27.4 验证。macOS 26 兼容路径、完整旁白听读、所有系统辅助功能偏好组合和不同屏幕缩放仍需在对应环境复核。
