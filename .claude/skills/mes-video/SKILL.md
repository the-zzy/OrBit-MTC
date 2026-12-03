---
name: mes-video
description: 后台操作 OrBit Browser，生成标准元对象测试执行器并用有序 JSON 驱动用例；也用于 MES 功能测试、协助录入及 Excel、截图和带配音、字幕、控件高亮的 MP4 证据交付。录制工具只读取窗口。
---

# mes-video

解压版安装、环境配置和自检见 [安装与交接](references/installation.md)。项目内运行可继续使用项目虚拟环境和 `db/catalog`。

后台把 OrBit 客户端窗口录成 MP4，配中文配音、字幕和控件高亮，当操作证据用。

**来源**：从 wxbot（`e:\wecom-aibot`）的 `zhuo-e2e-test` 技能里抽出的视频部分。
上游那套依赖 e2e 流水线产物；本仓库没有那条流水线，这里改成**自己写解说稿 + 从 MES 元数据取现场数据**就能出成片。

## 硬约束

1. **录像只读**：抓帧只调 `PrintWindow`，不切前台、不抢焦点、不动鼠标、不按键。
2. **驱动在后台跑**：`orbit_drive.py` 默认使用窗口消息，不主动置前或移动真实鼠标。客户端预览弹窗和页面重绘仍可能改变焦点或产生闪动。
   `--foreground` 是会主动置前的备用路径。
3. 录像和现场取数脚本只读，现场取数限 `SysPlugIn`、元数据表和 `SysText`。测试中的造数、业务提交和回撤按已授权测试范围执行，不使用录像脚本改库、改 MES 配置或凭据。
4. 代码里不写机器级绝对路径：窗口靠正则/hwnd，输出目录由调用方给。

## 驱动客户端（orbit_drive.py）

### 操作前判断用例是否可行

先确认功能用途、当前测试环境的页面和真实触发方式。复用已经核实的 survey、元数据、过程定义或测试记录，按对象类型参考对应的 ops 梳理技能。对照前置条件、实际输入、预期反馈和写入范围，确认测试例与当前配置一致后再操作。若不了解具体页面操作，立即询问用户，同时继续独立的只读核对。

成功用例要有可用的测试数据，并能从客户端验证结果。已知会改数据时，先确认测试记录、关联影响和清理方式。如果有效样本或清理路径缺失，可先做逻辑明确的拒绝用例，并注明成功路径的实际状态。预期失败应核对具体提示和本次输入，避免记录到上一次的结果。

### 测试结论的证据

- **先核对目标和预期**。绑定客户端状态栏确认的环境、插件和目标页签；用目标库的已部署过程、配置和样本确定日期边界、按钮分支及预期结果。对象定义、正式库过程、交接文档和另一会话的结论可用于选样本，实测状态以本次目标环境的观察为准。版本或配置不一致时，写明具体差异和受影响的路径。
- **按实际观察报告**。执行器生成、单元测试通过、窗口打开、字段回读、按钮调用、当前反馈和最终业务结果各有独立证据。退出码、`[OK]`、控件存在和预期提示仅能证明对应步骤。记录本次环境、实际入参、最后一个确认步骤、原始反馈或业务回读。证据不足时写「待核验」；客户端拒绝、目标环境不符或对象未加载时写明阻塞点。
- **查询要确认本次刷新**。提交前回读条件，提交后确认结果对应本次操作。命中用例核对已知业务键及必要结果列；空结果用例确认结果区有效且已刷新。存在报错、超时、页面未加载或上次结果残留时，保留实际状态。界面可见行数和首列值按其原义报告，只有另有证据时才称为总行数或唯一键。
- **写操作按唯一测试键核对**。保存、撤回、删除、锁定与解锁，使用独立列表重查或同一目标库的只读回查确认最终状态。报告界面拒绝与业务结果时分别引用各自的证据；仅取消了草稿时写「取消未保存编辑」。提交结果不明先查状态，再决定是否重发。

开发完成验收时，以目标环境已部署的过程为准，为每个可达 `RETURN` 建用例。同一出口之前产生不同业务结果的分支也分别测试，例如同一个成功出口可能返回核对通过或核对不通过。记录触发条件、预期提示、回填字段、写入或回滚断言、实测证据和状态。客户端触发不到的命令、异常回滚和时钟条件使用隔离的过程级用例。确认不可达的出口写明依据，待数据或环境的用例保留为待测。

### 批量测试与证据

1. **开录前备齐**。读取目标测试库已部署的主过程及相关被调过程。把每个 `RETURN` 登记到 Excel，核实触发条件与覆盖方式，再编写可执行用例。提前核对客户端必填、自动触发及字段回填，逐条备齐录入值、预期结果、截图位置和报告空位。用户要求整批一镜录完时，先解决未就绪用例的前置条件；需要缩小批次时说明剩余范围。
2. **数据按任务准备**。协助录入已有数据时，只校验本次输入是否合法。测试逻辑可用合成数据，过程级用例优先用临时表或隔离环境运行实际过程。需要从客户端写入时，提交前保存原值及按本次记录主键限定的回撤 SQL，同时确认批次移动、工序事件及外部调用范围。过程级通过不计为客户端通过。
3. **复用当前页**。先确认测试环境和当前页。已在目标页就直接使用；已在插件管理就从当前页预览；空白工作区跳过 `Alt+Q`。后台执行后若标题等待超时，先读真实窗口、弹窗和目标控件再判断，避免重复点击和切页。若用户报告闪动，立即暂停窗口驱动。
4. **一次录制，连续执行**。录制就绪后再输入，按页面自上而下、同一行自左而右处理字段，只读字段核对回填。用户要求快测时，按复杂度安排每条 3–10 秒，观察到本次新增反馈立即保存证据。超时或结果不明时记下最后一步，避免重发提交；后续独立用例在重新确认页面状态后可继续。录制期间不临时查样本或生成报告。
5. **核验后一次回写**。以本次新增消息、字段回填和实际数据变化判定结果。检查录像的帧进度和关键画面，编码成功只证明生成了文件。如果关键提示缺帧，可在页面还保留反馈时只读补拍，并在 Excel 中标明补拍与缺失的视频证据。把每条执行用例的结果截图嵌入 Excel，提供点击跳转原尺寸图，记录可核验的视频时码。结构检查和 Excel 客户端实点验证分别记录。

测试环境的一键冒烟测试入口是 `orbit_smoke.py`。省略用例时只列出窗口和已识别的环境。

```powershell
.venv/Scripts/python.exe -I .claude/skills/mes-video/scripts/orbit_smoke.py all --env jiban-mes-test
```

`all` 依次运行 PCNF、WKCT、PCNQR、DSSS，也可以传入单个命令。每个用例执行
Alt+Q → PLUG → 左下角输入命令并回车 → 精确匹配数据项 → 插件预览 → 核对预览命令并点击「执行」。
只有观察到目标插件页面才通过。匹配不到唯一测试窗口或任一步骤失败时停止。

### 标准元对象执行器 V1.1

用户要求为已拉取的标准元对象生成可复用测试程序时，使用 `scripts/generate_object_runner.py` 读取 `object.json`。通过 `--controls`、`--smoke-steps` 和 `--param-key` 把控件映射、操作流程和英文入参键嵌入功能专用执行器。调用者使用一次 `--params-file` 调用传入业务字段值。生成、采集和运行命令见 [JSON 执行器用法](examples/json-flow.md)。

一个功能生成一次入口。已映射的字段和已支持的动作，后续通过 JSON 调整参数值、录入顺序和步骤组合。新字段补控件映射，新类型注册处理器。优先复用公共执行器。

首次接入时在目标测试客户端采集实际控件。重开页面后重新定位控件，字段优先使用稳定属性或标签锚点。旧版竖向工具栏可使用经过实机核验的 MSAA 按钮顺序。保存后按测试键回读列表与关键字段，再报告业务测试结果。

V1.1 支持元对象按钮、输入框写入回读、值列表、布尔状态及保存后表单字段校验。同一用例复用一个 PowerShell UIA 进程。`ENTE` 已验证重开后复用映射，`SITE` 已验证值列表和布尔字段，`PROF` 已验证英文 JSON 入参驱动完整表单。PROF 新增执行器已走到保存，客户端返回「不允许新建！」，业务保存尚未验证。

### 移动事务验收

PC 通道的移动事务可用 `scripts/generate_object_runner.py` 生成测试入口。多页签插件用 `--mobile-object` 指定对象名称或 ID，默认使用对象显示名定位页签，必要时用 `--tab` 指定实机标题。采集、编写和运行用例见 [移动事务执行器](examples/json-flow.md#移动事务执行器)。

基板候选和实测进度见 [基板 MES 测试 AI 交接](../../../tasks/jiban-mes-test/ops/automation-training/测试AI交接.md)。例如 `CAPA` 在库中已有对象和测试样本，旧测试客户端却显示 `MobileObject is not existed`。重测前先确认目标页签、实际字段和按钮已加载。

1. 先按 `ops-mobile-txn-survey` 核对目标环境的页面顺序、输入字段、值列表和方法。特别检查方法是按钮触发、输入回车联动，还是进入页签自动触发，并从过程确认可能的写入和跨库动作。
2. 在 PLUG 中核对查找框的实际文字，再核对选中行和预览参数。列表搜索可能按多个列做包含匹配，即使目标命令只有一条精确匹配，也可能默认选中另一行。
3. 切换页签后以该页独有的字段、按钮或结果区确认已加载。录入先回读实际值，提交后再核对新增的反馈或回填字段。控件设值成功只说明文本接口接受了值，不能证明移动事务已读取该值。
4. 已知会写入的用例使用明确的测试工单、机台或批号。无写入用例可用过程明确拒绝的输入，预期提示按实际反馈核验。超时、页面切换、人工改值或异常弹窗时，先记下最后一步及结果，再重新核验窗口、页签和字段；提交结果未确认时不重发。
5. 默认后台。前台备用路径与用户共享键盘和焦点，后台 Alt+Q 也会暂时关联键盘队列。遇到争用先暂停，恢复前重新定位控件并读取输入值。

PC 端移动事务的反馈可能出现在底部消息区。原生只读编辑控件可尝试用 `WM_GETTEXT` 读取，提交前后比较新增消息，避免把状态栏里的插件搜索提示当成事务执行结果。实机样例 `SMTK` 有「（新）SMT套料检查」和「（新）SMT套料核对撤销」两页。空工单触发「异常清单」返回「工单 [] 无效，请检查!」，触发「撤销核对」返回「请先输入工单号!」。带有效工单的核对、放行或撤销应按各自的写入范围另设测试数据。

### 查询元对象验收

按 `ops-query-metadata-survey` 核对查询按钮、参数映射、日期边界和结果列。至少分别实测条件校验、带条件但无匹配、有匹配三种情况。提交前确认输入控件实际值。提交后以当前结果页签的行数、表头和样本值断言，保留表头的零行结果是一种成功结果。样本优先选已知的测试记录，并核对业务关键列。多条件、排序、状态过滤及日期边界按过程逻辑单列用例。

### 静态事务验收

按 `ops-static-txn-survey` 核对插件内的目标页签、对象脚本、扫码回车联动和按钮方法。主窗口显示插件命令后，还要用目标页签独有的字段和按钮确认当前对象。先测试可重置的界面动作及校验分支。提交扫码前回读工单、线体、面别、操作员和条码中适用的字段。提交后分别断言反馈、字段的清空或保留以及业务记录和重复提交结果。按钮和扫码即使调用同一过程，也要按实际方法名分别覆盖。

`WKCT-read` 是工作中心的只读功能用例。它验证当前页面的列表列、工作中心记录、详情字段和明细页签。
已在 WKCT 时直接检查，否则先按插件管理流程进入 WKCT。
新增、复制、修改、撤回、删除和对象动作按 [标准元对象功能测试模板](examples/standard-metadata-test-template.md) 设计用例。

```powershell
.venv/Scripts/python.exe -I .claude/skills/mes-video/scripts/orbit_smoke.py WKCT-read --env jiban-mes-test
```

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

**全部默认后台**。驱动不主动置前或移动真实鼠标，客户端打开弹窗时仍可能切换焦点：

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
  --env jiban-mes-test --plugin CKDYN --script var/notes.json --seconds 30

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
