# OQCF 目检补采与 T-CON 抽检数据基础建设

> 来源：OA 变更单 · 申请主题「OOCF 自检补采与 T-CON 抽检数据基础建设」（正文拼写 OQCF 为准）· 2026-11-03 ~ 11-18
> 原卡：`e:/work/15-Tasks/2026-11-03-oqcf-tcon-sample/TASK.md`（状态：已上线；交付实体仍在 `e:/work`，未搬）
> **口径（2026-11-23）**：任务业务上已完成。本卡以**库内实际存储过程与对象为准**，文档文字若与库内不一致，一律以库内为准。下方遗留项仅作历史记录，不再跟踪。

## 一句话

基板 OQCF（OQA 检验抽检）的「校验项目」下拉加「目检」，按 **车间 + 校验项目** 出四通道抽检统计报表，并在 PDA 保存成功提示里追加 T-CON 四通道计数（仅 513C 产品）。

**已全量上线**（测试 + 正式，2026-11-05 收口，11-11 / 11-18 两轮加需求后仍在跑）。

## 变更单要点（截图文原）

- **详细变更计划**：
  - OQCF（OQA检验抽检）的「校验项目」下拉增加「目检」。
  - 选择「目检」时，不良现象下拉与「外观」一致，共 13 项。
  - 新增「OQC抽检统计报表」：按订单号或工单号查询，输出 **SMT-目检、SMT-外观、DIP-外观、DIP-功能** 四项的抽检数、合格数、不合格数、不合格率，每个工单固定四行。
  - 报表入口两处：基板生产记录查询（QPRB）加「OQC抽检统计报表」按钮；OQA检验报表查询（OQAD）加同一按钮。
  - PDA 保存成功提示增加 T-CON 抽检四通道计数，仅 513C 产品显示。
- **评估变更影响**：OQCF 下拉多一项「目检」；K 看板多一行「目检」；**DIP WIP 看板合格汇总会变大**，需知会产线。`PCBACheck` 与 OQCF 共用同一份校验项目，其下拉也会多出「目检」。报表与三个按钮为新增功能，不影响原有查询与操作。**不改数据结构、不改历史数据。**
- **B 计划/回退**：下拉两处恢复原内容；报表与按钮撤除新增入口与报表；PDA 提示恢复原提示语。**无数据需回退。**

## 需求 8 条（原文，含两次口头更正）

1. OQCF 插件增加「目检」校验项目（原文写「自检」，2026-11-03 master 口头更正为「**目检**」）。
2. 以 **批号 + 单板唯一条码** 为唯一标识；产品名称以 `513C` 开头才计数（原文写 `515C`，2026-11-05 15:13 口头更正为 `513C`）。
3. 按 **车间 + 校验项目** 组合四条 T-CON 抽检通道：`SMT+目检`、`SMT+外观`、`DIP+功能`、`DIP+外观`。
4. 同一批号四通道**全局互斥**：任一条测过，其余通道再扫到即判「已测」，不计入 T-CON 出货判定数量 —— **master 2026-11-04 明确「不会发生」，不做**。
5. 正常通过提示：`工单号 T-CON抽检 SMT:{n1}，S外观:{n2}，D功能:{n3}，D外观:{n4}`（非 513C 只返回原提示，不追加该段）。
6. 查询报表按 **订单号 / 工单号** 查询，一个工单固定输出四行；列序：订单号 → 工单号 → 工单需求数量 → 抽检项目 → 抽检数 → 合格数 → 不合格数 → 合格率（**实际改为「不合格率」**，master 2026-11-04 口径）。
7. 报表增加按钮入口：QPRB（基板生产记录查询）。
8. ~~OQAD 结果新增一列【抽检T-CON】~~ → **2026-11-05 15:31 口径变更**：不做列，改为在 OQAD 查询窗口加一个「OQC抽检统计报表」按钮。

## 库内现状（2026-11-23 基板正式 `OrBitXIZC` 实测）

| 对象 | 实测 |
|---|---|
| `dbo.Report_OQACheckDefect` | 在库，**8,039 字符**，`modify_date` 2026-11-18 11:10:25，含 `品号` / `MOQtyDone` |
| `dbo.Query_OQACheckDefectReportDoMethod`（壳） | 在库（按钮必须走 12 参数系统签名的壳） |
| `dbo.CheckObj_ViewList` | 在库，**含「目检」**（现值：外观 / 功能 / 透锡率 / 目检），`modify_date` 2026-11-04 16:57 |
| `dbo.CheckDefect_ViewList` | 在库，**`外观` 与 `目检` 共用 13 项不良现象**（`IN ('外观','目检')`），`modify_date` 2026-11-18 14:01 |
| `dbo.PDA_OQACheckDefectDoMethod` | 在库，**27,535 字符**，含 513C 过滤 + T-CON 提示拼接 + 跨库 PCN 镜像段，`modify_date` 2026-11-18 10:31 |
| 按钮 QPRB 序 26 / 27 | `MFG1000000VZ` 下，`PCNFirstArticleRecord` / `OQACheckDefectReport`，参数 `StartDate,EndDate,SOName,MOName` |
| 按钮 OQAD 序 03 | `MFG10000026B` 下，`OQACheckDefectReport`，同参数 |

### 数据实证（`OQACheckDefect`，2026-11-01 起，`Iscancel=0`）

| 车间 | 校验项目 | 行数 |
|---|---|---|
| SMT | 外观 | 48,834 |
| DIP | 外观 | 45,525 |
| SMT | **目检** | **36,777** |
| DIP | 功能 | 3,729 |
| DIP | 透锡率 | 109 |
| DIP | 目检 | 1 |

全表 570 万行。「目检」上线后一个月就采了 3.6 万行，功能真在用。
⚠️ **DIP-目检 1 行不在四通道报表口径内**（四通道只有 SMT+目检）—— 会漏，量小可忽略，但要记着。

## 关键结论

- ⭐ **加「目检」本身零风险**：`PDA_OQACheckDefectDoMethod` 对 `@CheckObj` 全程只取值 + INSERT，**无值域校验**；`OQACheckDefect.CheckObj` 是 `nvarchar(40)`、可空、无 CHECK 约束、无含该列的索引 ⇒ 真正的风险全在「客户端是否实时读值列表」。
- ⛔ **`CheckObj_ViewList` 是共享过程**：OQCF（`MBO1000000ZW`）与 `PCBACheck`（`MBO10000014E`）共用一个值列表 ⇒ PCBACheck 下拉也会多出「目检」。要隔离只能给 OQCF 单开一份过程 —— **至今未做，属待拍板**。
- ⛔ **判 NG 存不进去的坑**：`CheckDefect_ViewList` 原来只有 `外观` / `功能` 两个分支，选「目检」返回**空结果集**；保存过程要求 `NG` 必须选不良现象 ⇒ **目检判 OK 能存、判 NG 存不了**。已用「外观分支加 `IN ('外观','目检')`」闭环。
- ⛔ **需求 6「一个工单固定四行」⇒ 必须行补齐**（无记录也出行、抽检数 0），`INNER JOIN` 写法必错。
- ⚠️ **`Kanban_OQACheckDefect` 的不良率是混口径除法**（`NG 条数 ÷ COUNT(DISTINCT LotSN)`），四通道报表不要照抄。
- ⚠️ **产品前缀「一个字符定生死」**：原文 515C → 口头 513C，两个产品库里都有量（10 月 513C 20,378 行 / 515C 9,822 行），写错整张报表就错。513C 常量只集中在每件的一处。
- ⚠️ **报表 513C 过滤上过又撤了**：2026-11-05 15:22 上线，15:41/15:48 撤销。理由 = 报表按工单出行，一工单只对应一个产品，不存在单工单内混产品。**513C 口径只留在 PDA 提示**。
- ⚠️ **通道的注释剥离是逐行 sed**：`/* */` 跨行块注释剥不掉 ⇒ 正式件头注释只能用 `--`，否则里面出现库名 / 内网地址会被防线 3 误拦。
- ⛔ **PDA 过程含跨库写**（`INSERT INTO [192.168.0.246].[OrBitXICH].[dbo].[PCNFirstArticle_Lock]`，PCN 镜像）⇒ 正式通道的跨库写规则直接拒，这类件**只能人工 SSMS 执行**（154 / 159 两件即如此）。
- ⚠️ **报表性能**：日期范围查询曾 11 天 21 秒。根因 = CTE 被多次引用即多次重算 ⇒ 改 `#MOList` / `#ChkBase` 临时表 + `MOName` 聚集索引，9 月 6.2s → 1.09s。

## 需求迭代（三轮追加）

**2026-11-11 报表加五条**

| # | 需求 | 实现 |
|---|---|---|
| 1 | 工单需求量后加入库数量 | `MO.MOQtyDone`（master 确认按完成数口径） |
| 2 | 不合格率后加线体 | `OQACheckDefect.WorkcenterId` → `WorkcenterName`，工单级去重拼接 |
| 3 | 线体后加检验员 | `OQACheckDefect.Operator` → `PersonInfo.PersonName`，工单级去重拼接 |
| 4 | 查询条件支持日期 | 按 `CreateDate` 圈工单集；壳过程加 `@StartDate/@EndDate` |
| 5 | 只查料号 513C 开头 | `Product.prdname LIKE '513C%'`，前缀集中 `@PrdPrefix` 一处 |

**2026-11-18 加「品号」列**：`Product.prdname`，位置在 `[工单号]` 之后，其余列序不变。

## 历史遗留（不再跟踪）

1. **现场验收**：界面按钮实开、日期查询与四行输出（11-11 需求上线后仍未界面验收）。
2. **查询按钮没有品号条件**：11-18 只加了输出列「品号」，按钮参数仍是 `StartDate,EndDate,SOName,MOName`。要按品号查需另改壳过程 + 按钮参数。
3. **`PCBACheck` 共用 `CheckObj_ViewList`** ⇒ 下拉多出「目检」，是否可接受 —— 待拍板。
4. **非四通道历史量被排除在报表外**（SMT-功能 / SMT-透锡率 / DIP-透锡率 / 车间为空的老记录 / 新增的 DIP-目检）是否可接受 —— 待拍板。
5. **「透锡率」的不良现象下拉现网也是空的**，与目检修复前同病 —— 是否一并补，待拍板。
6. **`Kanban_OQACheckDefect` / `WebAPI_GetDIPWIPKanBanDataSet` 汇总值变大**需提前告知产线 —— 待确认。
7. **「已测」判定粒度**（条码级 vs 批号级）—— 需求 4 已定不做，此项自动消解。
8. ⚠️ **库内三个对象的 `modify_date` 比原卡记录更新**：`PDA_OQACheckDefectDoMethod` 2026-11-18 10:31、`CheckDefect_ViewList` 2026-11-18 14:01 —— 原卡最后记录是 11-05 / 11-18 11:10，这两次改动卡里没有说明。正文已核对：513C 过滤、T-CON 提示、跨库镜像段都在，内容与卡一致。**动这块前先找 11-18 那两次改动是谁做的。**

## 交付物实体位置（未搬入本仓库）

| 内容 | 路径 |
|---|---|
| 权威任务卡 | `e:/work/15-Tasks/2026-11-03-oqcf-tcon-sample/` |
| 变更单 | 同上 `CHANGE.md`、`OQCF-TCON-Change-20261105.zip` |
| 交付件 141–167 | `e:/work/10-Projects/szmtc-jb-prod/deliverables/` |
| 过程快照 | `e:/work/10-Projects/szmtc-jb-prod/sp/dbo/`（`PDA_OQACheckDefectDoMethod.sql`、`CheckObj_ViewList.sql`、`CheckDefect_ViewList.sql`、`Kanban_OQACheckDefect.sql`、`WebAPI_GetDIPWIPKanBanDataSet.sql` 等） |

## 后续改动怎么落

- `jiban-mes-prod` MCP 带 `execute`；脚本走 `scripts/proc_sql.ps1 -Env jiban-mes-prod -Action get|put -File <路径> [-DryRun]`。
- **含跨库写 / 四段式内网地址的过程不要走通道**，直接出件交人工 SSMS 执行（154 / 159 的先例）。
- 改报表后必查：`DATALENGTH(sys.sql_modules.definition)/2` 字符数 + 特征词（`品号` / `MOQtyDone` / `@PrdPrefix` / `WorkcenterName` / `PersonName`）+ `modify_date`。
