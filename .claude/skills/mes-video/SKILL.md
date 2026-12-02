---
name: mes-video
description: 录 MES 客户端（OrBit Browser）窗口成 MP4，并可加中文配音、字幕、控件高亮；也能在后台驱动客户端——识别当前环境、ALT+Q 退出全部功能、命令框执行命令、插件管理里查找插件并点插件预览。当用户要「录屏/录像/操作录像/视频证据/配音字幕/识别环境/重置页面/打开功能/插件预览/自动操作客户端」时用。全程不切前台、不碰数据库、不改 MES 配置。
---

# mes-video

后台把 OrBit 客户端窗口录成 MP4，配中文配音、字幕和控件高亮，当操作证据用。

**来源**：从 wxbot（`e:\wecom-aibot`）的 `zhuo-e2e-test` 技能里抽出的视频部分。
上游那套依赖 e2e 流水线产物；本仓库没有那条流水线，这里改成**自己写解说稿 + 从 MES 元数据取现场数据**就能出成片。

## 硬约束

1. **录像只读**：抓帧只调 `PrintWindow`，不切前台、不抢焦点、不动鼠标、不按键。
2. **驱动在后台跑**：`orbit_drive.py` 默认纯窗口消息，不置前、不动真实鼠标，前台窗口不变。
   只有 `--foreground` 才切屏（备用路径）。
3. 不写 MES 库、不改 MES 配置、不动凭据。查现场数据只读 `SysPlugIn` / 元数据表 / `SysText`。
4. 代码里不写机器级绝对路径：窗口靠正则/hwnd，输出目录由调用方给。

## 驱动客户端（orbit_drive.py）

识别「这是哪套库、哪个模式、当前哪个页」，并在左上角命令框执行命令。

```bash
# ① 识别环境：窗口 / 模式 / 当前页 / 状态栏 IP(库名) / 对应 db/catalog 库
.venv/Scripts/python.exe -I .claude/skills/mes-video/scripts/orbit_drive.py env

# ② 只定位命令框，不操作
.venv/Scripts/python.exe -I .claude/skills/mes-video/scripts/orbit_drive.py find

# ③ 在命令框执行命令（默认 dry-run，--apply 才真动）
.venv/Scripts/python.exe -I .claude/skills/mes-video/scripts/orbit_drive.py search PLUG --apply

# ④ 页面内控件：列表左下角查找框输入回车 / 按文字点按钮
.venv/Scripts/python.exe -I .claude/skills/mes-video/scripts/orbit_drive.py filter ABKS --apply
.venv/Scripts/python.exe -I .claude/skills/mes-video/scripts/orbit_drive.py click 插件预览 --apply

# ⑤ 组合：查找框过滤 → 点「插件预览」，报告弹出的窗口
.venv/Scripts/python.exe -I .claude/skills/mes-video/scripts/orbit_drive.py preview ABKS --apply

# ⑥ 一条命令：不在插件管理页就先开 PLUG → 过滤插件命令 → 点「插件预览」
.venv/Scripts/python.exe -I .claude/skills/mes-video/scripts/orbit_drive.py open MSOTD --apply
```

`open` 的输出就一条链路，测试前准备 + 执行：

```
[drive] ALT+Q 重置页面（已关闭全部功能）   ← 预检：客户端没开会先报错退出
[drive] 命令框(control) 后台 文本 'PLUG'
[drive] 后台输入 'PLUG'，已回车
[drive] 标题变化：元对象建模 → 插件管理
[drive] 后台输入查找框 2100750 文本 'DSSS'
[drive] 查找框已输入 'DSSS' 并回车
[drive] 后台点击控件 1314068 '插件预览' 客户区(200,28)
[drive] 弹出窗口 '插件预览' 1000x962
```

测试前准备就是 ALT+Q：客户端不在会先报错，能发出去就说明客户端活着。
不再单独做「插件是否存在」的检查——过滤 + 点预览的结果自己会说明。
`ALT+Q` 后要等标题里的命令/页名清空（脚本轮询 24 次 × 0.25 秒）再继续，
否则页面还没关完就误判「已在插件管理页」。

页面内控件同样不缓存句柄，每次重枚举后代窗口定位。

**全部默认后台**，不置前、不动真实鼠标、不抢焦点，你的前台窗口不变：

| 动作 | 后台做法 |
|---|---|
| ALT+Q 退出全部功能 | `AttachThreadInput` + `SetKeyboardState` 伪造 Alt 按下，发 `WM_SYSKEYDOWN`，等 0.8 秒再还原（还原太早等于没发） |
| 命令框输入 | UIA `ValuePattern.SetValue`（输入法、Alt 卡住都不影响） |
| 命令框执行 | 等客户端展开下拉后，`WM_KEYDOWN VK_RETURN` |
| 列表查找框 | 退格清空 + `WM_CHAR` 输入 + `WM_CHAR 0x0D` 回车 |
| 点按钮 | `WM_LBUTTONDOWN/UP` 投递到控件（客户区坐标） |

`--foreground` 才置前并用真实鼠标（会切屏），仅作备用。

| 控件 | 判据 |
|---|---|
| 命令框 | 窗口左上 15% 宽 × 35% 高、宽高比 ≥ 2.2 的横条，取面积最小；找不到退回固定比例坐标 |
| 列表查找框 | 可见 `COMBOBOX`，窗口下半（rel top ≥ 0.85）、左半边（rel left ≤ 0.6），宽 60..700 高 15..80（随 DPI 缩放） |
| 按钮 | `GetWindowText` 精确等于给定文字，多个候选取面积最小 |

**命令框为什么不用键盘模拟**：客户端常装搜狗拼音，字母被输入法吃掉，OrBit 收不到
TextChanged，下拉不展开，Enter 就没有可执行项。UIA 直接设值绕开输入法。

环境怎么判：

| 字段 | 来源 |
|---|---|
| 客户端识别 | 进程名 `Browser.exe` / `BrowserPro.exe`（硬判据）；标题正则 `OrBit Browser` 只做兜底 |
| 多开选窗 | 前台 → 标题带 `(XXX-页名)` → 非最小化 → 面积大；同尺寸堆叠时靠「有没有进功能页」区分 |
| **对应库** | **唯一标准：窗口状态栏右下角 `IP(库名)`**。UIA 读 `ToolStripStatusLabel.Name` → 按 HOST 对上 `db/catalog/*` |
| 模式 / 当前页 | 窗口标题 `[MODELING]` 与 `(PLUG-插件管理)` |
| 远端 IP | 进程的 ESTABLISHED 连接（netstat 解析） |
| 登录历史 | `OrBitWCFLinkHistory.txt` / `OrBitWCFUrl.txt`，**只展示，不参与判库**（安装目录共享文件，双开会串） |

**判库只有一条路。** 状态栏读不到就是「未识别」，不拿 URL、库名、进程路径去猜。

状态栏怎么读：`scripts/uia_status.py`，ctypes 直调 `UIAutomationCore.dll`，不依赖 comtypes。

```bash
# 单独读某个窗口的 IP(库名)
.venv/Scripts/python.exe -I .claude/skills/mes-video/scripts/uia_status.py 527908
# {"text": "192.168.0.21(JIBAN)", "ip": "192.168.0.21", "db": "JIBAN"}
```

状态栏是 WinForms `StatusStrip`，项为 `ToolStripStatusLabel`（纯绘制、无子 HWND）：
`WM_GETTEXT` 只回控件名、MSAA 只给 1 个无名 child，**只有 UIA 的 `CurrentName` 拿得到**。

**正式库红线**：`active.stage=prod` 时不得驱动/录制，先确认窗口。两个客户端同时开时可能一个 test 一个 prod。

查不到就写空并在 `confidenceNote` 说明，不猜。

## 依赖

| 依赖 | 用途 | 缺了会怎样 |
|---|---|---|
| Windows + Pillow | `PrintWindow` 抓帧 | `video-result.json` 写 `SKIP` |
| ffmpeg | 编 MP4 / 烧字幕 | 同上，`SKIP` |
| ffmpeg 带 libass | 烧 ASS 字幕 | 只出外挂 `.srt`，不烧画面 |
| pywin32 + 中文 SAPI 语音 | 中文配音 | 只出字幕/高亮 |
| PowerShell + `scripts/query_meta.ps1` | 取 MES 现场数据 | 没现场数据也能录，只是没有控件清单/自动裁剪 |

OrBitMES 的 `.venv` 已装 pillow、imageio-ffmpeg、pywin32。ffmpeg 解析顺序：
`skill.config.json` 的 `ffmpeg` → 环境变量 `ZHUO_E2E_FFMPEG` → PATH → `imageio-ffmpeg` 自带的。

## 快速上手

解释器一律用 `.venv/Scripts/python.exe`。

```bash
# ① 自检：列出匹配的窗口 + 解析 ffmpeg + 试抓一帧（不写任何文件）
.venv/Scripts/python.exe -I .claude/skills/mes-video/scripts/mes_video.py probe

# ② 一条命令：查现场数据 → 录 N 秒 → 出成片（recording-narrated.mp4）
.venv/Scripts/python.exe -I .claude/skills/mes-video/scripts/mes_video.py all \
  --env jiban-mes-prod --plugin CKDYN --script var/notes.json --seconds 30

# ③ 只录，不配音
.venv/Scripts/python.exe -I .claude/skills/mes-video/scripts/mes_video.py record --seconds 30

# ④ 给已有录像补配音/字幕
.venv/Scripts/python.exe -I .claude/skills/mes-video/scripts/mes_video.py narrate \
  --video-dir var/video/20261130-114233-video --script var/notes.json
```

`--env` 是 `db/catalog/` 里的库名，`--plugin` 是插件命令（如 `CKDYN`、`KDYN`）。

## 解说稿（自己写一份 json）

```json
{
  "title": "CKD装箱扫描 操作演示",
  "intro": "正在演示：CKD装箱扫描(越南)（移动事务）",
  "outro": "演示结束。",
  "cues": [
    {"text": "在订单号栏输入 JB2026110904", "voice": "在订单号栏输入订单号",
     "at": 1.0, "duration": 3.5,
     "highlight": [0.08, 0.30, 0.45, 0.42], "label": "订单号输入框"},
    {"text": "点击确认按钮", "at": 5.0, "duration": 3.0}
  ]
}
```

| 字段 | 说明 |
|---|---|
| `text` | 字幕文字（画面上显示） |
| `voice` | 配音念的句子；缺省念 `text`；写空串 = 只上字幕不出声 |
| `at` | 起始秒；缺省就自动排：首条 0.5 秒起，逐条接上一条 |
| `duration` | 显示时长；缺省按字数估（最少 2 秒） |
| `highlight` | 高亮框，**0..1 比例坐标** `[x1,y1,x2,y2]`，相对裁剪后的画面；缺省不高亮 |
| `label` | 高亮框上方的小标签 |
| `intro` / `outro` / `introVoice` / `outroVoice` | 片头片尾文案与配音 |
| `voiceRate` | 语速 -10..10，默认 0 |

想省事：`at` / `duration` 都不写，脚本自动顺排。

## 现场数据（接 MES 库）

`site_context.py` 查 `SysPlugIn` + 元数据表 + `SysText`，产出 `site-context.json`：

字段来源分开取：标准元（`Plugin Standard.dll`）的字段在 `SysMetadataField`，查询元的条件字段在 `SysMetadataQuery`，两边都收。

```json
{
  "pluginName": "CKD装箱扫描(越南)",
  "kind": "mobile", "kindLabel": "移动事务",
  "cropMode": "mobile",
  "fields": [{"name": "ScanSN", "caption": "批号"}],
  "methods": [{"name": "CKDPacking", "caption": "CKD装箱"}],
  "openPath": "MES › TV SKD包装 › L9.KD Order › CKD装箱扫描(越南)(CKDYN) › CKD Packing YN",
  "openPathParts": ["MES › TV SKD包装 › L9.KD Order › CKD装箱扫描(越南)(CKDYN) › CKD Packing YN"],
  "intro": "正在演示：CKD装箱扫描(越南)（移动事务）"
}
```

用途：
- **裁剪**：移动事务只录左侧 1/4，其余只去顶部（`cropMode` 自动喂给录像脚本）；
- **片头文案**：没写 `intro` 时用它；
- **控件清单**：`--list-controls` 把字段/按钮的中文名做成成片末尾的一条字幕；
- **打开路径**：成片末尾有一条「打开路径：…」字幕卡。

## 打开路径（元对象必须给）

录像对象是标准元对象或查询元对象时，**必须给出完整打开路径**：从哪一级菜单进、点哪个插件、落到哪一页。

路径三段：`应用 › 用户组 › 菜单组` → `插件名(插件命令)` → `页面`（元对象走 `SysMetadata.ParentMetadataId` 父级链，页面名取 `SysText.Text2` 的界面中文；事务/移动事务走对象名）。

一个插件可能挂在多个菜单下（不同用户组），这些是**并列备选**，用 `｜` 分开，都写出来。

查不到任何一段就写 **`无`**，并在 `openPathNote` 里说明缺哪段。**不要猜路径。**

交付录像时，把 `openPath` 原文报给用户；元对象给不出路径就明确说「无」。

单独跑：

```bash
.venv/Scripts/python.exe -I .claude/skills/mes-video/scripts/site_context.py \
  --env jiban-mes-prod --plugin CKDYN --out var/video/run1/site-context.json
```

## 产物

`<out>/` 下：`recording.mp4`、`poster.png`、`video-result.json`（状态/窗口/尺寸/时长）、
`record.log`、`.ready`（首帧抓到后写）、`site-context.json`（有现场数据时）、
`frames/f%06d.jpg`（默认编码后删）。
增强后另出：`recording-narrated.mp4`、`narration.ass`、`narration.srt`、`narration.wav`、
`narration-result.json`、`step-timeline.json`。原始 `recording.mp4` 不覆盖。

## 参数

`orbit_drive.py`：`env [--json]`、`find`、`search TEXT [--apply] [--no-enter]`、
`filter TEXT [--apply]`、`click TEXT [--apply]`、`preview TEXT [--apply]`、
`open TEXT [--apply]`（= ALT+Q → 开 PLUG → 过滤 → 插件预览）。
每个 apply 子命令都接受 `--foreground`（前台备用，会切屏）。`preview/open` 另有
`--button`（默认 插件预览）、`--entry`（默认 PLUG）、`--page`（默认 插件管理）。

`mes_video.py record/all`：`--seconds` 录多久、`--fps` 帧率、`--max-width` 最宽、
`--crop auto|off|top|mobile|JSON`、`--window-re` 窗口正则、`--out-dir` 输出目录。

`video_capture.py record` 另有：`--hwnd` 直接指定句柄、`--found-index` 命中第几个、
`--keep-frames` 保留帧目录、`--stop-file` 写文件触发优雅收尾、`--start-file` 等信号再开录、
`--narrate-script` 录完自动配音字幕、`--site-context` 现场数据。

`video_narrate.py`：`--video-dir` 录像目录、`--run` run 目录、`--script` 解说稿、
`--no-voice` / `--no-subtitles` / `--no-highlight`、`--list-controls`、`--trim auto|off|秒数`。

## 坑

- **驱动的 DPI**：`orbit_drive.py` 必须 DPI-aware。unaware 时 `GetWindowRect` 给逻辑坐标、
  `SetCursorPos` 收物理坐标，200% 缩放下点击整体偏到窗口外（实测踩过）。
- **命令列表随模式变**：MODELING 模式只有 59 条建模命令（APPL/META/PLUG…），没有事务类。
  在 MODELING 下搜 `ABKS` 之类的静态事务命令查不到，属正常。
- **UIA 枚举 vs 视觉**（仅 `--foreground` 备用路径）：UIA 读到的是底层全量几十项，
  下拉窗体只画过滤后的那几行。点选只认第一条数据行，不要按 UIA 索引换算行号。
- **查找框不吃 ValuePattern**：列表左下角的过滤框是 WinForms combo 内嵌 Edit，
  `ValuePattern` 报「不支持的模式」，`GetWindowText` 也读回空——判断成败只能看列表。
  后台输入用逐字符 `WM_CHAR`：退格 10 次清空 → 逐字符 → `WM_CHAR 0x0D`。
- **控件尺寸随 DPI 变**：同一个查找框在 150% / 200% 缩放下分别是 175x31 / 280x50，
  尺寸判据要给足范围，别按某一次的实测值写死。
- **按钮是自绘 Window**：OrBit 按钮类名是 `WindowsForms10.Window.*` 不是 BUTTON，
  但 `GetWindowText` 返回中文文字，按文字定位比纯坐标稳。
- **切页是异步的**：回车后标题会先闪成 `[MODELING]` 再落到目标页，
  所以判断"成功"要等标题里的命令/页名等于目标，不能只看"标题变了"。
- **刚切页控件还没建好**：查找框定位要重试（脚本里 12 次 × 0.3 秒）。
- **客户端最小化时**：窗口 rect 会变成 -40000 这类，控件全定位不到。
  `build_env` 用 `SW_SHOWNOACTIVATE` 还原，位置回来但不抢前台。
- **ALT+Q 有两个条件**：① WinForms 快捷键走 `GetKeyState` 读修饰键，必须
  `AttachThreadInput` + `SetKeyboardState` 把 Alt 置为按下；
  ② 发完要等约 0.8 秒再还原键盘状态，还原太早客户端还没处理完，等于没发。
  还原不能省，否则 Alt 卡住，后续输入全带 Alt。
- **UIA SetValue 会给值补空格**：OrBit 的自动完成会返回 `'PLUG '`，
  比较时按 `strip()`，不然误判失败、退回无效的 `WM_CHAR` 路径。
- **窗口正则**：默认 `OrBit Browser.*`。MES 客户端窗口标题变了就先 `probe` 看匹配结果，再传 `--hwnd`。
- **DPI**：抓帧线程必须 `DPI_AWARENESS_CONTEXT_UNAWARE`，否则画面只出左上 1/4、其余全黑（代码已处理，别改）。
- **遮挡**：用 `PrintWindow` 而不是屏幕抓取，别改成 gdigrab —— 屏幕抓取会把别的窗口录进去。
- **配音比字幕长**：TTS 实际时长会把后面的字幕往后推（`narration-result.json` 里 `shiftedCues` 记条数）。
- **时长**：默认最长 600 秒；体积大就降 `fps` 或 `maxWidth`。
- **退出码**：0=PASS；1=FAIL/SKIP（看 `video-result.json` 的 `status` 和 `notes`）；2=用法错。

## 配置

`skill.config.json`（同目录）：`runsDir` 落点（默认 `var/video`）、`video.fps` /
`maxSeconds` / `maxWidth` / `keepFrames` / `crop` / `windowPattern`、`video.narrate.*`。
改这里，不改脚本。
