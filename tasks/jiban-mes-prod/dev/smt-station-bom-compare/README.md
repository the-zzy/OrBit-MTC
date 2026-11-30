# SMT 料站表 vs 产品 BOM 对比

> 来源：OA 变更单 · 变更主题「SMT 料站表 vs 产品 BOM 对比」· 业务系统变更 · 变更负责人 卓镇宇 · 2026-11-29 ~ 11-30
> 原卡：`e:/work/15-Tasks/2026-10-21-standard-workorder-station-compare/TASK.md`（状态：进行中；交付实体仍在 `e:/work`，未搬）
> **口径（2026-11-23）**：任务业务上已完成。本卡以**库内实际存储过程与对象为准**，文档文字若与库内不一致，一律以库内为准。下方遗留项仅作历史记录，不再跟踪。

## 一句话

在基板正式库上线「SMT 料站表 vs 产品 BOM 对比」静态事务（`MTO1000001B2`）：输入**工单 + 面别 + 机器型号**，取该工单产品的料站表头与站位明细，与研发 BOM 交叉对比，输出 **BOM 有/料站无、料站有/BOM 无、数量不符**（料站用量按拼板换算后比），再加**工单 BOM 差异**与**锡膏使用情况**两块网格。**只显示有问题的行**。

形态 = MES 静态事务，**纯新增只读查询**。

## 变更单要点（2026-11-29 ~ 11-30）

- **详细变更计划**：在基板正式库上线「SMT 料站表 vs 产品 BOM 对比」事务（`MTO1000001B2`）：新增 **8 只只读存储过程**，页面加 **5 块网格**（数量差异、BOM 独有、料站独有、工单 BOM 差异、锡膏使用情况）。**不改表结构**。走受控通道逐件执行，不停机。
- **评估变更影响**：纯新增只读查询，不写业务表，不改既有事务与报表接口，对现有功能无影响。现场变化：IE 不必再人工下载比对。菜单与权限由业务侧分配。
- **B 计划/回退**：数据无变更，回退只撤对象，分钟级完成 —— 收回菜单权限 → `DROP` 8 支过程 → 页面元数据回滚。单个网格异常只回退对应过程。触发判据：对比报错、结果与人工核对不符、页面打不开。

## 库内现状（2026-11-23 在基板正式复核，与变更单口径一致）

**8 只只读存储过程 —— 全部在库**

| 过程 | 用途 | `modify_date` |
|---|---|---|
| `Txn_SMTStationBomCompare` | 主对比（差异网格） | 2026-10-26 18:59 |
| `Txn_SMTStationBomCompare_StBom` | 料站 vs 工单 BOM | 2026-10-30 17:04 |
| `Txn_SMTStationBomCompare_MOBom` | 工单 BOM 差异网格 | 2026-10-30 17:04 |
| `Txn_SMTStationBomCompare_StOnly` | 料站独有 | 2026-10-26 10:37 |
| `Txn_SMTStationBomCompare_BomOnly` | BOM 独有 | 2026-10-26 10:37 |
| `Txn_SMTStationBomCompare_Solder` | 锡膏使用情况 | 2026-10-30 17:25 |
| `SMTStationBomSide_ViewList` | 面别值列表（联动 `ProductId`） | — |
| `SMTStationBomModel_ViewList` | 机型值列表（联动 `ProductId`） | — |

**5 块网格 —— 全部在页面上**（`MESTxnObjectParameter` 中 `IsGrid=1`）

| 网格 | 含义 | 可见 |
|---|---|---|
| `QtyDiffList` | 数量差异 | ✅ |
| `BomOnlyList` | BOM 独有 | 隐藏 |
| `StOnlyList` | 料站独有 | 隐藏 |
| `MOBomDiffList` | 工单 BOM 差异 | ✅ |
| `SummaryPanel` | 锡膏使用情况 | ✅ |

**9 个方法**

| 序 | 方法 | 绑定过程 | 刷新网格 |
|---|---|---|---|
| 01 | `Compare` | —（客户端脚本驱动） | — |
| 02 | `PageClear` | `Txn_SMTStationBomCompare` | `QtyDiffList` |
| 03 | `GridStationBom` | `..._StBom` | `QtyDiffList` |
| 04 | `GridMOBom` | `..._MOBom` | `MOBomDiffList` |
| 05 | `SelRow` | — | — |
| 06 | `GetProductInfo` | `Txn_SMTStationBomCompare` | — |
| 08 | `GridSummary` | `..._Solder` | `SummaryPanel` |
| 10 | `GridMOBomClear` | `..._MOBom` | `MOBomDiffList` |
| 11 | `GridSummaryClear` | `..._Solder` | `SummaryPanel` |

## 取数口径（已定稿）

```text
MO.MOName → MO.ProductId → Product(prdname, MakeupNumber)
料站头:   SMTMount  WHERE ProductId=@产品 AND Side=@面别 AND MachineModel=@机型   (>1 头 ⇒ 报错)
料站明细: SMTMountItem(SLotNO 站位, ProductId → prdname 剥KG, BaseQty)
研发BOM:  BOMRoot WHERE BOMName=@prdname，优先 FactoryId=MO.FactoryId，无该厂份则回落最新
          → BOM → BOMItem(料号剥开头连续字母)
对比:     按 prdname 键 FULL JOIN；数量 = SUM(BaseQty)/MakeupNumber vs SUM(QtyRequired)，±0.001
```

| 项 | 定稿 |
|---|---|
| BOM | `BOMName = prdname` + `FactoryId = MO.FactoryId`（唯一）；该厂无份则回落 `CreateDate` 最新；全无 ⇒ 报无 BOM |
| 料号键 | `prdname` 剥开头连续字母（`KG` / `KV` …，38 族）后比，不用 `ProductId` |
| 工单 BOM 取数 | 只取「需求数量 `ItemQtyRequired` > 0」且「`DeleteFlag` 为空」—— 库内删除标记实际是 `X`（`MOItem` 31,169,148 行中 20,038,582 行为 `X`，`1` 一条没有），旧条件 `DeleteFlag <> '1'` 是错的 |
| 料号显示 | 差异行显示该行所属一侧的原始 `prdname`（组内多写法取 `MIN`），不再显示剥前缀后的归一化键 |
| 面别 / 机型 | 可选（`IsMustInput=0`）；留空 ⇒ 只按该产品料站表里实际存在的「面别+机型」组合逐个对比，不做笛卡尔组合 |
| 唯一性 | 料站命中 >1 头 ⇒ **报错**并列候选（不允许手工挑一个） |
| 数量 | 做。料站单板用量 vs `QtyRequired`，±0.001 |
| 非贴片过滤 | BOM 侧排除 `prdname` 前缀 `303`（PCB/解码板）、`601`（包材辅料） |
| 替代组覆盖 | 工单侧某替代组只要有需求 > 0 的行，该组视为已用料，研发 BOM 侧同组其他支不再报「研发BOM有/工单BOM无」 |
| 无料站表 | 报提示 + 网格列出该产品可用「面别/机型」组合（最多 50 条） |
| 结果集列名 | 一律英文（表头由客户端按 `SysText` 自动翻译）：`DiffType / Side / MachineModel / MaterialCode / MaterialDesc / StationCount / StationList / StationQty / UnitQty / BOMQuantity / QtyDiff / SMTMountName` |

## 关键结论 · 六个坑

1. **`SMTMount.MOId` 97.9% 空** ⇒ 必须走「工单 → 产品 → 料站」，该路径每工单可取 1–31 头。
2. **`BaseQty` 是拼板用量** ⇒ 须 `SUM(BaseQty)/MakeupNumber` 再比，不除则样本 97 个料号 100% 误报。
3. **研发 BOM 无任何可用产品 ID**：`BOM` 表无产品字段、`BOMRoot.ProductId` 全空、`Product.BOMId` 指向 `URC…` 废值 ⇒ 只能 `BOMName = prdname`。
4. **料站多头 347 组（1.2%）**，主力产品撞最狠（14 头）；多头间明细数相同但**内容指纹分 4 组** ⇒ 取最新会取到非主体版本。
5. **料号必须按 `prdname` 剥前缀关联**：同物料两套记录（L 厂 `KG303T…` / 1A 厂 `303T…`），按 `ProductId` 比会让共同料号 **0/153**，剥后 **110/110**。
6. ⭐ **产品+工厂可唯一定位 BOM**（正式库 `(BOMName,FactoryId)` 382 组合全唯一）。前缀改为「剥开头连续字母」（38 族）后：零交集 **16 → 3**。

## 锡膏使用情况（客户 2026-10-30 加单）

master 定：**用工单明细需求数量 > 0 的锡膏料号驱动**，**不做超时判定**。

| 用途 | 表 | 关键字段 | 规模 |
|---|---|---|---|
| 该用哪些锡膏 | `MOItem` + `Product` | `ItemQtyRequired`、`DeleteFlag=''`、`prdname` | — |
| 实际用了几瓶 | `AccessoryUpline` | `AccessoryLotSn`、`Side`、`UseQty`（加锡次数）、`Createdate`、`ProductType=N'锡膏'` | 25.4 万行 |
| 需解冻时长（本版不用） | `UserCode` `ParentUserCodeId='URC1000000W9'` | 15 个锡膏品号族，全部 4 小时 | — |

- 锡膏料号判据：`prdname LIKE '601%'` 且 `ProductDescription LIKE '%锡膏%'` 且描述不含「钢网 / 模板 / 治具」。
- 网格 7 列：锡膏料号 / 品名 / 需求数量 / 上线瓶数 / 加锡次数 / 面别 / 最近上线。
- 每单锡膏料号 1–2 个，上线瓶数 1–30 瓶（按料号汇总后 2–3 行，小网格放得下）。
- 样例 `001011248792`：`60108000060` 需求 2.0280 / 上线 26 瓶 / 加锡 52 次；第二行 `60108XG0002` 需求 8.1120 / 上线 0 瓶 —— 正是客户要看的缺口。

## 替代料使用情况（2026-11-23 加单）

- 需求：工单内同一 BOM 位置存在两个替代料（样板 0230 `N314S35ML023` + 023A `K314S35ML023`，描述同规格、供应商/客供不同）要单独显示。
- 判定口径：剥开头连续字母后的归一化键相同，且组内原始料号 ≥ 2；**不判断 `DeleteFlag`**（样板单 126 条组件行全为 `X`，仍要显示）。
- 过程：`Txn_SMTStationBomCompare_Substitute`，5 列 `POSNR / MaterialCode / SubNeedQty / SubBomQty / SubIssuedQty`。
- 网格：`SubstituteList`（参数序号 18，x1510 y156，470x435），标题「替代料使用情况」。
- 方法：`GridSubstitute`（序号 12，入参 `MOName`，刷新 `SubstituteList`）、`GridSubstituteClear`（序号 13）。
- 客户端脚本：对比按钮 `Scripter.RunMethod("GridSubstitute");`；清空按钮 `Scripter.RunMethod("GridSubstituteClear");`。
- 验证：`1011271467` 返回 2 行 —— K 137 / 0.0382 / 0；N 3447 / 0.9618 / 3584。
- 交付件：`Txn_SMTStationBomCompare_Substitute.sql`、`SubstituteList_page.sql`、`SubstituteList_nullfix.sql`、`SubstituteList_page.rollback.sql`（已执行到基板正式）。
- NULL 列：首版插入时 `MESTxnObjectParameter` / `MESTxnObjectMethod` 有 24 列留 NULL，与同对象既有网格/方法不一致，已用 `SubstituteList_nullfix.sql` 补齐为 0 / `''`。`SysText.Text3`–`Text8` 为 NULL 属既有惯例（`SummaryPanel`、`POSNR` 同样如此），不改。
- `ControlLine`（2026-11-24 补）：`SubstituteList` 网格的 `ControlLine` 首版未写，留了 NULL，而同对象其余 5 个网格都是 `10`（网格必填项）。已在新版 `SubstituteList_page.sql`（INSERT + UPDATE 分支）与 `SubstituteList_nullfix.sql` 里补 `ControlLine = 10`，NULL 检查清单也同步扩到参数 24 列 / 方法 16 列（对齐技能 `dev-static-txn` §5）。**已执行到基板正式**（2026-11-24，`SubstituteList.ControlLine` 现为 `10`，与同对象其余 5 个网格一致；参数/方法逐列检查全部 `ok`）。

## 历史遗留（不再跟踪）

- ⛔ **拼板数主数据错误**：894 个组合中 **193（21.6%）** 的倍数众数偏离 `MakeupNumber`（实证 `513C5520S06` 填 6 实际 4、`515598008S05` 填 4 实际 2）⇒ 这些组合的数量差异是**假差异**，需业务侧修主数据后再评估真实规模。
- **料站多头 59 组**（10 月范围，最大 33 头）需清理。
- **3 个零交集组合待查**（如 `514C5006S17` 只有 1 份 BOM，无从替换）。
- **客售料（`N` 前缀）口径待定**：工单 BOM 里的中兴客售料与研发 BOM 同规格自购料是两套料号，网格会一直报「工单BOM有/研发BOM无」（本单 3 行：`N31111060631` / `N31112260631` / `N31121060161`）。是否单列标注、或按客户供料不参与差异判定，待 master 定。
- **客户端挂菜单**：master 自理（`SysMenu` 只能手工挂，`AccessList` 每菜单独立加密签名，脚本造不出来）。
- **客户端脚本三句 `RunMethod` 待现场确认** —— `Compare` 方法本身不绑过程（`SQLDoTxn` 为空），由客户端脚本触发。
- `303` / `601` 前缀硬编码，新增非贴片料族要同步改过程。
- **测试库页面不跟进**：`MTO1000001B2` 在测试库仍是旧单网格版（`DiffCount`/`Conclusion` 还在），61–76 号件从未同步 ⇒ **别在测试库跑页面件**。
- 页面底部空间：锡膏网格控件底边 `y=698`，与库内最长事务页（696）持平，客户端窗口过矮可能被截。
- 正式库 2.4TB，全量汇总多次超时 ⇒ 验证用抽单工单实跑，别全量跑。

## 交付物实体位置（未搬入本仓库）

| 内容 | 路径 |
|---|---|
| 权威任务卡 + 需求描述附件（MES 界面批注图） | `e:/work/15-Tasks/2026-10-21-standard-workorder-station-compare/`（`assets/source-workorder-detail-2026-10-21.png`） |
| OA 变更附件 | 同上 `oa-attach-station-bom-compare-20261105.zip`、`oa-change-2026-11-05.md` |
| 交付件（8/9/10/11/12/…/78/79/81） | `e:/work/10-Projects/szmtc-jb/deliverables/20261022_station_bom_compare/`；正式件副本 `e:/work/10-Projects/szmtc-jb-prod/deliverables/` |
| 实测底本 | `e:/work/10-Projects/szmtc-jb/docs/2026-10-22-station-bom-compare-findings.md` |
| 部署验证日志 | `e:/work/10-Projects/szmtc-jb/support/_exec-log/2026-10-22-station-bom-compare.md` |
| 10 月工单实跑 | `e:/work/10-Projects/szmtc-jb-prod/docs/2026-10-22-oct-mo-compare-survey.md` |

## 后续改动怎么落

- `jiban-mes-prod` MCP 带 `execute`；脚本走 `scripts/proc_sql.ps1 -Env jiban-mes-prod -Action get|put -File <路径> [-DryRun]`。
- 页面件（`SysMetadataFieldGroup` / `SysText`）执行后须在客户端**重新登入**看表头。
- 正式库与测试库页面不同源 ⇒ **页面件别在测试库试跑**。
