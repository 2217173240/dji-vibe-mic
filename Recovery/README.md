# DJI Vibe Mic 恢复资料 · 2026-12-31

本分支保存 [v2.0.3](https://github.com/Misakago/dji-vibe-mic/releases/tag/v2.0.3) 的项目文件、早期试验的查找方式和独立工程验证资料。项目本身仍以 [main](https://github.com/2217173240/dji-vibe-mic/tree/main) 为准。这里不提供系统安装包。

## 先看这一页

| 用途 | 入口 |
| --- | --- |
| 一次下载原始研究包 | [DJI-Mic-Evidence-20261231.zip](DJI-Mic-Evidence-20261231.zip) |
| 阅读 18 页中文报告 | [工程报告](evidence/DJI-Mic-Engineering-20261231.pdf) |
| 离线检索、计算和 Windows 验收记录 | 下载或解压后在浏览器打开 [index.html](evidence/index.html) |
| 复算 36 张表中的派生结果 | [环境、命令和各实验边界](evidence/README.md) |
| 查找公开图纸、手册与标准 | [238 条 PDF 索引](evidence/pdf-index.csv) · [84 处按页定位](evidence/data/drawings.csv) · [网页索引](evidence/data/web-index.csv) |
| 查找历史试验 | [早期原型分支](https://github.com/2217173240/dji-vibe-mic/tree/backup/2026-12-31-early) · [已评审的首轮改动](https://github.com/Misakago/dji-vibe-mic/pull/3) |

### 报告之后的进展

报告和压缩包按 09:01 UTC 的 v2.0.2 基准原样归档。其中待审的两项在 09:12 UTC 经维护者批准并合入，随后于 09:21 UTC 随 v2.0.3 发布。

- [#24 评审](https://github.com/Misakago/dji-vibe-mic/pull/24#pullrequestreview-6572420438) 在 macOS 重现了提前确认，复核了 6549、6550、6551 ms 和不同选项顺序。维护者使用合成输入。
- [#25 评审](https://github.com/Misakago/dji-vibe-mic/pull/25#pullrequestreview-6572421780) 覆盖 Mic 3 蓝牙名称和 USB 隔离。实际按键与音频仍待 [#5](https://github.com/Misakago/dji-vibe-mic/issues/5) 的设备验证。
- [#25 合入提交](https://github.com/Misakago/dji-vibe-mic/commit/7912ea8442c9b252a0dca1fea6f1c7d872619270) 的 Git 树为 `1ead402b03208c21b71c5c3d3b706e9589de55f6`，与报告验证的两项组合树一致。[#26 发布提交](https://github.com/Misakago/dji-vibe-mic/commit/14c549907ac668e82ad3a6d1aa6d738f7d2569fe) 仅修改发行说明和版本信息。
- [#6 Windows](https://github.com/Misakago/dji-vibe-mic/issues/6) 所需的真机验证仍然独立。模拟回放、已配对、名称匹配均不能替代真机计数。

## 校验历史资料

从本目录执行。只读取文件，无需连接设备。

```sh
(cd evidence && sha256sum --check SHA256SUMS && python3 replay/check.py)
```

报告源文件在 [report](report/)。运行 `python3 report/build.py` 从归档的表及状态重新生成离线 HTML。原研究包包含相同报告、索引与回放程序。PDF 原件和标准的权利归各自权利人，索引保留来源、页数、下载日期及 SHA-256。
