# 交接提示词（复制到新窗口）

---

继续做**需求3：SN 批量查询 MES 并自动回填 Excel**。交付形态是 **MES 静态事务对象（PC 端）**，对象名 `SnBatchQuery`，插件命令 `SNBQ`。**不要改回本地脚本。**

**交付目录**：`tasks/zongzhuang-mes-prod/dev/sn-batch-query-excel/`
**先读**：`tasks/zongzhuang-mes-prod/dev/sn-batch-query-excel/README.md`（含口径、部署步骤、验收表、踩坑记录）、`PLAN.md`（口径与方案）、`PROMPT.md`（最初的交接）。
**技能**：`.claude/skills/dev-static-txn/SKILL.md`（+ `references/proc-interface.md`、`columns.md`、`templates.md`）、`.claude/skills/stored-procedure-rules/SKILL.md`、`.claude/rules/sql-query-safety.md`。

## 〇、2026-12-03 本轮复验（接手后先看这段）

> ✅ **2026-12-03 晚间更新：正式库权限已放开，四步部署已完成并核验通过，不要重跑部署。**
> 已建对象：表 `SnBatchQuery_SnStage`、过程 `SnBatchQueryDoMethod` / `SnBatchQuery_SiteList` / `SnBatchQuery_StageSN`、
> 对象 `SnBatchQuery`=`MTO1000001B4`（对象体 26488 字符）、插件 `SNBQ`=`SPI10000035L`、SysParameter 2 条、SysText 24 条、参数行 7 条、方法行 6 条（逐列查无 NULL）。
> 剩：跨站开关（`[SN Batch Query Sites]` 现值 `深圳`）与客户端验收。

| 项 | 结论 |
|---|---|
| 正式库权限 | ✅ **已放开**（原报「CREATE PROCEDURE 权限不足」，12-03 晚间已可提交） |
| 正式库落地情况 | ✅ **已部署**：四步（暂存表 → 存储过程 → 页面件 → ObjectScript）全部 committed 并查证 |
| 测试库 ObjectScript | ✅ 已按当前 `ObjectScript.cs` 重写，库内长度 **18224 字符**（非 27 占位符） |
| 离线编译 | ✅ **零错误**（csc + 响应文件，引用客户端真 DLL，产出 ObjectScript.dll） |
| 客户端传参上限 | ⚠️ 仍未解：400 条 SN（≈7KB）只回 236 行，100 条安全。原因在客户端传参层，DB 侧改不动 |
| **流程改造（12-03）** | ✅ 用户要求改成两步：**选文件不取数**、**点查询才分批查**。已落盘：暂存表 `SnBatchQuery_SnStage`（新 MTable）+ 过程 `SnBatchQuery_StageSN`（新）+ 主过程加 `@SnBatchRunToken` 分批模式 + 页面件加参数/方法 + 客户端 `SnBatchQueryStart`（每 50 条一批暂存，最后一次查询）。离线编译零错误；测试库已部署（页面件 committed、ObjectScript 20108 字符） |
| **分批链路回归** | ✅ **已通过**（2026-12-03，测试库）：100 条 SN 分 2 批（50+50）暂存 → 暂存表 100 行 → 一次查询返回 100 行 / 命中 100 / 0.4 秒 / 24 列 → 查完暂存表自动清空。上一轮失败是**验证脚本**取数方式有误（CSV 每行 `SN,备注`，整行取值被字符集过滤剔除），改按逗号取第一列后即通过 |
| sample 清理 | ⏸ Excel 进程仍开着（16 个），`~$*.xlsx` 锁文件与重复样例 `sample_sn_100_回填示例.xlsx` 待用户关 Excel 后删 |

**新增交付物**：正式库部署包 `deploy/` —— `DEPLOY-正式库.md`（业务侧/DBA 一页纸：执行顺序、判据、回退、菜单挂载、验收）、`03_object_script.sql`（由 `deploy/build_object_script_sql.py` 从 `ObjectScript.cs` 生成，勿手改）、生成脚本本身。存储过程与页面件仍是上级目录那两个文件，不复制副本，避免走样。

## 一、当前进度（都已落盘 + 已在测试库部署）

| 文件 | 状态 |
|---|---|
| `SnBatchQueryDoMethod.sql` | ✅ 宽表 PIVOT + 分批，测试库已部署并实测 |
| `sn_batch_query_page.sql` | ✅ 页面件，幂等可重跑，测试库已部署 |
| `sn_batch_query_page.rollback.sql` | ✅ 回退脚本 |
| `ObjectScript.cs` | ✅ 客户端脚本，**本地编译零错误**，已写入测试库（18224 字符） |
| `README.md` | ✅ 已更新 |
| `sample/sample_sn_100.xlsx` | ✅ 100 条 SN 的测试输入（Excel COM 生成，已回读验证） |
| `sample/sample_sn_100.csv` | ✅ 同上，UTF-8 with BOM |
| `sample/sample_sn_100_回填格式参考.xlsx` | ✅ 回填格式样例（26 列宽表，前 2 行真实数据） |

**测试库当前状态**：对象 `SnBatchQuery`(`MTO1000001B2`)、插件 `SNBQ`(`SPI100000368`)、SysParameter 3 条（`[MESTXN:SnBatchQuery][N]` / `[SN Batch Query Sites]`=深圳 / `[SN Batch Query Batch Size]`=200）、参数 5 行、方法 4 行 —— 逐列查**无 NULL**，页面脚本重跑幂等。

## 二、口径（已核实，不用重查）

- **结果集 = 宽表**：行 = SN，**列 = 采集项（`DataChainAssembly.ItemName`），值 = 采集值（`CollectSN`）**
  - 固定列（全英文列名 + SysText 中文表头）：`SnBatchSN` / `SnBatchOrderNo` / `SnBatchMOName` / `SnBatchOrderQty` / `SnBatchProductName` / `SnBatchLotSN` / `SnBatchLine` / `SnBatchTime` / `SnBatchSite` / `SnBatchStatus`
  - 动态列：每个采集项一列，列名就是采集项名（中文，不走 SysText）。深圳一个批号下 14 个：COF板/RFID/T-con板/WIFI板/快安卡/电源板/电源适配器/机身SN核对/解码板/左底座/遥控器/螺丝包/附件包/右底座
- **两条匹配通道**（都留着）：
  - A 整机批号口径：`Lot.LotSN = @SN AND LotStatus='1'`
  - B 采集项 SN 口径：`DataChainAssembly.CollectSN = @SN` 或 `LIKE '@SN/%'`（多码合一 `SN/工单号-序号`）→ 按「采集值前缀 = 输入 SN」分组取最早一条锁唯一批号
- 订单号 `MO.SOName`；**订单数量 `OrderFieldSetting.Quantity`**（不是 `MO.MOQtyRequired`）；工单号 `MO.MOName`；产品 `ProductRoot.ProductName`；批号 `Lot.LotSN`；线体 `Workcenter.WorkcenterName`；生产时间 `DataChainAssembly.AssemblyTime`
- 采集项名三地不同：深圳/墨西哥 `解码板`，越南 `一体板（解码板与电源板）`
- 三地：深圳本地 `dbo.*`；越南 `[10.254.2.39].OrBitXIZC.dbo.*`；墨西哥 `[10.250.9.38].TV.dbo.*`（深圳库里有这两个链接服务器，四部分名直连已实测通）

## 三、站点开关（测试/正式分开）

SysParameter **`[SN Batch Query Sites]`** 控制查哪几个站点，**缺省只查本库（深圳）**。测试库没有越南/墨西哥链接服务器，所以测试只查深圳 —— 符合用户要求「测试查当前的库，正式再考虑跨库」。

正式环境要跨库时：
```sql
UPDATE dbo.SysParameter SET ParameterValue = N'深圳,越南,墨西哥'
WHERE ParameterName = N'[SN Batch Query Sites]';
```

批次大小是另一个参数 **`[SN Batch Query Batch Size]`**，缺省 200，范围 1~500。

## 四、已踩过的坑（**别再犯**）

**SQL 侧**：
1. `DataChainAssembly` **自连接** → 优化器把 P0 亿级表当驱动表全扫 → **单条 SN 超 300 秒超时**。必须三段式：第1段取 LotId（走 LotSN/CollectSN 索引）→ 第2段按 LotId 等值查 → 第3段临时表上透视
2. SN 全拼进 `IN`/`OR` 列表 → **8623「查询处理器用尽了内部资源」**。必须分批（过程内批次循环，每批只拼本批 SN）
3. `LotId IN (上万个)` → 同样 8623。改用 `#HitLot` 临时表关联
4. `FOR XML PATH` 会把 `MAX(...)` 里的逗号转义成 `&#44;`（`CHAR(44)` 也一样）→ 拼出来语法错。改用 `WHILE` 循环逐个拼列定义
5. 本库是 **SQL Server 2016**，没有 `STRING_AGG`
6. 动态 SQL 里临时表别名 `s` 和远端表别名 `seed` 别混，前缀 OR 列表要写 `seed.CollectSN LIKE`
7. `#HitLot` 要带 `BatchNo`，第2段按 `h.BatchNo = @BatchNo` 取，否则每批重展开前面批次

**客户端脚本侧**：
8. `UltraGrid` **没有** `Columns` 属性 → 用 `grid.DisplayLayout.Bands[0].Columns`
9. `UltraGridColumn.Caption` 是 **string 不是对象** → 用 `col.Header.Caption`
10. `Application` 二义（Windows.Forms vs Excel）→ `using Excel = Microsoft.Office.Interop.Excel;`
11. 客户端编译器**不吃** `using System.Runtime.InteropServices;` → 别用 `Missing`，`Workbooks.Open(fileUrl)`、`Close(false)` 走默认参数
12. 客户端 Excel PIA 是**旧版**：`XlFileFormat` 没有 `xlOpenXMLWorkbook` 成员 → 直接写数字 `51`；`Cells[r,c]` 返回 **object** → 加辅助方法 `Cell(sheet,row,col)` 返回 `as Excel.Range`；`Worksheets[1]` 也要 `as Excel.Worksheet`
13. **`ObjectScript` 不能被页面脚本覆盖成占位符**！之前 Step 7 无条件 `UPDATE ObjectScript = N'/* 见交付目录 ObjectScript.cs */'`（27 字符），客户端编译失败报「字符串的长度不能为零」（`RuntimeAssembly.GetType("")`）。已改成**只在为空时才填**
14. **Excel 回填区必须先设 `NumberFormat="@"` 再写值**：纯数字的采集值（快安卡 `2010142773000001`、订单号 `2010142773`）会被当数值显示成 `2.01E+15`
15. **按钮不能被网格盖住**：网格控件 `Y=85` 高 400 会盖住 `Y=115` 的按钮。按钮单独一行 `Y=58`，网格下移 `Y=120`
16. 网格拉满：`Resize` 事件 + `FitGrid()`（照抄 `AccessoryBackspace` 的 `pan_Resize`）
17. 命名要避开库里已占用的 SysText：`ExportExcel`、`SnList` **已被别的对象占用** → 本功能全部加 `SnBatch` 前缀

**离线编译**（不用等客户端）：
```bash
CLIENT="C:/Program Files (x86)/OrBit Systems Inc/OrBit-Browser Pro"
csc.exe @build.rsp    # 必须用响应文件，Git Bash 下 /nologo /r: 会被当路径
```
`build.rsp` 要引用：`Infragistics2.Win.v9.1.dll`（**基程序集，漏了报一串 CS0012**）、`Infragistics2.Win.UltraWinGrid.v9.1.dll`、`Infragistics2.Shared.v9.1.dll`、`Infragistics2.Win.Misc.v9.1.dll`、`Infragistics2.Win.SupportDialogs.v9.1.dll`、`Infragistics2.Win.UltraWinEditors.v9.1.dll`、`OrBitScript.dll`、`Microsoft.Office.Interop.Excel.dll`、`System.dll`/`System.Data.dll`/`System.Drawing.dll`/`System.Windows.Forms.dll`

**用客户端真引擎验证脚本**（反射调 `OrBitScript.dll` 的 `OrBitAPI.ScriptExecute(CSScript, ScriptImportDll, out err, out obj, isFM40)`，`ScriptImportDll` 必须传 `Microsoft.Office.Interop.Excel.dll`）：
```
RESULT: OK  err=  obj=ScriptProj.OrBitClass
```

## 五、实测数据

- 单条 `515C55860M06`（深圳）：订单号 `2010142773`、工单号 `001010860021`、订单数量 `1904.00`、产品 `745AN26065817R101`、批号 `LMC1V1JA3400012`、线体 `Z301`、生产时间 `2024/8/26 14:22:56`、状态 命中，14 个采集项列全部有值
- 5 条 SN、批大小=2（分 3 批）：5 条全命中，无重复无遗漏
- **400 条真实批号、批大小=200（分 2 批）：全部返回，无超时**
- 100 条 SN：100 行、hit=100 / notfound=0 / failed=0、2.8 秒

## 六、待办（按优先级）

1. ~~**正式库部署（阻塞）**~~ —— ✅ **已完成（2026-12-03）**：权限已放开，四步已执行并核验（表 → 过程 → 页面件 → ObjectScript 26488 字符）。命令留档：
   ```bash
   # 1) 暂存表
   powershell -NoProfile -ExecutionPolicy Bypass -File scripts/proc_sql.ps1 -Env zongzhuang-mes-prod -Action put \
     -File tasks/zongzhuang-mes-prod/dev/sn-batch-query-excel/SnBatchQuery_SnStage_MTable.sql
   # 2) 过程（先 -DryRun 再正式）
   powershell -NoProfile -ExecutionPolicy Bypass -File scripts/proc_sql.ps1 -Env zongzhuang-mes-prod -Action put \
     -File tasks/zongzhuang-mes-prod/dev/sn-batch-query-excel/SnBatchQueryDoMethod.sql
   # 3) 页面件（必须过程先建好，脚本内会前置校验）
   powershell -NoProfile -ExecutionPolicy Bypass -File scripts/proc_sql.ps1 -Env zongzhuang-mes-prod -Action put \
     -File tasks/zongzhuang-mes-prod/dev/sn-batch-query-excel/sn_batch_query_page.sql
   # 4) 写 ObjectScript（服务端没有脚本编译校验）
   powershell -NoProfile -ExecutionPolicy Bypass -File var/tmp_sn_script_load.ps1 -Env zongzhuang-mes-prod
   ```
   顺序不能反：页面件脚本开头会检查 `dbo.SnBatchQueryDoMethod` 是否存在，过程没建好直接 `RAISERROR` 返回。

1b. **跨站开关（待业务侧定）**：`[SN Batch Query Sites]` 正式库现值 `深圳`（只查本库）。正式库 `sys.servers` 已确认有 `10.254.2.39`（越南 OrBitXIZC）、`10.250.9.38`（墨西哥 TV）两个链接服务器，开三地改成：
   ```sql
   UPDATE dbo.SysParameter SET ParameterValue = N'深圳,越南,墨西哥'
   WHERE ParameterName = N'[SN Batch Query Sites]';
   ```

2. **菜单入口**：`SysMenu` 里 `SNBQ` **没有菜单行**（查证过 0 行）→ 客户端只能从「事务插件」通用列表进（动态入口）。`SysMenu.AccessList` 是 varbinary 加密签名，**脚本造不出来**，必须业务侧在客户端手工挂菜单 + 分权限（参考同类静态事务插件所在的组：`A.ASSY`、`L4.ASSY(TV)`、`70.售后查询组`、`I.Tools`），然后重新登入。

3. **客户端实测**（用户会协助）：重新登入 → 选 `sample/sample_sn_100.xlsx` → 批量查询 → 看网格是否 100 行 × 24 列（10 固定 + 14 采集项）→ 导出回填，检查数字列没变科学计数。

4. **清理 Excel 锁文件**：`sample/` 下有 `~$*.xlsx`（用户开着 Excel），还有重复的 `sample_sn_100_回填示例.xlsx`（与 `回填格式参考` 内容相同），等用户关 Excel 后删。

5. **待业务确认**（不阻塞交付）：
   - Excel 里 SN 是**整机批号**还是**板 SN**：两条通道都留了。实证 `515C55860M06` 在 `Lot.LotSN` 查不到、只在 `CollectSN` 命中 → 现场给的是板 SN
   - **越南旧机型**是否另有「解码板」单独采集项要一起匹配
   - 越南/墨西哥采集项名与深圳不同 → 混查时宽表动态列会多几列，是否接受
   - Excel 回填方式：现为原文件右侧追加列（列数=网格实际列数）另存 `xxx_回填.xlsx`，不覆盖原文件
   - **客户端传参长度上限**：实测 400 条 SN（≈7KB）经客户端参数只到约一半（只回 236 行），100 条安全。大批量要么客户端分次调方法，要么服务端直连 —— 上限值待现场实测
   - 一次批量 SN 规模上限
   - 客户端是否装 Excel / 有无 COM 权限

## 七、临时工具（`var/`，已 gitignore）

`tmp_sn_batch_query_test.ps1`（调过程回归，输出每行 `列名=值`）、`tmp_sn_page_check.ps1`（查页面件状态 + 逐列查 NULL）、`tmp_sn_script_load.ps1`（写 ObjectScript 到库）、`tmp_sn_siteconfig.ps1`（改站点开关）、`tmp_sn_setbatch.ps1`（改批次大小）、`tmp_sn_sitelist_test.ps1`（查下拉值列表）、`tmp_sn_errlog.ps1`（查 `SqlProcedureIssueLog`）、`tmp_sn_index_check.ps1`（查索引）、`tmp_sn_stress2.ps1`（400 条压测）、`tmp_sn_text_conflict.ps1`（查 SysText 命名冲突）。

部署命令：`scripts/proc_sql.ps1 -Env <env> -Action put -File <脚本> [-DryRun]`。

## 八、当前数据库连接

| 环境 | catalog | 说明 |
|---|---|---|
| 总装正式 | `zongzhuang-mes-prod` | MCP `mcp__zongzhuang-mes-prod__*`；**2026-12-03 已可写**（DDL 权限已放开，正式库四步部署由本会话完成） |
| 总装测试 | `zongzhuang-mes-test` | 本次全部改动部署在这里；`AIAssistant` 有 CREATE PROCEDURE 权限 |
| 越南正式 | `vietnam-mes-prod` | 已登记，账号 `zhuozheny` |
| 墨西哥正式 | `mexico-mes-prod` | 已登记，账号有 sysadmin |

需求卡：`tasks/requirements/req3-sn-batch-query-excel.md`（状态已更新为「已实施；正式库已部署，待跨站开关与客户端验收」）。
