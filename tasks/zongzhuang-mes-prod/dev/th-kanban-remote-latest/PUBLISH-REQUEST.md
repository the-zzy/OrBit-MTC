# SQL 发布请求：总装 3D 温湿度看板二层「最新一条」合并成一次远端过程调用

> 状态：**已发布**（2026-12-14 17:38，编号 `a0c6d87c0d374064ba39824893886c07`，状态 `released`）。基板侧 `dbo.WebAPI_THDeviceLatest` 已于 17:37 先发布。

## 环境与范围

- 目标环境：`zongzhuang-mes-prod`（OrBitXIZC @ 172.16.8.31）
- 执行顺序：`deploy/01-WebAPI_THKanbanFlash.remote-latest.sql`
- 发布包总影响：存储过程 修改 1 个
- **前置依赖**：基板正式库 `dbo.WebAPI_THDeviceLatest` 必须已发布（`tasks/jiban-mes-prod/dev/th-device-latest/`）；回滚顺序相反

## 文件与类别

| 顺序 | 文件 | 类别 | 作用 |
|---|---|---|---|
| 1 | `tasks/zongzhuang-mes-prod/dev/th-kanban-remote-latest/deploy/01-WebAPI_THKanbanFlash.remote-latest.sql` | 存储过程-修改 | 新增 2.1 段一次 `OPENQUERY` 调基板侧过程取回二层全部最新一条；L 的 JB 分支改读 `@JbLatest` |

## expected_result（逐文件）

### 01-WebAPI_THKanbanFlash.remote-latest.sql

- 执行后 `dbo.WebAPI_THKanbanFlash` 二层（基板侧）房间的最新一条由「每间房一次跨实例请求（13 次）」改为「一次 `OPENQUERY` 调 `OrBitXIZC.dbo.WebAPI_THDeviceLatest`」；
- 保留的参数、结果列、返回码：四参数签名（`@OrBitUserName` / `@ResourceName` / `@UserParameter` / `@UserData`）+ `@OfflineMin` / `@Chunked` 不变；返回仍是一列 `value`（普通 / 分块两种形态）；房间台账、月明细、当天曲线、当月按日、前端骨架、状态判定**一行不动**；
- 看板各房间显示值与发布前一致；单次调用的跨实例请求数由约 14 次（台账 1 + 最新 13）降为约 3 次（台账 1 + 最新 1 + 月明细 1）；
- 预期影响行数：0（只改定义）。

## 发布回执与现网复核（2026-12-14）

| 项 | 值 |
|---|---|
| 发布编号 | `a0c6d87c0d374064ba39824893886c07` |
| 目标环境 | `zongzhuang-mes-prod` |
| 状态 | `released`（`get_publish_result` 复核一致） |
| 类别 | 存储过程-修改 1 个 |
| 语法验证 | `zongzhuang-mes-test` 上 Parse passed |
| `WebAPI_THKanbanFlash` modify_date | `2026-12-14 17:38:48.093`（发布前 09:41:49） |
| 发布件 sha256 | `e68c93b46fc6ec2d5e986bd40492a9c412cff76bcffbf5954ec806caf87ba95f` |
| 发布后实跑（只读脚本） | 3 次：3.455 / 3.292 / 2.508 秒；1 行 `value`，36,427 字符 |
| 返回串抽查 | 电子仓 / 综合仓 / IC仓 / 基板IQC / 1号楼3楼A4仓库 / 光学模组仓1 均命中，无 `ServerMessage` |
| 2.1 段单独实测 | `OPENQUERY` 取二层 13 台：13 行，0.029 / 0.006 / 0.010 秒（发布前 13 次远程 seek 26～357 ms） |

影响行数：回执不返回行数；改定义为 0 行。

**与初稿的差异（发布前修正）**：初稿把 SN 列表直接拼在 `OPENQUERY(...)` 第二个参数里（`N'...' + @JbSNs + N'...'`），SQL Server 不允许（报错 102）。PARSEONLY 查不出，发布前用只读脚本实跑才发现。已改为先把整条 SELECT 拼成 `@JbSql` 再 `EXEC sys.sp_executesql`，并加了一层 TRY/CATCH：远端过程不可用时退回原来的逐间房跨实例取数，看板不会空白。

**实跑耗时说明**：发布后整段过程单次 2.5～3.5 秒，其中二层最新一条已降到 10 ms 级；其余耗时的构成没有拆解（月明细与拼串部分），**待排查**。

## 第二件：当天曲线抽样改常量（2026-12-14，未发布）

- 文件：`deploy/02-WebAPI_THKanbanFlash.today-curve.sql`（存储过程-修改），sha256 `7f55d708e5c19857c8f4651d2bb3b42dbbf9e557740809b4db6b8ea478148ad6`
- 回滚：`rollback/02-WebAPI_THKanbanFlash.today-curve.rollback.sql`（= 17:38 已发布的版本）
- 语法验证：`zongzhuang-mes-test` 上 Parse passed
- expected_result：执行后 `dbo.WebAPI_THKanbanFlash` 的当天曲线抽样里 1..24 的来源由 `SELECT TOP 24 … FROM sys.all_objects` 换成 24 行常量 `VALUES`，其余逻辑一字不动；返回列、参数、分块输出、各房间显示值与发布前一致；预期影响行数 0。
- 证据：计划缓存逐语句统计 —— `INSERT INTO @Today` 平均 2346 ms、每次约 315 万次逻辑读，占整段约 85%；只读实测同一份数据（7888 行）两种写法各 408 行、双向差集 0，净耗时 2.8～3.1 秒 → 0.01～0.4 秒。
- `publish_sql` 调用：`source="zongzhuang-mes-prod"`，`paths=["tasks/zongzhuang-mes-prod/dev/th-kanban-remote-latest/deploy/02-WebAPI_THKanbanFlash.today-curve.sql"]`，`procedures=["dbo.WebAPI_THKanbanFlash"]`，`evidence=["tasks/zongzhuang-mes-prod/dev/th-kanban-remote-latest/rollback/02-WebAPI_THKanbanFlash.today-curve.rollback.sql"]`。
- 状态：**已发布**（2026-12-14 17:45，编号 `45e66e1324ac4f95a50bcf28ce32bcd5`，状态 `released`）
- 现网复核：`WebAPI_THKanbanFlash` modify_date `2026-12-14 17:45:56.613`（发布前 17:38:48）；实跑 4 次 0.801 / 0.476 / 0.488 / 0.472 秒（发布前 2.5～3.5 秒），1 行 `value` 36,430 字符，6 个关键房间名全命中，无 `ServerMessage`
- 影响行数：回执不返回行数；改定义为 0 行
- 客户端/页面验收：待用户刷新确认

## 回滚

- 回滚文件（放 `evidence`）：`rollback/01-WebAPI_THKanbanFlash.remote-latest.rollback.sql`（= 2026-12-14 17:11 从总装正式库拉取的现网原文改 `ALTER`）
- 回滚顺序：**先回滚本过程，再删基板侧 `dbo.WebAPI_THDeviceLatest`**

## 证据（evidence）

- [x] 旧定义：2026-12-14 17:11 `procedure_pull`，库里修改时间 2026-12-14 09:41:49.333，sha256 `94e8a33f4b22896a037b3442e7e916a968605bbe1a20221d246e3522a779cc0c`
- [x] 实测（2026-12-14，只读，服务端耗时）：
  - 13 次远程 seek 一条语句：5 次合计 575 ms，平均 115 ms，最快 26 ms，最慢 357 ms（冷连接）
  - 同样 13 次 seek 在基板本地执行：3 次合计 1 ms
  - 对照「1 次远程聚合请求」：平均 158 ms（远端要扫整段索引，不能代替远端过程）
  - 本地月明细窗口计算（2.1 万行）：2 次合计 82 ms
- [x] 用户口径：看板 10 分钟一刷、多人使用 ⇒ 每次刷新都是冷连接；月明细不动；看板只考虑读库
- [x] 语法验证：`zongzhuang-mes-test` 上 `validate_sql_parse`（PARSEONLY）通过
- [x] 文件哈希：发布件 `e68c93b46fc6ec2d5e986bd40492a9c412cff76bcffbf5954ec806caf87ba95f`
- [ ] 测试库真编译：未做（需授权在测试库执行）
- [x] 文件哈希：见上
- [x] 语法验证、哈希已完成；**未发布**：依赖基板侧 `dbo.WebAPI_THDeviceLatest`，用户本轮只授权总装正式环境

## 自检

- [x] 每个文件只有一个类别
- [x] `paths` 只有执行文件，回滚在 `evidence`
- [x] `procedures` 与改过的过程一致：`["dbo.WebAPI_THKanbanFlash"]`
- [x] 过程名不变，图位 `EchartScript` 不用改
- [ ] 用户已明确要求上线 —— **未取得**

## publish_sql 调用参数（管理员开发档执行）

```text
publish_sql(
  source="zongzhuang-mes-prod",
  paths=[
    "tasks/zongzhuang-mes-prod/dev/th-kanban-remote-latest/deploy/01-WebAPI_THKanbanFlash.remote-latest.sql"
  ],
  expected_result="<上面「expected_result（逐文件）」原文>",
  procedures=["dbo.WebAPI_THKanbanFlash"],
  evidence=[
    "tasks/zongzhuang-mes-prod/dev/th-kanban-remote-latest/rollback/01-WebAPI_THKanbanFlash.remote-latest.rollback.sql"
  ]
)
```

## 发布后核对（待做）

1. `SELECT modify_date FROM sys.objects WHERE name='WebAPI_THKanbanFlash'` 晚于发布时刻。
2. 看板二层 13 个房间的温度、湿度、标准值与发布前逐格一致（截图比对）。
3. 计划缓存里 `WebAPI_THKanbanFlash` 单次执行的跨实例请求只剩台账与月明细两处。
4. 多人同时打开看板时刷新无报错。

## 待确认 / 未完成

1. 远端执行权限（见基板侧请求单）。
2. 语法验证、真编译、文件哈希未做。
3. `library/zongzhuang/_procedures/WebAPI_THKanbanFlash.sql` 已同步成 2026-12-14 09:41 现网版本并叠加本次改动（未发布）；`index.json` 条目未刷新。
