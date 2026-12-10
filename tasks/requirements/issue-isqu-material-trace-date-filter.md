---
title: ISQU 物料追溯查询增加开始/结束时间条件并优化查询速度
status: 已完成（2026-12-09 正式库上线）
type: 无 OA 异常问题
library: jiban-mes-prod
link: tasks/jiban-mes-prod/dev/isqu-material-trace-date-range/README.md
recorded: 2026-12-09
---

# ISQU 物料追溯查询增加开始/结束时间条件并优化查询速度

| 项目 | 记录 |
|---|---|
| 来源 | 用户需求，无 OA |
| 功能 | 物料追溯查询（查询元对象，插件命令 `ISQU`） |
| 库 | 深圳基板 MES 正式 `jiban-mes-prod`（`172.16.9.111` / `OrBitXIZC`） |
| 元对象 | `MTD1000000KT` / `AssyIssueQuery` |
| 涉及元字段组 | `MFG1000000N0`（AssyIssueQuery Default2 Group，界面「物料追溯反查」区） |
| 涉及过程 | `dbo.MaterialAssIssueQuerydoMethod` |
| 涉及按钮 | `MaterialAssIssueQuery`（物料反查产品）、`MaterialBackDetailQuery`（物料追溯查询） |

## 需求

在物料追溯查询的查询条件里增加「开始时间 / 结束时间」，按结果的「创建时间」列过滤。
现场同时反馈查询很慢。

## 现状与口径澄清

- 界面「产品名称」对应的库内字段是 `Product.prdname` / `ProductRoot.ProductName`（当前料号），
  **不是** `MOLotOnRecord.LotSN`（批号，形态 `RAKTHD0000...`）。把 `30121005004` 当主批号传会返回 0 行。
- 结果集首列「创建时间」= `MOLotOnRecord.CreateDate`，时间过滤以此为准。
- 大表规模：`MOLotOnRecord` 4791 万行 / 3.8 GB，`WW_RMInventory` 5207 万行 / 3.6 GB。

## 改动一：V4 加开始/结束时间条件

发布编号 `bf6b993f56c84f61b6fbab0b1d7b2c07`。

- `SysMetadataQuery` 新增两行查询条件：`StartDate`（seq 07）、`EndDate`（seq 08），`DataType='D'`。
  界面标题复用 `[Public Text]` 已有翻译（开始日期 / 结束日期），未新增 SysText 行。
- `SysMetadataMethod` 的 `SMM1000000BW`、`SMM1000002DP` 两条记录的 `MainViewParameter`
  末尾追加 `StartDate,EndDate`。
- 过程新增入参 `@StartDate`、`@EndDate`（追加在参数列表末尾，原参数签名不变），
  内部 `TRY_CONVERT` 成 DATETIME，开始取当天 00:00:00、结束取当天 23:59:59，
  按 `MOLotOnRecord.CreateDate` 过滤。不填时间时行为与改动前完全一致。
- 补 TRY/CATCH，异常写 `dbo.SqlProcedureIssueLog`（表不存在则跳过），返回值约定不变。

## 改动二：V5 性能优化

发布编号 `d20edbb057b64e1e8fa8aa67599b1922`。

V4 上线后实测：时间过滤虽生效（能筛掉行），但耗时只从 134 s 降到 95 s —— 行数从 8.6 万降到 343，
时间几乎没省。根因是现有 WHERE 全部写成 `(列 = @参数 OR @参数 = '')` 的短路形式，**不可 SARG**，
优化器只能对两张大表做全表扫描；V4 新增的时间条件沿用了同样写法，同样走不了
`IX_MOLotOnRecord_CreateDate`。这是 V1/V3 就有的老问题，不是 V4 引入的。

V5 改为：

- WHERE 条件改为**动态 SQL 拼接**（参数非空才进 WHERE），`HitLots` CTE 内同步改；
- 参数用 `sp_executesql` 具名传递，不内联值；
- 两段动态 SQL 加 `OPTION (RECOMPILE)`，分支二保留 `MAXRECURSION 100`；
- 参数签名、返回值、结果集列名列序、V3 拆分链递归（Chain / ReelMap / ExtMap）、
  V1 的 IC 标签 / 一级拆分兜底分支，全部未动；过滤口径等价（某参数为空时该条件不生效）。

## 性能实测（正式库，产品 30121005004）

| 场景 | 耗时 | 逻辑读 | 行数 |
|---|---|---|---|
| V4 优化前，12-01~12-09 | 94.8 s | 509 万 | 343 |
| V5，12-01~12-09（有结束日期） | 6.2 s | 8.3 万 | 343 |
| V5，11-01 起（结束日期留空） | 32.6 s | 8.3 万 | 1 746 |

逻辑读从 509 万降到 8.3 万 → 索引生效，没有大表全扫。跨月且不填结束日期时命中 1 746 行上料记录，
耗时随结果规模近似线性放大，客户端实测 33 秒，用户已确认可接受。

## 验证与关闭

| 验证项 | 结果 |
|---|---|
| 语法 | `scripts/validate_sql_parse.ps1` 在 `jiban-mes-test` 上 Parse passed |
| 元数据 | 现网 `SysMetadataQuery` 组 `MFG1000000N0` 有 `StartDate`/`EndDate` 两行；两方法 `MainViewParameter` 均已含新参数 |
| 过程 | 现网定义含 `@StartDate`/`TRY_CONVERT`/`BEGIN CATCH`（V4）、`sp_executesql`/`@WhereHit`/`RECOMPILE`（V5） |
| 行为 | V5 上线后在正式库直跑过程：产品 + 12-01~12-09 → 343 行 / 6.2 s；物料反查产品分支 186 行 / 0.28 s；不存在批号 0 行 / 0.08 s |
| 客户端 | 2026-12-09 现场复测，条件生效、速度可接受 |
| 本机库 | `orbit_jiban_local` 已同步 V5，差异对照 id `c9266384bece43cba85095a77fff05eb` |

## 回滚

| 目标 | 文件 |
|---|---|
| 回退到 V4（有时间条件、未优化） | `tasks/jiban-mes-prod/dev/isqu-material-trace-date-range/proc/MaterialAssIssueQuerydoMethod.v4.sql` |
| 回退到改动前原定义（V3） | `tasks/jiban-mes-prod/dev/isqu-material-trace-date-range/proc/MaterialAssIssueQuerydoMethod.rollback.sql` |
| 回退元数据 | `tasks/jiban-mes-prod/dev/isqu-material-trace-date-range/config/ISQU.DateFilter.rollback.sql` |

完整口径、探针脚本与结果见 [交付目录](../jiban-mes-prod/dev/isqu-material-trace-date-range/README.md)。
