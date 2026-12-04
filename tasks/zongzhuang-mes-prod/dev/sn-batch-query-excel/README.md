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
| `sample/sample_sn_100.xlsx` | **测试用 100 条 SN**（`LMC1V1JA3400001`~`LMC1V1JA3400100`），表头 `SN`+`备注`，Excel COM 生成 |
| `sample/sample_sn_100.csv` | 同上，纯文本（UTF-8 with BOM） |
| `sample/sample_sn_三地.xlsx` | 旧样例：三地各 1 条（越南那条测试库查不到） |
| `sample/sample_sn_三地_回填.xlsx` | 旧样例：回填列结构参考（26 列宽表，数字列显示成科学计数，仅看列结构） |

100 条 SN 已实测：跑过程 → 100 行，hit=100 / notfound=0 / failed=0，耗时 2.8 秒。

`sn_batch_query.py`（同目录）是**旧口径**（采集项 SN、`MO.MOQtyRequired`）的本地 tkinter 工具，只作旁证，**不是交付物**。

## 功能与页面

```
打开「SN批量查询MES并回填Excel」
  [选择 Excel]   → 客户端读 Excel 的 SN 列（表头 SN/条码/序列号），拼成清单存隐藏参数
  [批量查询]     → 服务端过程一次查深圳 + 越南 + 墨西哥
  网格 SnBatchResultList → 结果集有哪些列，网格就自动带出哪些列（列名走 SysText 翻译）
  [导出回填Excel] → 选字段 → 选保存路径 → 按 SN 回写原 Excel 右侧新增列，另存（默认 xxx_回填.xlsx，不覆盖原文件）
```

### 结果集字段（= 网格列 = Excel 追加列）

**宽表**：行 = SN，列 = 采集项，值 = 采集值。

**固定列**（全英文列名，表头走 SysText）：

| 列名 | 中文表头 | 来源 |
|---|---|---|
| `SnBatchSN` | SN | 输入的 SN |
| `SnBatchOrderNo` | 订单号 | `MO.SOName` |
| `SnBatchMOName` | 工单号 | `MO.MOName` |
| `SnBatchOrderQty` | 订单数量 | `OrderFieldSetting.Quantity` |
| `SnBatchProductName` | 产品名称 | `ProductRoot.ProductName` |
| `SnBatchLotSN` | 批号 | `Lot.LotSN` |
| `SnBatchLine` | 生产线体 | `Workcenter.WorkcenterName` |
| `SnBatchTime` | 生产时间 | `DataChainAssembly.AssemblyTime` |
| `SnBatchSite` | 站点 | 深圳 / 越南 / 墨西哥 |
| `SnBatchStatus` | 状态 | 命中 / 未查到 / 查询失败 |

**动态列**：每个采集项一列，列名 = `DataChainAssembly.ItemName`（本身就是中文，不走 SysText），值 = `CollectSN`。

实测（测试库，深圳，SN `515C55860M06`）—— 14 个采集项各成一列：
```
COF板=47230814MF          RFID=3030407C52023BBA352A2981
T-con板=513C65B0M06/...   WIFI板=14C67D473778/540YMT79202
快安卡=2010142773000012   电源板=514C6507M05/...
电源适配器=2010142773...   机身SN核对=LMC1V1JA3400012
解码板=515C55860M06/1010861010-00082
左底座=4033Q658114         遥控器=506Q658V101
螺丝包=5080105M5Q80904683  附件包=658V101MBQ60603310
右底座=658V101MBQ60603353
```

Excel 导出按**网格实际列**写（列数随采集项变），表头取网格表头。

⚠️ **回填区必须先设文本格式再写值**：采集值里有纯数字的（快安卡 `2010142773000001`、电源适配器 `20101427733082400110`、订单号 `2010142773`），不设文本 Excel 会当数值显示成 `2.01E+15`。`ObjectScript.cs` 已按「先设 `NumberFormat="@"` 再写值」的顺序处理。

三地 `Product` / `ProductRoot` / `WorkflowStep` / `PersonInfo` 表已确认都存在（越南 68.9万/68.9万/2573/24.5万，墨西哥 79.4万/79.4万/2529/24.3万）。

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

## 分批（硬需求，已实现）

**SN 必须分批**，批量大了必然超时/崩溃。

| 层 | 做法 |
|---|---|
| **服务端** | 过程内按批循环：外层批次、内层站点。每批只把**本批**的 SN 拼进 `IN` / `OR LIKE` 列表 |
| **批大小** | SysParameter `[SN Batch Query Batch Size]`，缺省 **200**，范围 1~500（超 500 强制按 500） |
| **批内去重** | `#HitLot` 加 `BatchNo` 列，第 2 段按 `h.BatchNo = @BatchNo` 取，避免每批把前面批次的批号再展开一遍 |

**为什么必须分批**（都是实测踩出来的）：
- SN 一次性全拼进 `IN`/`OR` 列表 → 优化器报 **8623「查询处理器用尽了内部资源」**
- 用 `LotId IN (上万个)` → 同样 8623
- 改成 `DataChainAssembly` 自连接 → 优化器把 P0 亿级表当驱动表全扫 → **单条 SN 超过 300 秒超时**

**实测（测试库，深圳，批大小 200）**：
| 场景 | 结果 |
|---|---|
| 1 条 SN | 正常，14 个采集项列全出 |
| 5 条 SN，批大小=2（分 3 批） | 5 条全部命中，无重复无遗漏 |
| 400 条真实批号，批大小=200（分 2 批） | 全部返回，最后一条 `LMC1V1JA3400400` 在，**无超时** |

⚠️ **客户端传参有长度上限**：400 条 SN（≈7KB）经客户端参数传递只到约一半（实测只回 236 行）。大批量要走**服务端直连**或让客户端分次调方法。客户端侧的具体上限值待现场实测。

## 站点开关（测试/正式分开的做法）

**站点清单由 SysParameter `[SN Batch Query Sites]` 控制，缺省只查本库深圳。**

| 环境 | 参数值 | 行为 |
|---|---|---|
| 测试库 | 参数不存在 / `深圳` | 只查本库，越南/墨西哥跳过 |
| 正式库 | `深圳`（默认）→ 需要跨库时改成 `深圳,越南,墨西哥` | 跨库查三地 |

批次大小是另一个参数：`[SN Batch Query Batch Size]`，缺省 200，范围 1~500。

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

### 正式库（已部署 ✅ 2026-12-03）

总装正式库账号权限已放开，**已由本会话按四步顺序执行完毕**，不需要业务侧再手工跑：

| 顺序 | 文件 | 结果 |
|---|---|---|
| 1 | `SnBatchQuery_SnStage_MTable.sql` | committed，建出 `dbo.SnBatchQuery_SnStage` |
| 2 | `SnBatchQueryDoMethod.sql` | committed，`SnBatchQueryDoMethod` / `SnBatchQuery_SiteList` / `SnBatchQuery_StageSN` 三个过程就位 |
| 3 | `sn_batch_query_page.sql` | committed，页面件就位（幂等脚本） |
| 4 | `var/tmp_sn_script_load.ps1 -Env zongzhuang-mes-prod` | `updated rows: 1`，对象体 **26488 字符**（不是 27 占位符） |

部署后核验结果（正式库直查）：

| 项 | 期望 | 实际 |
|---|---|---|
| `sys.objects` | 3~4 个对象 | `SnBatchQuery_SnStage`（表）、`SnBatchQueryDoMethod`、`SnBatchQuery_SiteList`、`SnBatchQuery_StageSN` ✅ |
| `MESTxnObject` | 1 行 | `SnBatchQuery` = `MTO1000001B4`，`MESTxnObjectType='50'`，`IsRunObjectScript=1`，`LEN(ObjectScript)=26488` ✅ |
| `SysPlugIn` | 1 行 | `SNBQ` = `SPI10000035L`，`PluginFileName='PluginMESStaticTxn.dll'`，`IsActivity=1` ✅ |
| `SysParameter` | 2 条 | `[SN Batch Query Batch Size]`=200、`[SN Batch Query Sites]`=深圳 ✅ |
| `SysText` | 24 条 | 全部 `Text1 LIKE 'SnBatch%'` 命中 ✅ |
| 参数行 | 7 条 | `SnBatchExcelPath`/`SnBatchSnList`/`SnBatchSiteFilter`/`SnBatchResultList`/`SnBatchColIndex`/`SnBatchSnChunk`/`SnBatchRunToken`，逐列查无 NULL ✅ |
| 方法行 | 6 条 | `SnBatchSelectExcel`/`SnBatchQueryStart`/`SnBatchStageSN`/`SnBatchRunQuery`/`SnBatchExportExcel`/`SnBatchClearQuery`，逐列查无 NULL ✅ |
| 链接服务器 | 越南+墨西哥 | `sys.servers` 有 `10.254.2.39`（越南 OrBitXIZC）、`10.250.9.38`（墨西哥 TV），SQLNCLI ✅ |

⚠️ **部署后仍要做**：
1. 跨站开关：`[SN Batch Query Sites]` 正式库现值 `深圳`，要一次查三地改成 `深圳,越南,墨西哥`（**是否开待业务侧定**）。
2. 客户端验收：正式库页面件与测试库**不同源**（测试库那份只用于验证），需在客户端打开 `SNBQ` 页面实测选 Excel → 批量查询 → 导出回填。
3. 客户端传参上限仍未定论：分批已绕开，但客户端每批传 50 条是否稳定需现场跑。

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

### 正式库（已部署 ✅ 2026-12-03，见上文「正式库」节）

下面这段命令是当时的执行记录，**已跑完，保留作重跑参考**：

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

**权限（已解决）**：`AIAssistant` 原无 CREATE PROCEDURE / ALTER 权限（12-02/12-03 两次 DryRun 报「对数据库 'OrBitXIZC' 中的 'CREATE PROCEDURE' 权限不足」）。**2026-12-03 权限已放开**，四步部署全部由本会话执行完毕，DryRun 通过后正式提交。

页面件**最终要在正式库做**，测试库与正式库页面件不同源（测试库那份只用于客户端验证）—— 正式库那份已于 2026-12-03 建好。

## 页面布局

| 控件 | 位置 |
|---|---|
| `SnBatchExcelPath`（Excel 路径） | X=5, Y=5 / 控件 Y=22，宽 430 |
| `SnBatchSiteFilter`（查询站点） | X=450, Y=5 / 控件 Y=22，宽 200 |
| 三个按钮 | Y=58，X=5 / 135 / 265，宽 120 高 25 |
| `SnBatchResultList`（网格） | 标题 Y=95，控件 Y=120，高 620 宽 1600 |

⚠️ 初版按钮放在 `Y|115`，而网格控件是 `Y|85` 高度 400（覆盖 85~485），**按钮被网格控件整个盖住看不见**。已改为按钮单独一行 `Y|58`、网格下移到 `Y|120`。改坐标时注意别让网格盖住按钮。

**网格拉满**：`ObjectScript.cs` 的 `ScriptLoad()` 里挂了 `Scripter.MESTxnPanel.Resize += pan_Resize`，`FitGrid()` 把网格宽高设成「面板剩余空间」，窗口拉大网格跟着长。DB 里的 `SizeHeight|620`/`SizeWidth|1600` 只是初始值。

## 客户端怎么打开（菜单入口）

### 现状
`SNBQ` 插件**还没有 `SysMenu` 菜单行**（已查证：测试库 `SysMenu` 里按 `PluginCommand='SNBQ'` 查 → 0 行）。所以客户端**不会**在业务菜单树里出现这个入口，只能从「事务插件 / 动态事务」那种通用列表里打开 —— 这就是「打开的是动态事务对象，不是静态的」的原因。

### 静态事务 vs 动态事务（客户端怎么区分）
| | 静态事务（我们要的） | 动态事务 |
|---|---|---|
| 客户端入口 | **业务菜单树里的固定菜单项** | 「事务插件」通用列表里现选现开 |
| 菜单行 | `SysMenu` 里要有指向本插件的行 | 不需要 |
| 对象 | `MESTxnObject` + `PluginMESStaticTxn.dll` | 同左，但无菜单行 |

**对象本身已经是静态事务**（`MESTxnObject` + `PluginMESStaticTxn.dll` + `PluginType=1` + `MESTxnObjectType=50`），缺的只是菜单行。

### 为什么脚本造不出菜单行
`SysMenu.AccessList` 是 varbinary(5000) **加密签名**（既有行每条哈希都不同，28~36 字节不等），客户端拿它做权限校验。**脚本无法生成**，只能业务侧在客户端手工挂。

### 业务侧要做的（客户端操作，脚本做不了）
1. 客户端「事务插件 / 插件管理」里找到 `SNBQ`（插件名「SN批量查询MES并回填Excel」）
2. 挂到合适的业务菜单组下（参考同类插件所在的组，如 `A.ASSY`、`L4.ASSY(TV)`、`70.售后查询组`）
3. 分配可见权限（`AccessList` 只能客户端生成）
4. **重新登入客户端**

挂好后，菜单树里会出现固定入口，不再走动态事务的通用入口。

### 临时验证办法（不等菜单）
当前可以直接从客户端的「事务插件」通用列表里选 `SN批量查询MES并回填Excel` 打开 —— 页面本身（Excel路径、查询站点、查询结果网格）是正常的，只是入口位置是动态列表。

## 客户端要手工做的步骤

1. **写入 ObjectScript**：本目录 `ObjectScript.cs` 是脚本源码。服务端没有脚本编译校验，要用脚本把它写进 `MESTxnObject.ObjectScript`：
   ```bash
   powershell -NoProfile -ExecutionPolicy Bypass -File var/tmp_sn_script_load.ps1 -Env zongzhuang-mes-test
   ```
   正式库同样处理（把 `-Env` 换成 `zongzhuang-mes-prod`）。**写完用 `SELECT LEN(ObjectScript) FROM MESTxnObject WHERE MESTxnObjectName=N'SnBatchQuery'` 确认不是 27（占位长度）。**
2. **重新登入客户端**：页面件与脚本改完要重新登入才生效。
3. **菜单与权限**：见上一节，业务侧在客户端手工挂菜单、分权限。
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
| ObjectScript 写入 | `MESTxnObject.ObjectScript` = 源码 | ✅ 测试库已写入（18436 字符），重跑页面脚本不再冲掉 |
| 结果集字段 | 结果集有哪些列，网格就带出哪些列 | ✅ 已扩到 15 列（对齐 ASQU 报表），实测带出工单号/产品/批号/工序/采集项/采集值/操作员 |
| 网格拉满 | 跟随面板尺寸 | ✅ `Resize` 事件 + `FitGrid()` |
| ObjectScript 编译 | 用客户端本机真 DLL 离线编译 | ✅ **零错误**（csc.exe + 响应文件） |
| ObjectScript 客户端执行 | 反射调 `OrBitScript.OrBitAPI.ScriptExecute` 实跑 | ✅ `obj=ScriptProj.OrBitClass`，实例化成功 |
| 页面布局 | 按钮不被网格遮挡，控件坐标不重叠 | ✅ 已修（按钮原本被网格盖住），测试库已更新 |
| 菜单入口 | `SysMenu` 里有 `SNBQ` 的菜单行 → 客户端走静态事务入口 | ⛔ **没有菜单行**，只能从「事务插件」通用列表进（动态入口）。`AccessList` 加密，脚本造不出，**交业务侧客户端手工挂** |
| 存储过程规则自查 | 对照 `stored-procedure-rules` 逐条：无显式事务、TRY/CATCH 写 `SqlProcedureIssueLog`、返回 0/-1、`ServerMessage:` 前缀、空壳+ALTER、临时表用完清理、无 `SELECT *`、变量先清空再赋值 | ✅ 已补齐（原缺：临时表未 DROP、CTE 用了 `r2.*`、站点变量未先清空） |
| 过程跑通 | 测试库：`515C55860M06` → 订单号 2010142773 / 数量 1904 / 线体 Z301 / 时间 2024-08-26 15:03:03 / 命中；未命中 SN 标「未查到」 | ✅ 已验（测试库） |
| 分批 | 批大小 200；5 条批大小=2 分 3 批全部命中无重复；400 条真实批号分 2 批全部返回无超时 | ✅ 已验（测试库） |
| 站点开关 | 参数缺省时只查本库；改成 `深圳,越南,墨西哥` 后跨库才生效 | ✅ 已验（测试库：参数 `深圳` → 下拉只有 ALL/深圳；改成三地 → 下拉出 4 项；改回 `深圳`） |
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
- 网格列名 → SysText 表头的对应关系（列名 `SnBatchSN` 等）未在客户端验证。
- 临时脚本 `var/tmp_sn_batch_query_test.ps1`（调过程回归）、`var/tmp_sn_page_check.ps1`（查页面件状态+查 NULL）、`var/tmp_sn_script_load.ps1`（写 ObjectScript）、`var/tmp_sn_siteconfig.ps1`（改站点开关）、`var/tmp_sn_setbatch.ps1`（改批次大小）、`var/tmp_sn_sitelist_test.ps1`（查下拉值列表）、`var/tmp_sn_errlog.ps1`（查错误日志）、`var/tmp_sn_index_check.ps1`（查索引）、`var/tmp_sn_stress2.ps1`（400 条压测）、`var/tmp_sn_text_conflict.ps1`（查命名冲突）保留在 `var/`（已 gitignore），可作回归工具。

### 客户端脚本：已在真实客户端引擎验证 ✅

不只是能编译 —— **直接调客户端自己的 `OrBitScript.OrBitAPI.ScriptExecute` 跑通了**：

```
RESULT: OK  err=  obj=ScriptProj.OrBitClass
```

（`var/tmp_compile3/probe_script.cs` 就是这个探针，反射调 `OrBitScript.dll` 里的 `ScriptExecute(CSScript, ScriptImportDll, out err, out obj, isFM40)`。）

⚠️ `ScriptImportDll` 必须传 `Microsoft.Office.Interop.Excel.dll`（就是 `MESTxnObject.ScriptImportDll` 那个值），否则报「命名空间 Microsoft 中不存在 Office」。

### ⭐ 客户端报错「字符串的长度不能为零」的真正原因

报错栈：`RuntimeAssembly.GetType("")` → `CreateInstance` → `ScriptExecute`。

**不是脚本内容的问题，是 DB 里的 `ObjectScript` 被覆盖成了占位注释。**
`sn_batch_query_page.sql` 的 Step 7 原本无条件 `UPDATE ObjectScript = N'/* 见交付目录 ObjectScript.cs */'`（27 字符），**每次重跑页面件脚本都会把真脚本冲掉**。客户端拿到 27 字符注释 → 编译不出类型 → 取到空类型名 → 抛这个异常。

已修：Step 7 改成**只在 `ObjectScript` 为空时才填占位**，UIStyle 照旧更新。以后重跑页面件脚本不会再冲掉脚本。

**排查这类问题的顺序**：先查库里 `ObjectScript` 的实际长度（`SELECT LEN(ObjectScript) FROM MESTxnObject WHERE MESTxnObjectName=N'SnBatchQuery'`），别先怀疑脚本内容。

### 客户端脚本：修过的编译错误（11 处）

| # | 报错 | 原因 | 改法 |
|---|---|---|---|
| 1 | `"UltraGrid" 不包含 "Columns" 的定义` | `UltraGrid` **没有** `Columns` 属性 | 改 `grid.DisplayLayout.Bands[0].Columns` |
| 2 | `col.Caption.Text` | `Caption` 是 string 不是对象 | 改 `col.Header.Caption` |
| 3 | `Application` 二义性 | `Windows.Forms` 与 `Excel` 同名 | Excel 走别名 `using Excel = Microsoft.Office.Interop.Excel;` |
| 4 | `Missing` 不在上下文中 | 客户端编译器不吃 `using System.Runtime.InteropServices;` | 全部去掉 `Missing`，`Workbooks.Open(fileUrl)`、`Close(false)` 走默认参数 |
| 5 | `XlFileFormat` 无 `xlOpenXMLWorkbook` | 客户端那份是旧 PIA，枚举没这个成员 | 直接写数字 `SaveAs(outPath, 51)` |
| 6 | `SelectExcel` 未定义 | 改名后调用点漏改 | 改 `SnBatchSelectExcel()` |
| 7 | `object` 无法转 `Excel.Worksheet` | `book.Worksheets[1]` 返回 object | `as Excel.Worksheet` + 判空 |
| 8 | `object` 无 `Text`/`Value2` | 旧 PIA 的 `Cells[r,c]` 返回 object | 加辅助方法 `Cell(sheet,row,col)` 返回 `as Excel.Range` |
| 9 | 导出全空（逻辑错） | 网格表头是 SysText 翻译的中文，只按英文 Key 匹配必然取不到 | `GetCellText(row, 英文Key, 中文表头)` 两个都匹配 |
| 10 | `UsedRange.Rows.Count` 不是末行号 | UsedRange 可能不从 A1 起 | 改 `UsedRange.Row + UsedRange.Rows.Count - 1`（列同理） |
| 11 | `SetParameterValue("SnRowCount", …)` 报参数不匹配 | 页面上没这个参数 | 删掉该行 |

**经验**：客户端脚本别用 `Missing`、别用 Excel 枚举成员、别直接 `sheet.Cells[r,c]` —— 客户端那份 PIA 是旧的。

### 离线编译（不跑客户端也能验）

```bash
CLIENT="C:/Program Files (x86)/OrBit Systems Inc/OrBit-Browser Pro"
csc.exe @build.rsp    # 必须用响应文件，Git Bash 下 /nologo /r: 会被当路径
```

`build.rsp` 引用（缺一不可，基程序集 `Infragistics2.Win.v9.1.dll` 最容易漏）：

```
/r:".../Infragistics2.Win.v9.1.dll"            ← 基程序集，漏了报 CS0012 一串
/r:".../Infragistics2.Win.UltraWinGrid.v9.1.dll"
/r:".../Infragistics2.Shared.v9.1.dll"
/r:".../Infragistics2.Win.Misc.v9.1.dll"
/r:".../Infragistics2.Win.SupportDialogs.v9.1.dll"
/r:".../Infragistics2.Win.UltraWinEditors.v9.1.dll"
/r:".../OrBitScript.dll"
/r:".../Microsoft.Office.Interop.Excel.dll"
/r:System.dll /r:System.Data.dll /r:System.Drawing.dll /r:System.Windows.Forms.dll
```

## 正式库部署交付包（2026-12-03 复验后新增）

> ✅ **状态更新（2026-12-03 晚间）**：正式库 DDL 权限已放开，本会话已按四步顺序部署完毕并核验（详见上文「正式库（已部署 ✅）」节）。下面的交付包保留作重跑 / 复核参考。

初版复验时正式库 `AIAssistant` 账号无 CREATE PROCEDURE 权限（DryRun 报「对数据库 'OrBitXIZC' 中的 'CREATE PROCEDURE' 权限不足」），当时正式库 0 部署，因此准备了给业务侧 / DBA 用 SSMS 执行的交付包，放在 `deploy/`：

| 文件 | 作用 |
|---|---|
| `deploy/DEPLOY-正式库.md` | 一页纸：执行顺序、成功判据、回退、菜单挂载、验收步骤 |
| `deploy/03_object_script.sql` | 把 `ObjectScript.cs` 写进 `MESTxnObject.ObjectScript`（**由脚本生成，勿手改**） |
| `deploy/build_object_script_sql.py` | 从 `ObjectScript.cs` 重新生成 `03_object_script.sql`（改脚本后必须重跑） |

存储过程与页面件不复制副本，仍是上级目录那两个文件（`../SnBatchQueryDoMethod.sql`、`../sn_batch_query_page.sql`），避免两份 SQL 走样。

### 2026-12-03 本轮复验结果

| 项 | 结果 |
|---|---|
| 正式库 DryRun 建过程 | ❌ 仍报 CREATE PROCEDURE 权限不足（与 12-02 一致，权限没放开） |
| 正式库落地情况 | ❌ `sys.objects` 查 0 行，完全未部署 |
| 测试库 ObjectScript | ✅ 已按当前 `ObjectScript.cs` 重写，库内长度 18224 字符（非 27 占位符） |
| 离线编译 | ✅ 零错误（csc + 响应文件，引用客户端真 DLL，产出 ObjectScript.dll） |
| 客户端传参上限 | ⚠️ 仍未解：400 条 SN（≈7KB）经客户端参数只回 236 行，100 条安全。原因在客户端传参层，DB 侧改不动；大批量需客户端分批调用或服务端直连 |

## 操作流程改造（2026-12-03）：选文件不取数，点查询才分批查

用户要求改成两步：**导入文件时不读数据**，**点「批量查询」时才分批查**。改造后顺带解决了上面那条「客户端传参上限」。

### 新流程

```
[选择Excel]  → 只记文件路径（不打开、不读、不解析）
[批量查询]  → 客户端读 Excel 的 SN 列
             → 每 50 条一批，调服务端 SnBatchQuery_StageSN 落到暂存表
             → 全部送完后用同一批次令牌调 SnBatchRunQuery
             → 服务端一次取走全部 SN 查询，网格一次刷出全部行，查完清空暂存表
[导出回填Excel] → 不变
```

### 改动清单

| 层 | 文件 | 改动 |
|---|---|---|
| 表 | `SnBatchQuery_SnStage_MTable.sql`（新） | 暂存表 `dbo.SnBatchQuery_SnStage`：批次令牌 + SN + 序号 + 时间，日志表分支（IDENTITY 主键，不登记元对象、不建序列），索引 `IX_SnBatchQuery_SnStage_Token` |
| 过程 | `SnBatchQueryDoMethod.sql` | ①主过程新增 `@SnBatchRunToken`：非空时从暂存表取 SN，查完按令牌清空；空时走原一次性传参（保留兼容）②新过程 `dbo.SnBatchQuery_StageSN`（分批落暂存、2 小时残留清理、同令牌同 SN 去重） |
| 页面件 | `sn_batch_query_page.sql` | 新增参数 `SnBatchSnChunk`（隐藏）、`SnBatchRunToken`（隐藏）；新增方法 `SnBatchQueryStart`（可见按钮「批量查询」，逻辑在脚本）、`SnBatchStageSN`（隐藏，走 `SnBatchQuery_StageSN`）；`SnBatchRunQuery` 改为隐藏服务端方法，`TxnParameter` 改 `SnBatchRunToken,SnBatchSiteFilter`；方法序号 10~15；SysText 补 4 条 |
| 客户端 | `ObjectScript.cs` | `SnBatchSelectExcel` 只存路径；新增 `SnBatchQueryStart`（读 Excel→探测 SN 列→每 50 条一批调 `SnBatchStageSN`→最后调 `SnBatchRunQuery`）；导出逻辑不变 |

### 状态

- 离线编译：**零错误**（csc + 客户端真 DLL）。
- 测试库：暂存表 + 三个过程 + 页面件 + ObjectScript（20108 字符）**已部署**。
- ✅ **端到端回归通过**（2026-12-03，测试库）：100 条 SN 分 2 批（50+50）送暂存 → 暂存表 100 行 → 一次查询返回 **100 行、命中 100、0.4 秒、24 列**（10 固定 + 14 采集项）→ 查完暂存表自动清空（0 行）。
  - 上一轮回归失败是**验证脚本**的锅：sample CSV 每行是 `SN,备注`，整行取值带逗号被过程的字符集过滤（只允许 `A-Za-z0-9-.`）全部剔除 → 暂存 0 行、查询走「没有有效的 SN」早退。脚本改成按逗号取第一列后即通过（`var/tmp_sn_stage_test.ps1`）。
- 正式库部署包同步更新：`deploy/DEPLOY-正式库.md` 的执行顺序加了「先建暂存表」这一步（4 步），`deploy/03_object_script.sql` 已按新脚本重新生成。

## 导出字段自选（2026-12-03）

点「导出回填Excel」时，先弹一个**字段选择窗**：列出网格的全部列（固定列 + 各采集项列，表头是 SysText 翻译的中文），带**全选 / 全不选 / 反选 / 确定导出 / 取消**。

| 行为 | 说明 |
|---|---|
| 选中的列 | 按网格顺序连续写到原 Excel 右侧新增列（列数 = 勾选数，不再是全部列） |
| 表头 | 只写勾选列的表头 |
| 未命中的行 | 在**勾选出来的「状态」列**写「未查到」；没勾状态列就不写（旧版是固定写最后一列） |
| 文本格式 | 勾选列先设 `NumberFormat="@"` 再写值，纯数字采集值不会变 `2.01E+15` |
| 点取消 | 不导出，提示「已取消导出」 |
| 宿主不允许自绘窗体 | 弹窗异常时**自动退回全选导出**，不中断（catch 兜底） |

实现只在客户端脚本（`ObjectScript.cs`），服务端不动：新增 `PickExportColumns()` + `OnExportAll/OnExportNone/OnExportInvert/OnExportOk/OnExportCancel` 五个事件处理（老版 C# 编译器不吃 lambda，事件一律挂具名方法）。

离线编译**零错误**；测试库 ObjectScript 已重写（脚本长度随改动增加），`deploy/03_object_script.sql` 已重新生成。

## 插件多语言翻译（2026-12-03 补，2026-12-04 更正关联键）

客户端插件管理页底部「插件多语言翻译」区读 `SysText` 里 **`TextModule = SysPlugIn.PluginId`（插件主键）** 那一行 ——
口径来自 `dbo.SysPluginMainView` 源码：`LEFT OUTER JOIN SysText ON SysPlugIn.PluginId = SysText.TextModule`。
不是 `PluginName`、不是 `PluginDescription`、不是元对象名。

| 日期 | 用的关联键 | 结果 |
|---|---|---|
| 2026-12-03 | `TextModule = PluginName`（`STX10000BA5S`） | 关联键错，客户端读不到 |
| 2026-12-04 | **`TextModule = PluginId`** | ✅ 正式库 `SPI10000035L`、测试库 `SPI100000368` 各插一行，三列写全 |

| TextModule | Text1（英文） | Text2（简） | Text3（繁） |
|---|---|---|---|
| `SPI10000035L`（正式）/ `SPI100000368`（测试） | SN Batch Query MES and Backfill Excel | SN批量查询MES并回填Excel | SN批量查詢MES並回填Excel |

- 修复脚本：`deploy/fix_plugin_multilang.sql`（幂等：按 `PluginCommand` 查主键，不存在则 INSERT、存在则 UPDATE）
- 主键用 `NEWID()` 派生，**不用 `SysTextSaveModuleValue`**（它内部取号序列落后，会撞已有行主键）
- 同一段逻辑已折进 `sn_batch_query_page.sql` 的 Step 6，重跑部署不会再掉
- 旧的两行（`TextModule='SN批量查询MES并回填Excel'` 和 `TextModule='SnBatchQuery'`）保留未删：前者是关联键错的死行，后者是对象标题用的
- 其它插件的历史欠账清单见 `tasks/jiban-mes-prod/dev/smt-kitting-release-gate/config/PLUGIN-MULTILANG-BACKLOG.md`

## 站点选择改为三个勾选框（2026-12-04，已上总装正式库）

页面不再用单选下拉，改成三个 `DataType='B'` 勾选框：**深圳TV / 墨西哥TV / 越南TV**。

### 正式库现状（已核验）

| 项 | 值 |
|---|---|
| 参数 | `SnBatchChkSZ`(B, seq 08, 默认 '1') / `SnBatchChkMX`(B, seq 09, 默认 '0') / `SnBatchChkVN`(B, seq 10, 默认 '0') |
| 旧下拉 | `SnBatchSiteFilter` 行保留但 `IsHidden=1`（`ClearQuery` 方法还引用它） |
| 方法 `SnBatchRunQuery` | `TxnParameter = 'SnBatchRunToken,SnBatchChkSZ,SnBatchChkMX,SnBatchChkVN'` |
| 过程签名新增 | `@SnBatchChkSZ/@SnBatchChkMX/@SnBatchChkVN NVARCHAR(10) = NULL`（收在 3 个业务参数之后） |
| SysText | `SnBatchChkSZ`→深圳TV、`SnBatchChkMX`→墨西哥TV、`SnBatchChkVN`→越南TV |
| `[SN Batch Query Sites]` | 正式库已改成 `深圳,越南,墨西哥`（原来只有 `深圳`） |

### 口径

1. **勾选框为准（且总闸放行）**：勾了就查该站点。三个都没勾 → 过程直接回空 + 提示「请至少勾选一个查询站点」，不发跨库 SQL。
2. **勾选值解析**：客户端可能给 `1`/`true`/`True`/`0`/`''`/`NULL`；`0`/`false`/`no`/`n`/空 = 未勾，**其余非空一律当已勾**（防客户端编码差异漏查）。
3. **新旧分流**：靠批次令牌判断是否新页面（`@SnBatchRunToken` 非空 = 新页面）——老调用方（直接调过程、旧一次性传参）没令牌，走旧的 `[SN Batch Query Sites]` 口径，行为不变。
4. **第二道保险仍在**：链接服务器不在本库 `sys.servers` 里 → 该站点跳过（不标「查询失败」）。
5. **勾选与总闸的关系（2026-12-04 改成取交集）**：`Enabled = 总闸放行 AND 勾选框`。
   总闸 `[SN Batch Query Sites]` 管「这个环境允许查哪些站点」，勾选框管「这次查哪些」。
   正式库总闸是 `深圳,越南,墨西哥`，两边一致；**测试库总闸是 `深圳`，勾了墨西哥/越南也不发跨库 SQL**
   （测试库那条 `10.250.9.38` 链路登录是坏的，原来勾了会整批刷「查询失败」）。
   老调用方（没传勾选框、没令牌）仍只看总闸，行为不变。

### 兼容

- 过程新增参数全部带 `= NULL` 默认值，老调用方不受影响。
- 页面件脚本幂等可重跑；`sn_batch_query_page.rollback.sql` 已补删三个勾选参数行。

## 菜单挂载：TV 品质查询（2026-12-04，已上总装正式库）

### 结论：AccessList 不是「脚本造不出」，走标准 SaveData 就行

之前 `dev-plugin` 技能里写「静态事务的 `SysMenu.AccessList` 是加密签名，脚本不插，交客户端」——**这条对静态事务不准确**。

查证：正式库 `dbo.SysMenuSaveData` 的 `@AccessList` 收的是**明文**（NVARCHAR），过程内部调 `dbo.fn_EncryptString(@AccessList)` 加密后写 `SysMenu.AccessList`。
反解也成立：`dbo.fn_DecryptString(m.AccessList)` 能读回明文。

- `B.Inquiry` 组里 19 条菜单行的明文 AccessList 全是 `(0)`
- 长 AccessList 形如 `-(COLS)-(DYZBH)…[-1][-3]…`（报表类才有，几十~几百个权限码）

**结论**：菜单行可以脚本插，走 `SysMenuSaveData` 即可，不用交客户端手工挂。命名冲突检查（PlugInId + MenuGroupId 已有行）由过程自己判。

### 已发布内容

| 项 | 值 |
|---|---|
| 菜单行 | `SMU10000066H` |
| 菜单组 | `SMG100000101` = `B.Inquiry`，归属用户组 `SUG1000000X6` = **TV 品质查询** |
| 插件 | `SPI10000035L` = `SNBQ`（`PluginType=1`，`PluginMESStaticTxn.dll`） |
| MenuSequence | `22`（21=基板生产记录查询，23 空，无冲突） |
| AccessList | 明文 `(0)`，与本组其它行一致 |

⚠️ **同名菜单组要认准**：`B.Inquiry` 这个名字有多个 MenuGroupId，靠 `SysMenuGroup.UserGroupId` 区分：
- `SMG100000101` → `SUG1000000X6` = **TV 品质查询** ← 本次用的
- `SUU10000023Q` → `SUG1000000YE` = TV 通用查询组
- `SUU10000025T` → `SUG1000000YF` = AV 业务通用查询组
- `SUU10000086O` → `SUG10000025Z` = 异常数据获取系统维护

### 发布脚本

`deploy/add_menu_tv_quality.sql`（幂等，可重跑）：走 `SysMenuSaveData`，`@I_ParentPKId='SMG100000101'`，`@AccessList=N'(0)'`。
MenuId 由 `SysGetObjectPKId 'SysMenu'` 实时取，不硬编码。

### 静态事务挂菜单的前提（已满足）

| 前提 | 值 |
|---|---|
| 插件类型 | `PluginType=1` + `PluginMESStaticTxn.dll`（正式库已有 10+ 条同类菜单行） |
| 对象绑定串 | `SysPlugIn.PluginParameter = '[MESTXN:SnBatchQuery][N]'` |
| 参数映射行 | `SysParameter '[MESTXN:SnBatchQuery][N]'` = `SnBatchQuery`（`SPR100000461`）✅ |


## 跨库查询卡死 —— 已修复（2026-12-04）

见 `CROSSSITE-PERF.md`（完整诊断与测试步骤）。

**已修复并部署到总装正式库，三地实测通过**（3 条 SN 合计 **2.95 秒**，全部命中，无异常日志）。

### 三个坑（都实测定位）

| # | 坑 | 现象 | 解法 |
|---|---|---|---|
| 1 | 窗口函数跨库下推不了 | `ROW_NUMBER() OVER (PARTITION BY ...)` 把远端整批行拉回本地排序。越南 1 条 SN **4.15 秒**，100 条×2 站×2 批 ≈ **800 秒** → 卡死 | 查询搬进**远端存储过程** `proc/SnBatchQuery_Remote.sql` |
| 2 | `INSERT...EXEC` 触发分布式事务 | `INSERT INTO #t ... EXEC [远端].过程` 两地都报 **7391**（要为 INSERT 开事务 + 远端目标 → 提升分布式事务，而深圳↔越南/墨西哥 MSDTC 不通）。直连 `EXEC` 两地都通 | 改用 `INSERT ... SELECT * FROM OPENQUERY(链路, 'EXEC ...')`，不开事务 |
| 3 | `FOR XML PATH` 把换行编码成 XML 实体 | SN 清单里换行变成 `&#x0D;`，远端按 `CHAR(10)` 切不开 → 墨西哥报 **7357** | 用 `FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)')` 取解码后原文 |

> 坑 2 排查中曾误判「调用方有活动事务」是主因（pymssql 隐式事务确实会触发 7391），
> 但实测 `@@TRANCOUNT = 0` 时 `INSERT...EXEC` 照样 7391 —— 真因是模式本身。

### 落地文件

| 文件 | 部署到 | 说明 |
|---|---|---|
| `SnBatchQueryDoMethod.sql` | 总装正式库（已 `committed`） | 远端站点分支改 OPENQUERY；本地深圳分支原样保留 |
| `proc/SnBatchQuery_Remote.sql` | 越南 `OrBitXIZC` + 墨西哥 `TV`（均已 `committed`） | 同一份脚本，采集项名用 `@ItemName` 传；**过程内用表变量不用临时表**（表变量不支持 `WITH(NOLOCK)`） |

### 当前状态（2026-12-04）

正式库跨站总闸 `[SN Batch Query Sites]` = **`深圳,越南,墨西哥`**，常开。
三个库都由 OrBit 侧维护，不分地区，`SnBatchQuery_Remote` 长期留在越南/墨西哥库。

失败兜底：站点查询失败由既有 `TRY/CATCH` 兜住 → 该站点本批未命中的 SN 标「查询失败」，不影响其它批次/站点，
异常写 `SqlProcedureIssueLog`，`ParamBrief` 带 `TranCount=`（`>0` 说明客户端自己包了事务，
那时得让 DBA 关掉链路的 `remote proc transaction promotion`）。

## 全部优化 + 墨西哥整机批号修复（2026-12-04，已部署，客户端已实测）

### 1. 性能与健壮性优化（详见 `OPTIMIZE-REVIEW.md`）

| 层 | 改动 |
|---|---|
| 服务端 | 第 1 段 B 的 `ROW_NUMBER()` 从 P0 表 `DataChainAssembly` 挪到临时表 `#Seed`，不再在 P0 表上排序 |
| 服务端 | 没勾的站点 / 链接服务器不存在的站点，在拼字符串之前就跳过 |
| 服务端 | 订单数量改成 `OUTER APPLY` 按订单号走 `IX_OrderFieldSetting_SOName`，不再每批整表 `GROUP BY` |
| 服务端 | `#Base` 插入加 `NOT EXISTS` 兜底（历史 2627） |
| 客户端 | 三个按钮加运行中守卫（防 `DoEvents` 期间重入） |
| 客户端 | 重绑网格后回写 SysText 中文表头 |
| 客户端 | 快照跳过空行；完成判定改成 `done >= total`；OLEDB 连接 `try/finally` 关闭 |

客户端脚本离线编译零错误；`deploy/03_object_script.sql` 已重新生成。

### 2. 墨西哥/越南查不到整机批号（详见 `FIX-MX-LOTSN.md`）

**根因**：远端过程 `SnBatchQuery_Remote` 只有通道 B（采集项 SN），没有通道 A（`Lot.LotSN`）。
深圳本地两条都有，所以整机批号在深圳查得到、勾了墨西哥也只出「未查到」。

**改法**：两条通道合成一条动态 SQL（`UNION ALL`，通道 A 排序键前缀 `0`、通道 B 前缀 `1`，一个 SN 仍只锁一个批号）。

⚠️ **新坑 11514**：远端过程里的动态 SQL 必须保持 `INSERT INTO @HitLot … EXEC sys.sp_executesql` 形状。
写成裸 `EXEC sys.sp_executesql` 或拆成两条，深圳侧 `OPENQUERY` 探测元数据就报
11514「无法确定元数据，因为过程…包含动态 SQL」，整站变「查询失败」。

### 3. 导出选路径 + 结果汇总（2026-12-04，客户端）

| 改动 | 说明 |
|---|---|
| 导出可选路径 | 点【导出回填Excel】→ 选字段 → **弹保存框选路径**（默认原文件旁边 `xxx_回填.xlsx`，可改目录和文件名）。扩展名不是 `.xlsx` 会自动补；不允许存回原文件（会写坏）；弹窗不可用时退回默认路径 |
| 结果汇总 | 全部跑完弹窗 + 提示条 + 页面进度参数都显示：`深圳 N 成功，墨西哥 N 成功，越南 N 成功，未查到 N（查询失败 N）（共 N 个 SN）`。「成功」= 状态「命中」，站点取 `SnBatchSite` 列；首发即止下各地成功数相加 = 命中总数 |

客户端脚本离线编译零错误；`deploy/03_object_script.sql` 已重新生成；正式库、测试库 ObjectScript 均已写入（39509 字符）。

### 4. 回归（总装正式库，autocommit 直连）

| 用例 | 结果 |
|---|---|
| 只勾墨西哥：板 SN + 2 条整机批号 | 3 条全命中，0.78 秒 |
| 三站全勾：各地 1 条 + 1 条不存在 + 1 条重复 | 4 行齐全、首发即止正常，2.95 秒 |
| 只勾越南 / 只勾深圳 | 各自命中，没勾的站点「未查到」，约 0.6 秒 |

客户端已实测通过；实测期间 `SqlProcedureIssueLog` 无新记录。

### 待确认

1. ~~越南的整机批号口径~~ —— ✅ 2026-12-04 已验：`sample_lot_300_明细.xlsx` 越南 100 个整机批号只勾越南跑，100/100 命中，3.11 秒。
2. ~~跨库少查多少没量~~ —— ✅ 2026-12-04 已量：`sample_lot_300_明细.xlsx` 300 条三站全勾、分 6 批（每批 50），**300/300 命中**，深圳/墨西哥/越南各 100 且与样例来源完全一致，日志无新记录。首发即止的效果：深圳查 300 条、墨西哥只查 200 条、越南只查 100 条（不剔命中的话墨西哥和越南各要查 300 条）。纯深圳批次 0.6～1.3 秒，含跨站的批次约 3 秒。
   **耗时**：客户端实测 300 条 **10 秒以内**；服务端直连脚本量到 17 秒（脚本每批 50 条是逐条 INSERT 进暂存表，客户端是一次 `SnBatchQuery_StageSN` 传一批，所以脚本偏慢，不代表客户端）。
3. 大批量耗时没实测（客户端每批 50 条，1000 条 = 20 批 × 2 次往返；按 300 条 10 秒内推算约半分钟）。
4. ~~测试库未同步~~ —— ✅ **2026-12-04 已同步**：过程、页面件、ObjectScript（36021 字符）都发到 `zongzhuang-mes-test`，总闸保持 `深圳`、不发跨库 SQL。测试库核验：勾三站跑 2 条 SN → 深圳命中、不存在的「未查到」（不是「查询失败」），1.04 秒。
   ⚠️ 测试库里**注册了** `10.250.9.38` 这条链路但登录失败（`用户 'Limh' 登录失败`），所以总闸必须一直是 `深圳`。
