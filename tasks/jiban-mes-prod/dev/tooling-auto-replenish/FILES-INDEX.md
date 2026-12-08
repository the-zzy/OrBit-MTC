# 需求5 交付文件清单（2026-12-08 核对）

> 目录：`E:\OrBitMES\tasks\jiban-mes-prod\dev\tooling-auto-replenish\`
> 库：基板 MES **正式** `jiban-mes-prod`（172.16.9.111 / OrBitXIZC）
> 本清单里的「库内状态」= 2026-12-08 只读核对正式库得到的结论。

---

## 一、SQL 脚本（可提交 SQL 审查 / 可重上正式库）

| 文件 | 内容 | 库内状态 |
|---|---|---|
| `DIPPlan_MTable.sql` | 建表 `dbo.DIPPlan`（PMC 计划落库） | ✅ **已上线**（2026-12-03 11:29 建表，现 1578 行） |
| `ToolingPlanImportDoMethod.sql` | 导入过程：XML → `DIPPlan` | ✅ **已上线**（库内版 12-04 10:39；口径：先删同 `PlanDate` 旧数据再插） |
| `ToolingPrepCheckDoMethod.sql` | 核对过程：工装准备情况 | ✅ **已上线**（库内版 12-04 17:34 最终版：`@PlanDate` 空→汇总网格，有值→明细网格） |
| `ToolingToolType_ViewList.sql` | 工装类型值列表过程（下拉选工具类型） | ✅ **已上线**（2026-12-03 11:17） |
| `ProductToolingRequirement_MTable.sql` | 机型工装需求主数据表 | ⚠️ **已作废，文件头写明「不要执行」**。一期改用 `Product.ToolGroupid` + `ToolGroupItem.NeedQty`，不建此表 |

## 二、客户端脚本

| 文件 | 内容 | 库内状态 |
|---|---|---|
| `ObjectScript.cs` | 客户端 C# 脚本（**v1，已被 v2 取代**）：选 Excel → 解析正表 → 生成 XML → 调 `ToolingPlanImportDoMethod`；不做核对（核对走服务端过程直绑） | ⏭️ 已下线（v2 已上线；v1 原文见 `ObjectScript.v1.backup.txt`） |
| `ObjectScript.v2.cs` | 客户端脚本 **v2.1**：修 sheet 选择（ACE 的整表名 `正表$` 不能跳过，`_xlnm#_FilterDatabase` 命名区域才是坑）+ 日期识别加无年份月/日（`11/9` 用制表日期补年）+ 日期行只在表头行上方找 + 优先目标 sheet；注释全用 `//`、源码无字面单引号 | ⏳ **已本地验证通过（解析 1578 行 = 正式库 DIPPlan 1578 行），发布 SQL 已生成，尚未发布**；上一版 v2（`c7bde57e…`）已上线但只修了日期识别、没修 sheet 选择，现场仍报同一个错 |
| `ObjectScript.v2.publish.sql` | 由 v2 源码生成的发布 SQL（`apply_object_script.py`，`validate_sql_parse` 通过） | ✅ 已发布 |
| `ObjectScript.v1.backup.txt` | 发布前线上 `ObjectScript` 备份（21082 字符） | ✅ 回滚源 |
| `rollback_v1.py` | 参数化直连回滚脚本（把 ObjectScript 写回 v1） | ✅ 可用 |
| `ObjectScript.rollback.sql` | ⚠️ **勿用**：内含 v1 原文的字面单引号，走 publish_sql 会语法错 | 仅留档 |
| `diagnose-2026-12-08.md` | 客户端「没找到日期行」报错根因 + v2 改法 + 发布失败复盘 + **发布通道选型** + 待确认清单 | ✅ |
| `tools/local-regression.md` | 本地回归怎么跑（编译 v2 源码 + 跑 sheet 探测 / 完整解析），含 2026-12-08 实测输出 | ✅ || `tools/harness_sheet_probe.cs` | 本地回归用：打印 ACE schema 的 TABLE_NAME、各 sheet 的表头行/日期行/日期列、最终选中的 sheet | ✅ || `tools/h3_parse_check.cs` | 本地回归用：跑完整解析，输出解析行数（判定口径 = 正式库 DIPPlan 行数） | ✅ || `tools/patch_v21.py` / `tools/patch_v22.py` | v2.1 / v2.2 的补丁脚本（可复跑，便于追溯改动） | ✅ |

## 三、静态事务对象登记（⚠️ 缺归档副本）

12-04 上线时手工/临时执行了这段登记，**本目录没有留 SQL 副本**：

| 对象 | 表 | 库内现状 |
|---|---|---|
| `MESTxnObject` `MTO1000001BB` | 事务对象 `ToolingPrepCheck`，Type=50，静态运行，脚本已挂 | ✅ 已上线 |
| `MESTxnObjectParameter` × 6 | `ToolingFileUrl` / `ToolingPlanDate` / `ToolingLineCount` / `XmlData`(隐藏) / `ToolingPrepGrid`(网格) / `ToolingDiffGrid`(网格) | ✅ 已上线 |
| `MESTxnObjectMethod` × 4 | `ToolingSelectFile`(01) / `ImportPlan`(02) / `ToolingCheckSummary`(03→`ToolingPrepCheckDoMethod`→刷 `ToolingPrepGrid`) / `ToolingCheckDetail`(04→`ToolingPrepCheckDoMethod`+`ToolingPlanDate`→刷 `ToolingDiffGrid`) | ✅ 已上线 |
| `SysPlugIn` `SPI10000034N` | 插件命令 `TPCK`，`PluginMESStaticTxn.dll`，`[MESTXN:ToolingPrepCheck][N]` | ✅ 已上线 |

→ **待补**：把这段登记写成一份可复现的 `.sql`（含回滚）归档到本目录，否则无法凭本目录完整复现上线动作。

## 四、口径与调研文档

| 文件 | 内容 |
|---|---|
| `status-2026-12-03.md` | **主状态文件**。含：12-03 复核结论与待拍板 5 项 → **第五节（2026-12-08 事务对象落地核对）** → **第六节（2026-12-08 外部对接不做 + 本期排除项 + 收口待确认）** |
| `data-readiness.md` | 主数据体检（工具台账/工具类别/机型口径可用性） |
| `plan-source.md` | 计划源核对（工艺 Excel vs MES 排产） |
| `root-cause.md` | 数量不一致的根因与落地方案 |
| `accuracy.md` | MES 计划 vs PMC Excel 准确率报告（按机型 100% / 按天 26.9% 等） |
| `tooling-qty-rule.md` | 工装套数口径 A/B/C/D 实测对比（A=66 / B=119 / C=148 / D=145） |
| `excel-structure.md` | PMC Excel 实际结构（3 个 sheet、列位、日期矩阵） |
| `table-design.md` | 建表设计（列清单、索引） |
| `maintain-ui-options.md` | 「品号下维护每种工装需要几套」的落点分析（本期不做，留档） |
| `solution.md` | 方案（待确认稿 v2）—— ⚠️ 计划源口径已被后续推翻（见 `status-2026-12-03.md`） |

## 五、工具脚本（只读，可复跑）

| 文件 | 用途 |
|---|---|
| `tools/accuracy.py` | 复算准确率报告（只读） |
| `tools/pilot_models.py` | 取未来窗口 DIP 机型清单 → CSV（⚠️ 输出未验证） |
| `tools/xlsx_sheets.py` | 列任意 xlsx 的 sheet 名与表头（已跑过） |
| `tools/dump_txn_object.py` | 把静态事务对象的 `ObjectScript`/`UIStyle` 落盘（已跑过） |

## 六、输入样本

| 文件 | 说明 |
|---|---|
| `DIP-2车间生产计划表2026-11-09.xlsx` | PMC 提供的计划表原样（`accuracy.md` 的对照物；正表 2639 行、2026-11-09 制表） |

---

## 缺口（需补齐才能凭本目录完整复现上线）

1. **静态事务对象登记 SQL 副本**（第三节）—— 上线时手工执行，未归档。
2. **回滚脚本** —— 本目录无任何回滚脚本；正式库已上的对象/过程无本地反向脚本。
3. **`Product.prdname` / `ToolManage.ToolStatus` / `ToolManage.DeleteFlag` 的索引核查** —— 未查（影响 `DIPPlan` 导入全表扫描与核对聚合性能）。
4. **`UserCode` 里全部 `URC100000%` 工装类型清单** —— 未取。
5. **12-04 17:33 换成的「服务端过程直绑」版本现场实测输出** —— 未实测（只读库不执行过程；异常日志 0 条）。
