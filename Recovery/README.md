# DJI Vibe Mic 恢复资料 · 2026-12-31

本分支保存 [v2.0.3](https://github.com/Misakago/dji-vibe-mic/releases/tag/v2.0.3) 的项目文件、早期试验的查找方式和独立工程验证资料。项目本身仍以 [main](https://github.com/2217173240/dji-vibe-mic/tree/main) 为准。这里不提供系统安装包。

[恢复全部源码](#从一份完整克隆恢复代码) · [恢复图纸与复查数据](#恢复图纸复查物理数据) · [运行测试](#复跑独立测试)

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

## 从一份完整克隆恢复代码

通常只需克隆 fork 的 `main`。遇到历史工作分支丢失，或希望复原本次备份时，可在新目录内执行下面三条命令。需要 Git 2.30 以上和 Python 3.10 以上。请保留完整历史，不要使用 `--depth`。GitHub 提供的源码 ZIP 不包含 Git 历史。

```sh
git clone --single-branch --branch backup/2026-12-31 https://github.com/2217173240/dji-vibe-mic.git mic-backup
python3 mic-backup/Recovery/verify.py
python3 mic-backup/Recovery/restore.py mic-restored
```

后两步可离线运行。脚本只在尚不存在的 `mic-restored` 下创建新 Git 仓库，恢复工具不修改已有分支或配置远端。恢复后检出 v2.0.3 的 `main`，保留 11 条贡献分支、1 条早期试验分支和 v2.0.0 至 v2.0.3 四个本地标签。历史试验只用于比对。

[分支和提交表](history/refs.csv) 给出每项提交与 Git 文件树。[贡献索引](history/contributions.csv) 记录 11 条贡献分支对应的 PR、原提交、合并时间及主线提交。[历史增量包](history/changes.bundle) 需要随备份分支取得的主线对象，无法单独使用。早期已合入的 #3 也可从主线历史恢复。[上游标签索引](history/upstream-tags.csv) 另记 25 个标签的原对象、提交和文件树。

`verify.py` 按 [SHA256SUMS](SHA256SUMS) 检查资料，再逐项核对研究包与展开文件。它同时核对 [早期 62 份 DJI 文件的检查记录](history/dji-check-2.0.1.csv) 和项目索引。摘要用于识别内容变化，保留来自可信渠道的备份提交号可另行核实来源。

## 恢复图纸、复查物理数据

从上面两个目录的父目录执行。第一条命令会向索引中的公开 HTTPS 地址请求 PDF，需要 curl 和约 400 MiB 空间。下载只接受原始 SHA-256，重跑可补齐遗漏。可将 `--jobs 3` 减至 1。移除 `--fetch` 即只检查本地文件。若原站不再提供相同版本，请通过索引核实来源及版本差异。不要覆盖已有档案。

```sh
python3 mic-backup/Recovery/research/pdfs.py --fetch --jobs 3 mic-library
python3 mic-backup/Recovery/research/recheck.py mic-library
```

在浏览器打开 `mic-library/硬件图纸与PDF原文.html`，可按设备、文档编号或关键词查找。即使暂时没有原件，也能从 [检索页](research/硬件图纸与PDF原文.html) 的“在线原文”链接查找来源。

第二条命令需 Poppler 的 `pdftotext`。本次使用 25.03.0，核对了 8 张表。天线、传导功率、带宽及固件日期等来自原文提取。图纸定位、SAR 对照、固件摘要和部分产品字段含人工转录及条件标注。规格中文表以 [393 条归档规格值](research/specifications.csv) 为输入。不同地区网页可能变化，现场测量仍需单独记录。PDF 校验通过仅能说明文件与本次保存的摘要一致。

## 复跑独立测试

在 Linux 上按 [研究包说明](evidence/README.md) 准备 Swift、Clang、.NET 10、Python 及数值库。在上面的目录结构中使用以下命令，无需从工作分支重新抓取代码。

```sh
python3 mic-backup/Recovery/history/check_release.py mic-restored
bash mic-backup/Recovery/extra/run.sh mic-restored all
bash mic-backup/Recovery/evidence/replay/all.sh mic-restored replay-results
```

- `check_release.py` 读取 v2.0.2 和 v2.0.3 的发布清单及 Homebrew 文件，不执行安装。还可依次追加两个官方版本的源码 tar.gz 路径，比较压缩包摘要、每个文件及可执行位。
- `extra/run.sh` 在临时目录中构建历史用例。可将 `all` 换成 `delivery`（焦点及键盘活动）、`interaction`（选择器、试按、校准）、`usb`（进入试按的时序）或 `audio`（音频切换、驱动队列及模拟权限）。音频对照组故意关闭部分保护并检查三个预期断言，使用 Clang 的地址和未定义行为检查。所有键盘及设备操作均用替身。
- `replay/all.sh` 需要新的结果目录。默认复算 21 张表。另按研究包说明提供 ETSI 编码器可以比对 23 张。其他贡献者 #9 原型的复核是独立可选项，未将该分支并入本备份。
- 可选的 [报告渲染](report/print.py) 接受一个新的输出目录，使用 Python Playwright、PyMuPDF、Pillow、中文字体及 `/usr/bin/chromium`。PDF 的生成时间和字体会影响文件摘要。[资料库重建检查](report/library.py) 和 [链接检查](report/test-library.py) 接受已恢复的 `mic-library` 目录。

报告源文件在 [report](report/)。从本资料目录运行 `python3 -B report/build.py` 可从归档数据及当时的状态生成离线 HTML。资料不包含外站整份文档、音频、设备日志和个人附件。
