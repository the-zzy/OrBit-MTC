# SN 批量查询 MES 并自动回填 Excel（需求3）

> 需求卡：`tasks/requirements/req3-sn-batch-query-excel.md`
> 交付形态：**MES 静态事务对象（PC 端）**，对象名 `SnBatchQuery`，插件命令 `SNBQ`。
> 口径与方案：`PLAN.md`（本目录）。

## 交付物

| 文件 | 内容 |
|---|---|
| `SnBatchQueryDoMethod.sql` | 存储过程 `dbo.SnBatchQueryDoMethod` + 值列表 `dbo.SnBatchQuery_SiteList`（空壳 + ALTER，可重跑） |
| `sn_batch_query_page.sql` | 页面件：SysParameter → SysPlugIn → MESTxnObject → 参数/网格 → 方法/按钮 → SysText（幂等可重跑） |
| `sn_batch_query_page.rollback.sql` | 回退：只删本功能新增的行 + 删两个过程 |
| `ObjectScript.cs` | 客户端脚本：选 Excel → 读 SN 列 → 跑查询 → 回填导出 |
| `PLAN.md` | 已核实的口径与实施方案 |
| `sample/sample_sn_三地.xlsx` | 样例输入（深圳/墨西哥/越南各一条 SN） |

`sn_batch_query.py`（同目录）是**旧口径**（采集项 SN、`MO.MOQtyRequired`）的本地 tkinter 工具，只作旁证，**不是交付物**。

## 功能与页面

```
打开「SN批量查询MES并回填Excel」
  [选择 Excel]   → 客户端读 Excel 的 SN 列（表头 SN/条码/序列号），拼成清单存隐藏参数
  [批量查询]     → 服务端过程一次查深圳 + 越南 + 墨西哥
  网格 SnBatchResultList：SN / 订单号 / 订单数量 / 生产线体 / 生产时间 / 站点 / 状态
  [导出回填Excel] → 按 SN 回写原 Excel 右侧新增列，另存 xxx_回填.xlsx（不覆盖原文件）
```

参数行：`SnBatchExcelPath`（只读显示路径）、`SnBatchSnList`（隐藏，SN 清单）、`SnBatchSiteFilter`（下拉 ALL/深圳/越南/墨西哥）、`SnBatchResultList`（网格）、`SnBatchColIndex`（隐藏，SN 列号）。
方法行：`SnBatchSelectExcel`（脚本按钮）、`SnBatchRunQuery`（走过程，刷网格）、`SnBatchExportExcel`（脚本按钮）、`SnBatchClearQuery`（隐藏清空）。

> 命名统一带 `SnBatch` 前缀：库里 `ExportExcel`、`SnList` 两个 SysText 已被别的对象占用，直接用会覆盖既有翻译。

## 口径（已核实）

- **查的是整机 SN**，但库里两个口径都留了通道，Excel 里给哪种都能查到：
  - 通道 A 整机批号口径：`Lot.LotSN = @SN AND LotStatus='1'` → `DataChainAssembly(LotId, IsCancel=0, ItemName=采集项名)`
  - 通道 B 采集项 SN 口径：`DataChainAssembly.CollectSN = @SN` 或 `CollectSN LIKE '@SN/%'`（多码合一 `SN/工单号-序号`）
  - 实证：样例 `515C55860M06`（深圳）在 `Lot.LotSN` **查不到**，在 `CollectSN` 前缀命中；越南 `515Y96035M12VNXZSB0701216` 只在 `CollectSN` 命中且无 `/` 后缀。**通道 B 是现场实际用得上的那个**，`PLAN.md` 里「整机 SN＝LotSN」的说法只在通道 A 成立，两条都留着更稳。
- 采集项名 `DataChainAssembly.ItemName` 精确匹配：深圳/墨西哥 `解码板`，越南 `一体板（解码板与电源板）`。
- 订单号 `MO.SOName`；**订单数量 `OrderFieldSetting.Quantity`**（订单数量，不是工单数量 `MO.MOQtyRequired`；实证同一条 1904 vs 100）；线体 `Workcenter.WorkcenterName`；生产时间 `DataChainAssembly.AssemblyTime`。
- 同一 SN 只采集一次；实现上仍按「取最早一次 + 每 SN 一行」去重（临时表上做，不在 P0 表上开窗）。

## 站点开关（测试/正式分开的做法）

**站点清单由 SysParameter `[SN Batch Query Sites]` 控制，缺省只查本库深圳。**

| 环境 | 参数值 | 行为 |
|---|---|---|
| 测试库 | 参数不存在 / `深圳` | 只查本库，越南/墨西哥跳过 |
| 正式库 | `深圳`（默认）→ 需要跨库时改成 `深圳,越南,墨西哥` | 跨库查三地 |

过程里两道保险：
1. 站点不在参数清单里 → 不查（连跨库 SQL 都不发）。
2. 链接服务器在本库 `sys.servers` 里不存在 → 该站点跳过，**不标「查询失败」**（测试库没有越南链路时不会刷一片失败行）。

`dbo.SnBatchQuery_SiteList`（页面下拉）也按同一参数过滤，只列出已开通的站点。

正式环境确认要跨库后，一句话打开：

```sql
UPDATE dbo.SysParameter
SET ParameterValue = N'深圳,越南,墨西哥'
WHERE ParameterName = N'[SN Batch Query Sites]';
```

## 三地连接

| 站点 | 连接方式 | 采集项名 |
|---|---|---|
| 深圳 | 本地 `dbo.*`（`OrBitXIZC` @ 172.16.8.31） | `解码板` |
| 越南 | 四部分名 `[10.254.2.39].OrBitXIZC.dbo.*` | `一体板（解码板与电源板）` |
| 墨西哥 | 四部分名 `[10.250.9.38].TV.dbo.*` | `解码板` |

- 深圳总装库里已有到越南、墨西哥的链接服务器（`sys.servers` 已确认，SQLNCLI），**一个过程放在深圳就能一次查三地**。
- 远端过滤全部写进远端 SQL（`LotSN IN (...)` / `CollectSN IN (...)` / 前缀 LIKE 每 50 个 SN 一批），不拉全表。
- 站点开通了但查询出错（链接不通、远端报错等）→ 该站点标「查询失败」，另两站点照查，异常写 `SqlProcedureIssueLog`。

## P0 安全

`DataChainAssembly`（深圳/墨西哥亿级、越南 8930 万）、`Lot`（深圳 2 亿）属 P0。本实现：

- 只走索引等值/前缀 seek：`IX_Lot_LotSN`、`IX_DataChainAssembly_LotId_Item_IsCancel`、`IX_DataChainAssembly_CollectSN`；
- 不用 `LIKE '%...%'`、不裸 TOP、不在 P0 表上排序/开窗（去重、窗口全在临时表 `#Result` 上做）；
- 越南/墨西哥走链接服务器时过滤写在远端。

## 部署

### 测试库（已部署 ✅）

```bash
# 存储过程
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/proc_sql.ps1 -Env zongzhuang-mes-test -Action put \
  -File tasks/zongzhuang-mes-prod/dev/sn-batch-query-excel/SnBatchQueryDoMethod.sql

# 页面件（必须过程先建好）
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/proc_sql.ps1 -Env zongzhuang-mes-test -Action put \
  -File tasks/zongzhuang-mes-prod/dev/sn-batch-query-excel/sn_batch_query_page.sql

# ObjectScript 源码写进对象体
powershell -NoProfile -ExecutionPolicy Bypass -File var/tmp_sn_script_load.ps1 -Env zongzhuang-mes-test
```

测试库当前状态（已查证）：过程 2 个、对象 `SnBatchQuery`(`MTO1000001B2`)、插件 `SNBQ`(`SPI100000368`)、SysParameter 2 条、SysText 15 条、参数行 5 条、方法行 4 条，**参数/方法表逐列查无 NULL**；页面件脚本重跑幂等。

### 正式库（未部署，权限卡住）

```bash
# 1) 存储过程（先 DryRun）
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/proc_sql.ps1 -Env zongzhuang-mes-prod -Action put \
  -File tasks/zongzhuang-mes-prod/dev/sn-batch-query-excel/SnBatchQueryDoMethod.sql -DryRun
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/proc_sql.ps1 -Env zongzhuang-mes-prod -Action put \
  -File tasks/zongzhuang-mes-prod/dev/sn-batch-query-excel/SnBatchQueryDoMethod.sql

# 2) 页面件（必须在过程建好之后）
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/proc_sql.ps1 -Env zongzhuang-mes-prod -Action put \
  -File tasks/zongzhuang-mes-prod/dev/sn-batch-query-excel/sn_batch_query_page.sql -DryRun
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/proc_sql.ps1 -Env zongzhuang-mes-prod -Action put \
  -File tasks/zongzhuang-mes-prod/dev/sn-batch-query-excel/sn_batch_query_page.sql
```

顺序不能反：页面件脚本开头会检查 `dbo.SnBatchQueryDoMethod` 是否存在，过程没建好会直接 `RAISERROR` 返回。

**权限现状（重要）**：`zongzhuang-mes-prod` 当前连接账号 `AIAssistant` **没有 CREATE PROCEDURE / ALTER 权限**（`sys.server_principals` 只有 `AIAssistant` 与 `sa`，`AIAssistant` 不在 db_owner/db_ddladmin），所以这两个脚本**目前无法由本账号直接部署到总装正式库**（DryRun 已实测报「对数据库 'OrBitXIZC' 中的 'CREATE PROCEDURE' 权限不足」）。需要：

- 由有 DDL 权限的账号（sa / 业务侧）执行上面 4 条命令；或
- 先给 `AIAssistant` 授 `db_ddladmin`（或对 `dbo` schema 授 `CREATE PROCEDURE` + 页面件表的 INSERT/UPDATE/DELETE），再由本会话部署。

页面件**最终要在正式库做**，测试库与正式库页面件不同源（测试库那份只用于客户端验证，正式环境要重跑上面正式库的 4 条命令）。

## 客户端要手工做的步骤

1. **替换 ObjectScript**：本目录 `ObjectScript.cs` 是脚本源码。服务端没有脚本编译校验，`sn_batch_query_page.sql` 里放的是占位注释，要用脚本把它写进 `MESTxnObject.ObjectScript`（测试库已用 `var/tmp_sn_script_load.ps1` 写入，正式库同样处理）。手工贴的话注意：C# 里的 `'` 要写成 `''`，中文保持 UTF-8。
2. **重新登入客户端**：页面件与脚本改完要重新登入才生效。
3. **菜单与权限**：`SysMenu.AccessList` 是 varbinary 加密签名，脚本造不出来，**交业务侧在客户端手工挂菜单、分权限**。
4. **客户端要装 Excel**：`ObjectScript` 用 `Microsoft.Office.Interop.Excel` 写 xlsx；读入用 ACE OLEDB（`.xlsx`）/ Jet OLEDB（`.xls`）。现场机器若无 Office 或无 Excel COM，需要现场确认后调整实现方式。

## 验收表

| 检查 | 判据 | 状态 |
|---|---|---|
| 过程可建 | 两个过程建好，`OBJECT_ID` 非空 | ✅ 测试库已建 |
| 页面件可建 | 对象/插件/参数/方法/SysText 落库 | ✅ 测试库已建（对象 `MTO1000001B2`、插件 `SNBQ`） |
| 参数行无 NULL | 参数表逐列查 NULL | ✅ 测试库 5 行全 ok |
| 方法行无 NULL | 方法表逐列查 NULL | ✅ 测试库 4 行全 ok |
| SysText | 新翻译各一行，既有翻译没被覆盖 | ✅ 测试库 15 条；已避让被占用的 `ExportExcel` / `SnList` |
| 页面件幂等 | 脚本重跑不产生重复行 | ✅ 已重跑验证 |
| ObjectScript 写入 | `MESTxnObject.ObjectScript` = 源码 | ✅ 测试库已写入（14335 字符） |
| 过程跑通 | 测试库：`515C55860M06` → 订单号 2010142773 / 数量 1904 / 线体 Z301 / 时间 2024-08-26 15:03:03 / 命中；未命中 SN 标「未查到」 | ✅ 已验（测试库） |
| 站点开关 | 参数缺省时只查本库；改成 `深圳,越南,墨西哥` 后跨库才生效 | ✅ 已验（测试库，参数缺省） |
| 清空分支 | 清空时回一行空值 | ✅ 已验（测试库，回一行空值） |
| 正式库部署 | 正式库建过程+页面件 | ⛔ 账号无 DDL 权限，待授权或由 sa 执行 |
| 正式库三地 | 正式库开跨库后越南/墨西哥命中 | ⛔ 待正式库：越南样例 `515Y96035M12VNXZSB0701216` 在正式库已用等价 SQL 实证命中（2026-12-02 14:59）；墨西哥未验 |
| 客户端 | 重新登入后网格/表头/按钮正常，页面无空白控件 | 未做（需现场连测试库客户端验证） |

## 待业务确认（不阻塞交付，按现有假设实现）

1. **Excel 里的 SN 是整机批号还是板 SN**：现两条通道都查，`PLAN.md` 原写「整机 SN＝LotSN」，但样例数据证明现场 Excel 给的是**采集项 SN**（`515C55860M06` 在 `Lot.LotSN` 查不到）。建议业务明确一句，统一走通道 B 或两条都留。
2. **越南旧机型**是否另有「解码板」单独采集项要一并匹配（现在只匹配「一体板（解码板与电源板）」；可在过程里加进 `IN` 列表）。
3. **Excel 回填方式**：现在是原文件追加 6 列另存 `xxx_回填.xlsx`，不覆盖原文件。若只导结果网格，改 `ObjectScript.cs` 的 `ExportExcel` 即可。
4. **对象挂哪套库**：现在**只挂深圳一份**（跨链接服务器查另两地）。若越南/墨西哥现场要本地菜单，需要三地各建一份（越南/墨西哥库结构一致，但过程与四部分名前缀要按站点改）。5. **一次批量 SN 规模**：现在前端一次读全量、后端一次 IN 列表；超过约 2000 条建议前端分批。
6. **客户端 Excel 依赖**：现场是否有 Excel、是否有权限用 COM，需要 IT 确认。

## 未完成 / 未验证

- 两个脚本**尚未在正式库落地**（权限不足，见「部署」）；正式环境要重跑一遍并把 ObjectScript 一起写进去。
- `ObjectScript` 未在客户端编译验证（服务端无编译流程），源码里用到的 `Scripter.SetParameterValue / GetParameterValue / RunMethod / ShowMessage / MESTxnPanel.Controls[...]` 均取自总装库既有对象（`CustomerRMImport`、`Export Excel Report` 等）的实际用法，但 `Scripter.RunMethod` 在静态事务里的确切行为需现场确认。
- 网格列名 → SysText 表头的对应关系（列名 `SnBatchSN` 等）未在客户端验证。
- 临时脚本 `var/tmp_sn_batch_query_test.ps1`（调过程回归）、`var/tmp_sn_page_check.ps1`（查页面件状态+查 NULL）、`var/tmp_sn_script_load.ps1`（写 ObjectScript）、`var/tmp_sn_text_conflict.ps1`（查命名冲突）可保留作回归工具。
