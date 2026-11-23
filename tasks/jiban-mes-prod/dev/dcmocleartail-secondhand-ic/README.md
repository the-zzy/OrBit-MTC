# 二手IC管控（工单清尾[二手IC]）

> 来源：OA 需求申请单 · 申请主题「二手IC管控，实现二手IC与PCBA条码绑定」· 申请类型「功能优化」· MES系统（深圳）
> 状态：**测试库 + 正式库均已发布**（正式 2026-10-23 09:55 发布，后续 10-27 三轮补齐；**待现场首单验收**）｜ 起始 2026-10-21
> 原卡：`e:/work/15-Tasks/2026-10-21-dcmocleartail-fields/TASK.md`（交付实体仍在 `e:/work`，未搬）
> **口径（2026-11-23）**：任务业务上已完成。本卡以**库内实际存储过程与对象为准**，文档文字若与库内不一致，一律以库内为准。下方遗留项仅作历史记录，不再跟踪。

## 一句话

在基板 DSSS（炉后目检）插件里**新开一个页签**「工单清尾[二手IC]」，按简化口径做：只插入数据、不过站、按批号防重、扫一个插一条。**与旧「工单清尾」功能完全解耦** —— 新表 `DCMOClearTailRecord` + 新过程 `Txn_DCMOClearTailSecondHandIC`，旧 `Txn_DCMOClearTail`（带停用闸门、23 参数）与 `DCStoveStationScan`（22 列）一个字没动。

## OA 需求原文

> 在 SC1201 帐号工单清尾插件里增加此功能，并在后台生成查询报表
> 1. SC1201 帐号工单清尾插件里增加此功能
> 2. 在后台生成查询报表，报表格式参照手贴散料报表
> 业务现状：未管控

## 需求变更记录（四次纠偏 + 两次现场反馈）

| 日期 | 变更 |
|---|---|
| 2026-10-21 | 原图：在现有「工单清尾」加两个字段（二手 IC + 钢网留存时间） |
| 2026-10-22 10:38 | 纠正：不是加字段，是**新功能** |
| 2026-10-22 11:05 | 定稿：复制 DSSS 功能做成独立对象；复用同一个 `Txn_DCMOClearTail`（去闸门、加参、表加列） |
| **2026-10-22 14:14** | **再定稿（现行）**：逻辑简化 —— 只插入、不允许重复、新表、新过程，旧功能一个字不动 |
| 2026-10-22 19:05 | 字段清空规则（现场反馈）：清尾成功 → 清空批号 + 二手IC；批号校验失败 → 清空批号；二手IC校验失败 → 清空二手IC。**只改过程回传列**，界面对象 / 方法 / 客户端不动 |
| 2026-10-23 09:44 | **删「二手IC 与批号一致」判断** —— 二手IC 只校验「在 `Lot` 表存在」，不再比对是否等于批号 |

⛔ 已作废：① 在 `MTO10000014V` 上加字段；② 复用旧 SP 并去闸门（已整单回滚）。

三条澄清答复：拼板累积**去掉**（扫一个插一条）｜写库**只插新表、不过站**｜防重**按批号**。

## 涉及环境与对象（2026-11-23 在基板正式复核，全部存在）

| 环境 | 库 / 主机 | 状态 |
|---|---|---|
| 基板正式 | `OrBitXIZC` @ `172.16.9.111` | 已发布（2026-10-23 09:55）+ 10-27 三轮补齐 |
| 基板测试 | `JIBAN` @ `192.168.0.21` | 已落地（01/02/04/05 + `_test_only` 06a–12） |

| 对象 | 基板正式实际值（已核） | 说明 |
|---|---|---|
| 表 | `dbo.DCMOClearTailRecord` | 18 列，PK `DCMOClearTailRecordId CHAR(12)` 第一列；索引 `IX_..._LotSN` / `IX_..._ClearDate`；`SysObject` `SOB1000002PQ`（表头 `DCMO`）。**当前 3 行** |
| 序列 | `dbo.DCMOClearTailRecord_PK` | |
| 过程 | `dbo.Txn_DCMOClearTailSecondHandIC` | **7,918 字符**，6 个业务参数，外层 `TRY/CATCH` + `SqlProcedureIssueLog`；`modify_date` 2026-10-23 09:55:58 |
| 静态事务对象 | `MTO1000001B3` = `DC MOClearTailSecondHandIC` | 10 参数 / 2 方法 |
| 插件 | `SPI100000341` = `MOCTI`「工单清尾[二手IC]」 | 独立插件，照旧 `MOCT`（`SPI1000002EP`）复制；2 行登记 + 不挂菜单行 |
| 插件 | `SPI10000033Z` = `MOCTQ`「工单清尾记录查询」 | 报表插件 |
| 菜单 | `SMU1000005EZ` / 组 `SMG10000025R` 序 `01` | MOCTI 入口 |
| 菜单 | `SMU1000005EX` / 组 `SMG1000000W2` 序 `26` | MOCTQ 报表入口（另一行 `SMU1000005F0` / `SMG10000025R` 序 02） |
| DSSS 页签 | `SysParameter` `SPR1000003ZF` | DSSS 组内序 6（紧跟「工单清尾」序 5） |
| 报表 | `MTD1000002E7` / `MFG1000002VM` / `SMM10000035J` | 插件 `MOCTQ`；日期必填（`ClearDate` 走索引范围扫描，不强制就全表扫） |

> ⚠️ **原卡里的对象 ID 有几处是测试库的值，正式库对不上**：正式库报表插件是 `SPI10000033Z`（卡上写 `SPI10000033M`）；报表菜单是 `SMU1000005EX`（卡上写 `SMU1000005CV`，那个号在正式库是别的菜单）。正式库 `MTO1000001B0` 是「点屏升级」，不是本对象。**移植一律按名反查。**

## 关键结论（已取证）

- **对象归属已复核**（2026-10-22 11:50，master 质疑「万一是炉前炉后」）：全库反查 `Txn_DCMOClearTail` 只有两个调用方 —— 「工单清尾」(`MTO10000014V`) 与「工单清尾[二手IC]」(`MTO1000001B3`)。炉后目检走 `Txn_DCStoveStationScan`（39,824 字符、**从来没有闸门**）。表名带 `StoveStation`、方法名也叫 `StoveStationScan` 是两处易误会的地方，**判据是过程名**。
- **DSSS 页签登记在 `SysParameter`**：`ParameterName` 前缀 = 插件 `PluginParameter`，`ParameterValue` = 对象名，`ParameterValueEx` = 页签次序。**不需要改 `SysPlugIn` / `SysMenu`**。
- **正式库闸门未动**：`Txn_DCMOClearTail` 正式库 `modify_date=2025-03-11`、32,324 字符、含闸门、23 参数 —— 与测试库同源。
- 旧「工单清尾」的 3 类已知缺陷（`ParentLotId` 写空串 / `ToolClear` 恒真条件 / 与目检差 7 项校验）本版**完全解耦，不受影响、也未修**。
- 删「二手IC 与批号一致」判断的副作用：**批号误扫进二手IC 框会照收**（批号必在 `Lot` 存在）。

## 历史遗留（不再跟踪）

1. **现场首单验收**（重开客户端）：DSSS 第 6 个页签「工单清尾[二手IC]」→ 应只剩「清空批号」一个按钮、批号在二手IC 正下方 → 报表菜单 `SMG1000000W2` 序 26。
2. **字段清空的现场确认**：① 错误批号 → 批号框清空、焦点回批号；② 错误二手IC → 二手IC框清空、焦点回二手IC；③ 清尾成功 → 两个框都清空。服务端已验回传清空列；客户端不回写再查插件对结果集的映射方式。
3. **界面操作测试未完成**：master 2026-10-22 要求「界面操作你测试一下」。自建技能 `zhuo-mes-ui-test`（后台 UIA 驱动）已摸清控件 `aid`（= 参数名）、页面容器 `pan6`、日志框 `richTextBox1`；首次试跑因用真鼠标键盘被叫停而中断，**未插入任何数据**。下次：客户端停在 DSSS 该页签并保持可见，按 工单号(下拉) → 线体 → A/B面 → 操作员 → 二手IC → 批次号(回车) 跑。
4. ⚠️ 已知风险：删掉 `WarnImage` 参数后，过程仍会回传 `ok.png` / `error.png` 列。若客户端报「字段 WarnImage 不存在」，用 `support/_rollback/20261022_trim_lock_warnimage/ROLLBACK.sql` 恢复该参数后再 `IsHidden=1`（只隐藏、不删除）。
5. 菜单挂载（MOCTI）由 master 自行处理；`AccessList` 照同组既有行复制，**勿写 NULL**。
6. 标签报表 `01.smt` / `sc1901`：本轮需求不再要求，未做。
7. 插件多语言描述：测试库用 `07_JB_PluginText_MultiLang.sql` 补齐；正式库 `MOCTI` / `MOCTQ` 两行由 master 在界面补齐。

## 已做过的验证（2026-10-22，测试库）

- 冒烟（`_test_only/10`）：清空按钮、重复批号拦截、空批号拦截、二手IC=批号拦截 —— 全 PASS，记录表 2 → 2 行未增。
- 字段清空（`_test_only/11`）：9 用例全 PASS。
- 完整数据测试（`_test_only/12`，真实批号，事务内 `ROLLBACK`）：14 用例全 PASS —— 不清空 4/4、清批号 4/4、清二手IC 2/2、成功 2/2（各落 1 行）、回归 1/1、报表 1/1（查到 6 行，11 列齐全，「是否二手IC」是/否正确）。终态记录表 4 → 4 行、`SqlProcedureIssueLog` 0 条。
- ⚠️ 未覆盖：「批号状态不可用」分支 —— 真实批号状态全为 `1`，未在 1.24 亿行 `Lot` 上做无索引扫描翻非 `1` 状态批号；该分支与其他批号失败同形（只清 `LotSN`）。

## 交付物实体位置（未搬入本仓库）

| 内容 | 路径 |
|---|---|
| 权威任务卡 + 需求描述附件图 | `e:/work/15-Tasks/2026-10-21-dcmocleartail-fields/` |
| 交付件（01–09） | `e:/work/10-Projects/szmtc-jb/2026-10-21-dcmocleartail-fields/deliverables/` |
| 回滚件 | `e:/work/10-Projects/szmtc-jb/support/_rollback/20261022_newfunc_secondhandic/`、`.../20261022_trim_lock_warnimage/`、`.../20261027_relayout_secondhandic/` |
| 旧功能业务逻辑说明（给客户/现场看） | `e:/work/10-Projects/szmtc-jb-prod/docs/moct-cleartail-business-logic.md` |
| 取证（对象归属） | `e:/work/10-Projects/szmtc-jb/support/_findings/moct-cleartail-identity-2026-10-22.md` |
| 两库配置层一致性取证 | `e:/work/10-Projects/szmtc-jb-prod/support/_findings/moct-cleartail-env-parity-2026-10-22.md` |

## 后续改动怎么落

- 本仓库对基板正式有写通道（`jiban-mes-prod` MCP 带 `execute`），但按仓库规则写数据走一次性直连脚本，不塞进工作台会话。
- 脚本走 `scripts/proc_sql.ps1 -Env jiban-mes-prod -Action get|put -File <路径> [-DryRun]` 或 `scripts/proc_tool.py`。
- 改过程前先 `procedure` 拉正文比对；界面登记类对象**按名反查**，不要照抄测试库 ID。
