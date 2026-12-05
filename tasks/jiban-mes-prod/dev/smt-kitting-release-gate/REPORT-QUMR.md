# SMT 套料检查报表 —— 独立插件 + 查询元对象（2026-12-03）

> 需求8 第 2 项（查询报表做出来、发布插件、按钮新增）+ 第 4 项（人工撤销的记录也要进查询）。
> 目标库 `jiban-mes-prod`（基板正式），验证库 `jiban-mes-test`。
> 交付目录 `tasks/jiban-mes-prod/dev/smt-kitting-release-gate/`。

## 一、交付形态（客户确认：全新功能）

| 件 | 内容 |
|---|---|
| 插件 | `SKRP`「SMT套料检查报表」，`Plugin Query.dll`，Type=1，关联元对象 `SMTKittingAuditReport` |
| 查询元对象 | `SMTKittingAuditReport`（`ObjectId='SOB1000000TO'`，只读） |
| 页签（**1 个**，2026-12-03 合并） | 「套料核对记录」—— 三个查询共用同一套条件，没必要分三组 |
| 查询条件（6 个，共用） | 开始日期、结束日期、班次、机台编号、工单号、核对结论 |
| 按钮（3 个，全是新增） | 核对流水 → `PDA_SMTKittingLogQueryDoMethod`（参数 BeginDate,EndDate,ShiftCode,MachineNumber,MOName,ResultStatus）<br>未闭环NG → `PDA_SMTKittingOpenNGQueryDoMethod`（BeginDate,EndDate,MachineNumber,MOName）<br>按班汇总 → `PDA_SMTKittingShiftSummaryQueryDoMethod`（BeginDate,EndDate,ShiftCode,MOName） |
| 文案 | 条件标题与页签名写 `SysText`（owner `[Public Text]`，Text2 中文） |
| 菜单 | `SysMenu` 一行指向插件 `SKRP`，**目标用户组待定**（见第四节候选） |

## 二、QUMR 页签里那 1 个按钮（客户 2026-12-03 口径）

客户端 QUMR「上料记录查询」→「套料/物料核对记录查询」页签里手工加了个红框按钮「新套料记录管控查询」，
但**库里没有这一行**（红字 = 没绑查询）。现在补上，**只加一个**：

| 项 | 内容 |
|---|---|
| 位置 | 元对象 `MOLotOnRecordQuery`（QUMR 插件 `SPI100000182`）→ 页签组 `Query_NestingRecord Group`，序号 04 |
| 按钮 | `新套料记录管控查询` → 过程 `Query_SMTKittingAuditDoMethod` |
| 条件 | 复用该页签已有的 `DateFrom,DateTo,MOName`（不新增条件字段） |
| 取数 | 薄包装：把页签条件名转成 `PDA_SMTKittingLogQueryDoMethod` 的 `BeginDate/EndDate/MOName`，逻辑和必填校验全走原过程 |
| 文案 | `SysText` 中英繁：`SMT Kitting Control Query` / 新套料记录管控查询 / 新套料記錄管控查詢 |

实测（测试库）：不传开始日期 → 提示「请先选择开始日期!」；正常区间 → 32 行（班次日期 / 班次 / 机台编号 / 面别 / 工单号 / 核对来源 …）。

## 三、口径

| 项 | 内容 |
|---|---|
| 日期 | 按**班次日期** `ShiftDate` 过滤（D 班 07:30~18:30，N 班 18:30~次日 07:30）。18:30 之后的记录归属次日 N 班 —— 班次口径，不是自然日口径 |
| 开始日期 | **必填**：不填直接报错「请先选择开始日期!」，不查（不填等于查全量，数据量会爆）。结束日期留空 = 今天 |
| 跨度上限 | 开始→结束超过 366 天报错「查询跨度不能超过一年，请缩小开始日期范围!」 |
| 人工撤销 | 流水表已含 `ConfirmSource='EMP_CANCEL'`，显示「品质撤销 / 已撤销」；按班汇总新增「撤销次数」「撤销机台数」两列；撤销**不算未闭环 NG**（撤销后回到未纳管） |
| 未闭环NG | 只取「品质核对 + 结论=NG + 未闭环」的行，跨班次不消 |
| 只读 | 三个取数过程只读不改库；写库动作只有「按班推送」按钮（受 `SMTKittingPushEnabled` 开关控制，默认 0） |

## 四、本次改动的文件

| 文件 | 改动 |
|---|---|
| `proc/PDA_SMTKittingLogQueryDoMethod.sql` | 注释补撤销记录口径（参数名 `BeginDate/EndDate` 未变） |
| `proc/PDA_SMTKittingOpenNGQueryDoMethod.sql` | 新增 `@MOName` 工单号过滤 |
| `proc/PDA_SMTKittingShiftSummaryQueryDoMethod.sql` | 新增 `@MOName` 过滤（LEFT JOIN MO）；新增「撤销次数」「撤销机台数」两列 |
| `config/ReportMetadata.insert.sql.tpl` | 3 个页签合并成 1 个「套料核对记录」；条件统一 6 个；4 个按钮排 01~04；**5.1 段 8 条 SysText 文案**（含插件名的中英繁，upsert） |
| `config/Report_MigrateSingleGroup.sql` | **新增**：把已建的 3 组并成 1 组（按钮搬过去、旧组及其条件行删掉、组改名、按钮序号重排），幂等可重跑 |
| `deploy.ps1` | `Report` 分组 = 3 过程 + 合并迁移 + `ReportMetadata` 模板 + `ReportMenu` 模板 |

过程参数名必须与 `SysMetadataQuery.FieldName` / `SysMetadataMethod.MainViewParameter` 一致，
否则客户端传不进去 —— 本轮为此核对过一遍：过程用 `BeginDate/EndDate`，元对象条件也用同名。

## 五、部署

```powershell
# 测试库
powershell -NoProfile -ExecutionPolicy Bypass -File deploy.ps1 -Env jiban-mes-test -Feature Report -Verify
# 正式库先演练
powershell -NoProfile -ExecutionPolicy Bypass -File deploy.ps1 -Env jiban-mes-prod -Feature Report -DryRun
# 正式库实装
powershell -NoProfile -ExecutionPolicy Bypass -File deploy.ps1 -Env jiban-mes-prod -Feature Report -Verify
```

菜单挂载（`config/ReportMenu.insert.sql.tpl`，**已按定案填好**，随 `Report` 分组自动执行）：
**和 QUMR「上料记录查询」挂同一组、序号紧跟其后** ——

| MenuGroupId | 组名 | 用户组 | QUMR 序号 | 本插件序号 |
|---|---|---|---|---|
| `SUU10000023Q` | B.Inquiry | TV 通用查询组 | 02 | **03** |

（插件 ID 不硬编码，模板按 `PluginCommand='SKRP'` 现场查；菜单 ID 占位符 `{{SMU_ID}}` 实时算。）

### 对照 ACLWB（老化柜负载维保统计）

正式库里 ACLWB = 插件 `SPI100000345` / 元对象 `MTD1000002EY` / 1 个页签 / 2 个按钮，
但**它没有菜单行**（`SysMenu` 查不到），只能靠插件命令直接打开。
本次报表的发布方式与它同构（Plugin Query.dll 插件 + 独立查询元对象 + 新增按钮），
差别是本次**把菜单挂上**，且是 3 个页签、4 个按钮、3 个取数过程（按页签分开）。

## 六、状态与待办

- [x] 测试库部署 + 点按钮验证（能出网格）
- [x] 正式库部署（含菜单挂载），自检 23/23 PASS
- [x] `config/verify.py` 加自检项（19 项：插件 / 元对象 / 3 页签 / 14 条件 / 4 按钮 / 9 文案 / 菜单行 / 撤销统计列）
- [x] 第 4 项实测：测试库造 1 条 `EMP_CANCEL` → 流水报表出该行（品质撤销 / 已撤销）；未闭环NG 不含撤销；按班汇总出「撤销次数 / 撤销机台数」
- [x] 入口形态已定（客户确认「这样就可以了」）：**独立插件 `SKRP`（1 页签 4 按钮）保留** + **QUMR 页签里 1 个按钮**；不动 ACLWB 那种单过程分支写法
- [x] 换料门禁：2026-12-03 已发正式库，**同日转真拦截**（去掉影子模式）+ **关掉定时撤销管控**（不再每天 07:30/18:30 自动放行，状态有效到人工撤销）；撤销通道 `SMTKittingCancel` 兜底
- [ ] **正式库重跑最后一批**：`deploy.ps1 -Env jiban-mes-prod -Feature Gate,Plugin -Verify`（`Cancel` 过程在 `Plugin` 分组里，别只发 `Gate`）+ 再跑一次 `config/GateTurnOn.sql` 保险；测试库同样补 `-Feature Plugin`
- [x] 并入 ABNOR：2026-12-04 已发（移走 SMT制程查询 / 基板装车检查，核对 + 撤销挂进 ABNOR 组 seq 35/36，PC 独立插件 SMTK 撤销，PDA 保留）
- [ ] 需求8 其余项：
  - 第 1 项 ABNOR 里的「SMT制程查询」（`InspectionSMTRecordQuery`）和「基板装车检查」（`DipOQACheckQty`）移走，再把「（新）SMT套料检查」移回 ABNOR —— **去处未定**
  - 第 3 项 关掉 7:30/18:30 班次重置（门禁侧 `PDA_SMTKittingGateCheck` / `PDA_SMTKittingAudit` / `PDA_SMTKittingCancel`）
  - 第 4 项 报表侧已做；门禁侧撤销后状态行一直有效，到人工撤销才失效
