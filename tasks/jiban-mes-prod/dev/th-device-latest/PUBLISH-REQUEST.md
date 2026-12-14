# SQL 发布请求：基板温湿度「按 SN 列表一次取每台最新一条」

> 状态：**已发布**（2026-12-14 17:37，编号 `6c7b0f9f894d4c4794987028a4d9e087`，状态 `released`）。

## 环境与范围

- 目标环境：`jiban-mes-prod`（OrBitXIZC @ 172.16.9.111）
- 执行顺序：`deploy/01-WebAPI_THDeviceLatest.shell.sql` → `deploy/02-WebAPI_THDeviceLatest.sql`
- 发布包总影响：存储过程 新增 1 个（空壳 + ALTER）

## 文件与类别

| 顺序 | 文件 | 类别 | 作用 |
|---|---|---|---|
| 1 | `tasks/jiban-mes-prod/dev/th-device-latest/deploy/01-WebAPI_THDeviceLatest.shell.sql` | 存储过程-新增 | 只建空壳（已存在跳过），列形状与正式定义一致 |
| 2 | `tasks/jiban-mes-prod/dev/th-device-latest/deploy/02-WebAPI_THDeviceLatest.sql` | 存储过程-新增 | 正式定义：按逗号分隔的 SN 清单，每台取最新一条 |

## expected_result（逐文件）

### 01-WebAPI_THDeviceLatest.shell.sql

- 执行后 `dbo.WebAPI_THDeviceLatest` 存在（原先不存在），返回 6 列空结果集：SN / temperature / humidity / StdTemperature / StdHumidity / RecordDate；
- 重复执行：已存在则跳过，不覆盖任何定义；
- 预期影响行数：0。

### 02-WebAPI_THDeviceLatest.sql

- 执行后 `dbo.WebAPI_THDeviceLatest @SNs` 对清单内每个 SN 各返回最新一条（按 `RecordDate` 倒序取 TOP 1，走 `IX_DeviceRealTimeData_SN_Date (sn, RecordDate)` seek）；清单为空或全无数据时返回零行但列齐全；
- 跨库约束：只出一个结果集、任何路径不提前 `RETURN`、用表变量、无动态 SQL；
- 异常：TRY/CATCH 写 `dbo.SqlProcedureIssueLog` 后 `RETURN -1`；
- 预期影响行数：0（只改定义）。

## 发布回执与现网复核（2026-12-14）

| 项 | 值 |
|---|---|
| 发布编号 | `6c7b0f9f894d4c4794987028a4d9e087` |
| 目标环境 | `jiban-mes-prod` |
| 状态 | `released`（`get_publish_result` 复核一致） |
| 类别 | 存储过程-新增（空壳）+ 存储过程-修改（ALTER） |
| 语法验证 | 两个发布件在 `jiban-mes-test` 全部 Parse passed |
| 过程 create / modify | `2026-12-14 17:37:16.613` / `17:37:16.827` |
| 基板本机实跑 | 13 个 SN 返回 13 行，0.013 秒，6 列齐全；空清单 0 行、列齐全 |
| 总装经链接服务器实跑 | `OPENQUERY` 调本过程 3 次：13 行，0.029 / 0.006 / 0.010 秒（只读脚本，AIAssistant 账号） |

影响行数：回执不返回行数；新建 / 改定义均为 0 行。

| 文件 | sha256 |
|---|---|
| `deploy/01-WebAPI_THDeviceLatest.shell.sql` | `60a04afb10136238791e57bcf529292dfc59d15a24cc5de4de5de6e75424d9a0` |
| `deploy/02-WebAPI_THDeviceLatest.sql` | `1e20ef7aa25d04e0bc45bcdfd567bd1d33bca10f71702c2cd2062846c450abfa` |

## 回滚

- 回滚文件（放 `evidence`）：`rollback/02-WebAPI_THDeviceLatest.rollback.sql`（删除过程，语句默认注释，人工执行）
- 回滚顺序：**先回滚总装侧 `WebAPI_THKanbanFlash`，再删本过程**（总装侧依赖它）

## 证据（evidence）

- [x] 目标表结构：`dbo.TemperatureDeviceData` 28 列，`sn` 为 `varchar(50)`，`RecordDate` 为 `datetime`；索引 `IX_DeviceRealTimeData_SN_Date (sn, RecordDate)` 唯一（describe）
- [x] 实测（2026-12-14，只读）：二层 13 个 SN 在本库本地各取最新一条，3 次执行合计 1 ms
- [x] 现网无同名过程（sys.objects 按 `Temperature%` / `Kanban%` / `WebAPI_TH%` 查过，未见）
- [x] 语法验证：`jiban-mes-test` 上 `validate_sql_parse`（PARSEONLY）Parse passed
- [x] 文件哈希：见「发布回执」

## 自检

- [x] 每个文件只有一个类别
- [x] `paths` 只有执行文件，回滚在 `evidence`
- [x] 空壳 + ALTER，不覆盖已有定义
- [x] `procedures` 与改过的过程一致：`["dbo.WebAPI_THDeviceLatest"]`
- [x] 用户已明确要求上线（2026-12-14：「先发布基板吧」）

## publish_sql 调用参数（管理员开发档执行）

```text
publish_sql(
  source="jiban-mes-prod",
  paths=[
    "tasks/jiban-mes-prod/dev/th-device-latest/deploy/01-WebAPI_THDeviceLatest.shell.sql",
    "tasks/jiban-mes-prod/dev/th-device-latest/deploy/02-WebAPI_THDeviceLatest.sql"
  ],
  expected_result="<上面「expected_result（逐文件）」两段原文>",
  procedures=["dbo.WebAPI_THDeviceLatest"],
  evidence=[
    "tasks/jiban-mes-prod/dev/th-device-latest/rollback/02-WebAPI_THDeviceLatest.rollback.sql"
  ]
)
```

## 发布后核对（待做）

1. `SELECT modify_date FROM sys.objects WHERE name='WebAPI_THDeviceLatest'` 晚于发布时刻。
2. 基板本机跑一次 `EXEC dbo.WebAPI_THDeviceLatest @SNs=N'<13 个 SN>'` 返回 13 行、每台一条。
3. 总装侧发布看板过程后，看板二层各房间温度湿度与发布前一致。

## 待确认 / 未完成

1. 总装账号经链接服务器 `[172.16.9.111]` 在基板库上能否执行过程 —— 只读查不到，需管理员档确认。
2. 基板正式库能否建过程（账号权限）—— 同上。
3. 语法验证、文件哈希未做。
