给下一个会话的提示词（直接复制粘贴）：

---

继续做**需求3：SN 批量查询 MES 并自动回填 Excel**。交付形态已定为 **MES 静态事务对象（PC 端）**，不要改回本地脚本。

**交付目录**：`tasks/zongzhuang-mes-prod/dev/sn-batch-query-excel/`
**先读**：`tasks/zongzhuang-mes-prod/dev/sn-batch-query-excel/PLAN.md`（已核实的口径与方案）、`.claude/skills/dev-static-txn/SKILL.md` 及其 `references/proc-interface.md`、`references/columns.md`、`references/templates.md`、`.claude/skills/stored-procedure-rules/SKILL.md`、`.claude/rules/sql-query-safety.md`。

## 功能

PC 端页面：选 Excel（取 SN 列）→ 批量查询三地 MES → 网格显示 → 导出/回填 Excel。
网格列：`SN / 订单号 / 订单数量 / 生产线体 / 生产时间 / 站点 / 状态`（结果集列名全英文，表头走 SysText）。

## 已核实的口径（不用重查）

- **查的是整机 SN ＝ 批号 LotSN**（ASQU「采集项查询」的 @LotSN 入参），不是采集项 SN
- 链路：`Lot(LotSN=@SN, LotStatus='1')` → `DataChainAssembly(LotId=…, IsCancel=0, ItemName=采集项名)` → `MO` / `OrderFieldSetting`
- 订单号 `MO.SOName`；**订单数量 `OrderFieldSetting.Quantity`**（订单数量，**不是**工单数量 `MO.MOQtyRequired`；实证 1904 vs 100）；线体 `Workcenter.WorkcenterName`；生产时间 `DataChainAssembly.AssemblyTime`
- 「解码板」是采集项名 `DataChainAssembly.ItemName`，必须精确匹配，不用 LIKE 模糊
- 三地：深圳 `OrBitXIZC@172.16.8.31`（采集项名 `解码板`）、越南 TV `OrBitXIZC@10.254.2.39` 实例 VNS2037 账号 zhuozheny（采集项名 `一体板（解码板与电源板）`）、墨西哥 `TV@10.250.9.38`（采集项名 `解码板`）。三地表结构一致
- **深圳总装库里已有链接服务器** `10.254.2.39` 与 `10.250.9.38`，四部分名直连已实测通 ⇒ 一个存储过程放深圳总装即可一次查三地（越南/墨西哥走 OPENQUERY，远端每列唯一别名、过滤写进远端 SQL、先聚合再取明细、中文别名不进本地 ORDER BY/JOIN）
- 越南 TV 正式环境已登记：`db/catalog/vietnam-mes-prod` + `secrets/vietnam-mes-prod.env` + `.mcp.json` 的 `vietnam-mes-prod`；本会话若没有 `mcp__vietnam-mes-prod__*` 工具属正常（新会话才有）
- 同一个 SN 只采集一次，不需要取最早/最晚

## 红线

- `DataChainAssembly`（深圳/墨西哥亿级、越南 8930 万）、`Lot`（深圳 2 亿）属 P0：只走索引等值（`Lot.LotSN`、`DataChainAssembly.LotId`、`OrderFieldSetting.SOName`），禁止全表扫、禁止前导通配符、禁止裸 TOP
- 存储过程：禁显式事务、TRY/CATCH 写 `SqlProcedureIssueLog`、返回 `0`/`-1`、消息带 `ServerMessage:`、注释块放第一个 `SET` 之前、空壳+ALTER
- 页面件：`MESTxnObject` / `MESTxnObjectParameter`（33 列）/ `MESTxnObjectMethod`（27 列）/ `SysText` **新增行必须逐列写全、不留 NULL**，插完逐列查 NULL；`ObjectScript` 与 `UIStyle` 要单独 UPDATE
- `SysText` 用 `dbo.SysTextSaveModuleValue`；`TextControl` 写 `N''` 不留 NULL；网格结果集列名全英文
- `SysMenu` 菜单与权限脚本造不出，交业务侧在客户端手工分配；页面件只在正式库做，改完客户端要重新登入

## 交付物

`tasks/zongzhuang-mes-prod/dev/sn-batch-query-excel/` 下：
1. `SnBatchQueryDoMethod.sql`（存储过程）
2. `sn_batch_query_page.sql`（对象/参数/方法/SysText/插件/SysParameter，幂等可重跑）
3. `sn_batch_query_page.rollback.sql`（只删自己新增的行）
4. `ObjectScript.cs`（客户端：OpenFileDialog 读 Excel → 拼 SN 列表 → RunMethod → 导出）
5. `README.md`（口径、前置依赖、客户端要手工做的步骤、验收表）

部署：`scripts/proc_sql.ps1 -Env zongzhuang-mes-prod -Action put -File <脚本>`，先 `-DryRun`。

## 待业务确认（不阻塞开发，先按现有假设做并在 README 标注）

- 越南旧机型是否另有「解码板」单独采集项要一并匹配
- Excel 回填：原文件追加列另存 vs 只导出结果网格
- 对象挂深圳一份（跨链接服务器查三地）还是三地各建一份 —— 建议深圳一份
- 一次批量 SN 规模（是否要分批与进度提示）

注：同目录 `sn_batch_query.py` 是**旧口径**（采集项 SN、`MO.MOQtyRequired`）的本地工具，只作旁证，**不是交付物**，别在其上继续加功能。
