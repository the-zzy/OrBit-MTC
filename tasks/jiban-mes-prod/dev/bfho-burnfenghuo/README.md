# 烽火老化测试插件优化（BFHO）

> 来源：OA 需求申请单 · 申请主题「烽火老化测试插件优化」｜变更单「烽火测试功能补充逻辑」
> 状态：**已结清**（主卡 2026-10-30，收尾卡 2026-11-03 master 判定完成）｜ 起始 2026-10-26
> 原卡：`e:/work/15-Tasks/_archive/2026-10-26-bfho-burnfenghuo/TASK.md` + `.../2026-10-30-bfho-followup/TASK.md`
> **口径（2026-11-23）**：任务业务上已完成。本卡以**库内实际存储过程与对象为准**，文档文字若与库内不一致，一律以库内为准。下方遗留项仅作历史记录，不再跟踪。

## 一句话

按 OA 单优化 BFHO「烽火老化测试」插件的扫描事务过程 `dbo.Txn_BurnFengHuoDoMethod`（基板正式库）：② 老化结果为 OK 的记录允许二次录入 NG（更新原记录）；③ 老化结果只允许 OK / NG；④ 老化前必须已完成 DIP 上线扫描。需求 ①「只有指定机型扫描生效」master 明确不做。

**只改过程**：不改表结构、不动页面、不动报表。

## 变更单要点（2026-11-30 变更单原文口径）

- **详细变更计划**：改基板正式库 `OrBitXIZC`（`172.16.9.111`）存储过程 `dbo.Txn_BurnFengHuoDoMethod`。老化结果服务端收口（非法结果拒绝 + 成功出口清结果栏）；老化前校验 `DCUpLineScan` 有无该 `LotSN`（只判存在、不判 `OfflineDate`）；二次录入改为更新原记录（结果、不良原因、更新人），不新增行。测试库编译验证 → 正式库底本核对 → 受控通道分两次执行（10-29 17:54 上「只收 OK/NG」，10-30 09:55 上「上线校验 + 二次录入」）→ 每次回查 `modify_date` + 字符数 17,250 + 特征词 → 刷新 `sp/` 快照。
- **评估变更影响**：只影响 BFHO 扫描入口；该插件只记录老化数据，不产生过站、不改工单与工序状态。历史约 50 万条老化记录原样保留，新规则只对变更后生效。每次扫描写面不变，仍是固定 6 行（主表 1、数据链 1、调试日志 4）。现场三处行为变化：结果栏非法字符录不进；未做过 DIP 上线扫描的批号被拦；同批号可再扫一次改判。**已知连带影响**：改判为 NG 会拉低 `BurnQueryByLotDoMethod` 的 OK 计数，跌破「老化数量未达工单数量 20%」门槛可能挡住 DIP 下线（属需求本意，卡生产再议）。
- **B 计划/回退**：回退底本 `support/_rollback/20261029_bfho/` 三份按粒度可选 —— `baseline_50.sql`（撤二次录入改判，保留「只收 OK/NG」+「上线校验」）、`baseline_49.sql`（再撤上线校验，只保留「只收 OK/NG」）、`baseline.sql`（完全回到变更前）。执行整份 `ALTER PROCEDURE` 覆盖，分钟级完成，不锁表不停机。**数据面无需回滚**：未改结构未迁数据，已发生的二次录入可由 `BurnFengHuoDebugLog`（`StepName='二次录入_更新'`）逐条定位。优先方案：判据过严直接在过程内放宽，不回退整份过程。
- **经验总结**：① 「加下拉」早已实现（结果字段本就挂了 OK/NG 值列表），问题在客户端可编辑，库内 528 个值列表字段没有一个配了校验或锁死开关 —— 配置层解决不了的只能回服务端收口，判断需求要按「能不能拦住」看；② 1,790 条脏值是「一次错、连锁传染」（成功出口只清扫描框不清结果栏，一人一天刷出 1,547 条），治理脏数据先切断传染链再谈清历史；③ 不能靠猜列名判断行为（PC 端按结果集第一列取值、不看列名）；④ 防重要靠唯一约束（`EXISTS` 先查后插有竞态，实测已有 3 组同秒双插）；⑤ 规则要服从现场（「允许更新就行」砍掉全部分支）；⑥ 上线验证只认库内事实（`modify_date` + 正文字符数 + 特征词命中，不看「执行成功」回显）；⑦ 代码上线 ≠ 验收通过。

## 涉及环境

| 环境 | 库 / 主机 | 状态 |
|---|---|---|
| 基板正式 | `OrBitXIZC` @ `172.16.9.111`（实例 `MTCS036`） | 已上线（2026-10-29 17:54 + 2026-10-30 09:55:35） |
| 基板测试 | `JIBAN` @ `192.168.0.21`（实例 `MTCS0021`） | 编译验证用（返回码 0，正文逐字一致） |

## 交付台账

| 需求 | 件 | 位置 | 正式库 |
|---|---|---|---|
| 3-① 只收 OK/NG | `JBPROD_48_Txn_BurnFengHuoDoMethod_ResultGuard.sql` | `szmtc-jb-prod/deliverables/` | 已上线 2026-10-29 17:54:39 |
| 4 老化前须已上线 | `JBPROD_49_..._UplineGuard.sql` | 同上 | **作废** —— 内容已并入 50 号件，不要再单独执行 |
| 4 + 2 上线校验 + 二次 NG | `JBPROD_50_Txn_BurnFengHuoDoMethod_ReJudge.sql` | 同上 | 已上线 2026-10-30 09:55:35 |

50 号件正文 SHA256（去头注释）`DD6E627E44165BDE…`，17,249 字符；正式件与测试件正文逐字一致。

## 关键结论

- **定位链**：`BFHO` → `SPI100000334` / `MTO1000001AW`（`BurnFengHuo`，Type=50、`IsRunObjectScript=1`）→ `Txn_BurnFengHuoDoMethod`；报表 `BFHL` → `MTD1000002E2` → `Query_BurnFengHuoLotQueryDoMethod`。「写入老化报表」= 往 `BurnFengHuoLot` 插一条记录，**报表侧不能防呆，防呆只能做在扫描过程里**。
- **插件性质**：只记录老化数据，不产生过站、不改工单/工序状态。唯一外部依赖是 DIP 下线那侧主动来读它的 OK 计数。
- **写面**（每扫一次固定 6 行）：`BurnFengHuoLot` 1、`DataChainFengHuo` 1（`BurnScan`→`BurnComplete`）、`BurnFengHuoDebugLog` 4。
- **下拉早就配好**（`IsValueListUsage=1`、`ValueList='PDA_FAResult_ViewList'` 返回 OK/NG）；库内没有「锁死下拉」开关 ⇒ 只能在过程侧收口。
- **需求 4 判据只有一条**：`DCUpLineScan` 里有没有这个 `LotSN`。**不判 `OfflineDate`** —— 加了会卡住「已下线批号二次录 NG」。实证：上线→老化间隔 10 分钟 ~ 14.5 小时，`OfflineDate` 早于老化时间的 0 条。
- **需求 2 落库口径**（master 2026-10-30 定）：有记录就 `UPDATE` 原记录，不新增行、不做分支判定，「填什么写什么」。`EndTime` 不动（保留首次扫描的真实老化结束时间），更新痕迹靠 `DataChainFengHuo`（`BurnComplete`→`BurnUpdate`）+ `BurnFengHuoDebugLog`（`二次录入_更新`）。代价：`UPDATE … WHERE LotSN=@ScanSN` 无条件，同批号多行会一起更新；NG 能改回 OK；二次录 NG 不填不良原因会把原原因清空。
- **`EndOperator` 不是新字段**：2026-07-14/15 有 3 条历史非空记录，之后一直为空 ⇒ 不能拿它判断「是否二次录入过」，要看 `BurnFengHuoDebugLog.StepName='二次录入_更新'`。
- **校准记录**：「空值已被 3.3 兜走，直接 `NOT IN`」**不成立**（3.3 的兜底在校验链之后）⇒ 正确写法 `ISNULL(@BurnResult,'') <> '' AND @BurnResult NOT IN (N'OK', N'NG')`。

## 库内现状（2026-11-23 复核基板正式）

| 项 | 实测 | 对照结清时（2026-11-03） |
|---|---|---|
| `Txn_BurnFengHuoDoMethod` | **17,250 字符**，ANSI/QI=1/1，`modify_date` **2026-10-30 09:55:35.767** | 一致（自 10-30 未再改） |
| `BurnFengHuoLot` 行数 | 628,407 | 10-30 时约 498,680 |
| `DataChainFengHuo` 行数 | 630,924 | — |
| `BurnFengHuoDebugLog` 行数 | 2,606,679 | 10-30 时约 197 万 |
| `二次录入_更新` 日志 | **2,546 条**（最新 2026-11-23 16:10） | 43 条 ⇒ **二次录入路径已被大量真人调用** |
| 其中带 NG 的 | **64 条** | 0 条 ⇒ ✅ **OK→NG 改判已真实验收通过**（结清时判定的唯一真验收项） |
| 其中带 OK 的 | 2,483 条 | 43 条 |
| `QcResult='NG'` 记录 | 全库 91 条，2026-10-30 起 59 条 | 0 条 |
| `QcResult` 非法值 | 仍 **1,790 条**（`5`×1,702 / 空×34 / 料号×27 / `0`×16 / `R`×9 / `000104agl3`×4） | 未做 |
| `BurnFengHuoLot.LotSN` 唯一索引 | **无**（`sys.indexes` 无 LotSN 索引） | 未建 ⇒ 并发双插根因仍在 |

## 结清时未做的 6 项（现状见上表）

1. ~~现场实扫验证二次 NG~~ → **已达成**（64 条 NG 改判）。
2. 需求 3-② 扫完清结果栏 —— 未做。
3. 报表 `QcResult` 挂值列表（`SysMetadataQuery.QcResult` 挂 `PDA_FAResult_ViewList`，纯配置）—— 未做。
4. 历史 1,790 条脏值清洗 —— 未做，映射规则待定。
5. `BurnFengHuoLot.LotSN` 唯一索引 —— 未建（须先清 3 组已存在重复）。
6. `BurnDeviceNo` 是否防呆（实测存在 `1234` / `lh001` / `LH00002` 等非设备号）—— 未做。

master 2026-11-03 判定结清并归档，上述未做项不再跟踪；如需处理另建卡。

## 交付物实体位置（未搬入本仓库）

| 内容 | 路径 |
|---|---|
| 主卡 / 收尾卡 | `e:/work/15-Tasks/_archive/2026-10-26-bfho-burnfenghuo/`、`.../2026-10-30-bfho-followup/` |
| 交付件 48 / 50 | `e:/work/10-Projects/szmtc-jb-prod/deliverables/JBPROD_48_…ResultGuard.sql`、`JBPROD_50_…ReJudge.sql` |
| 回滚底本（三份） | `e:/work/10-Projects/szmtc-jb-prod/support/_rollback/20261029_bfho/` |
| 生成脚本（可重跑） | `e:/work/10-Projects/szmtc-jb-prod/support/_gen/build_bfho_rejudge.py` |
| 功能档案 / 逐项解法 | `e:/work/10-Projects/szmtc-jb-prod/docs/functions/bfho-burnfenghuo.md`、`docs/bfho-demand-issues.md` |
| 过程快照 | `e:/work/10-Projects/szmtc-jb-prod/sp/dbo/Txn_BurnFengHuoDoMethod.sql`（manifest `2026-10-30 09:55:35.767`） |

## 后续改动怎么落

- 改 `Txn_BurnFengHuoDoMethod` 前先 `procedure` 拉正文，与快照比对。
- 上线回查口径：`modify_date` 变 + 正文字符数 + ANSI/QI=1/1 + 特征词 `@OldQcResult` / `DCUpLineScan` / `二次录入完成：` 全部命中，且 `@OldOkCount` / `@InputResult` 必须为 0（历史分支已清）。
- ⚠️ `BurnFengHuoDebugLog` 已 260 万行、`BurnFengHuoLot` 62 万行 —— 加统计/清洗前先按索引列收窄，别全表扫。
