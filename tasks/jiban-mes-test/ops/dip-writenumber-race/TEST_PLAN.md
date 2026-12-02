# DIP 写号漏过站 / 下线连续过站 —— 测试环境复现与修复验证计划

| 项 | 内容 |
|---|---|
| 目标环境 | `jiban-mes-test`（192.168.0.21 / JIBAN，2TB 共享测试库） |
| 关联环境 | `jiban-mes-prod`（172.16.9.111 / OrBitXIZC）—— 只读比对，不写 |
| 现象 | 炉后目检同秒双扫 → 写号节点漏过站 → 下线节点出现连续过站记录 |
| 状态 | 计划稿，**未执行任何写操作**；执行需单独授权 |

---

## 一、根因（已由正式库数据分析 + 过程源码确认）

### 1.1 竞态本体

`dbo.TxnBase_LotMove`（测试库与正式库**逐字节相同**，498 行 diff 为空）：

```sql
-- L63   读 Lot(NOLOCK)，@OldCurrentStepId = 当前节点
-- L249  UPDATE Lot SET WorkflowStepId = @RealWorkflowStepId, ...
-- L268  UPDATE 之后【再回读一次】Lot：
--       SELECT @fSpecID = SpecificationId, @fWorkFlowStepID = WorkflowStepId ...
-- L311  DataChain 行用内存里的 @RealWorkflowStepId
-- L328  DataChainMove 行用【回读到的】@fWorkFlowStepID  ← 竞态点
```

隔离级别 `READ UNCOMMITTED` + 全部 `Lot(NOLOCK)` 读取。两个事务同时推进同一批号时：

- 事务 A：`UPDATE Lot` 把节点写成 `49C`（DIP 写号）
- 事务 B：`UPDATE Lot` 把节点写成 `495`（DIP 下线）
- A 在 L268 回读，拿到的可能是 B 刚写进去的 `495`
- 结果：A 自己的 DataChain 记 `49C`，但 DataChainMove 记 `494 → 495`
- **写号那一站（49C）在移站履历里消失，下线多出一条**

### 1.2 双扫为什么能同时通过"已扫描"检查

`dbo.Txn_DCStoveStationScan`（测试库与正式库**竞态段完全一致**，仅差 2026-11-24 的 AB 面放行改动）：

| 位置 | 检查 | 问题 |
|---|---|---|
| L280 | `IF EXISTS (SELECT * FROM DCStoveStationScan WHERE LotSN=@LotSN AND Side=@Side) → '已扫描!'` | 读-判-插三步分离 |
| L941 | `INSERT INTO DCStoveStationScan` | 整个过程走完才插，**且表上无任何唯一约束**（只有 PK `DCStoveStationScanId` + 4 个非唯一索引） |

两笔并发请求都在对方 INSERT 之前完成了 L280 的检查 → 双双放行。

### 1.3 为什么"写号"节点没人拦

- 写号节点（`SPE10000024M` / `WFS10000049C`）**没有 MES 过站事务对象**：`WRITEMAC`、`DIPWRITE` 的按钮方法 `SQLDoTxn` 为空；写号过站由设备接口 `ADC_GetDipWriteData` / `DIP_SubmitWriteData` 产生，DataChain 里 PluginId 为空。
- `dbo.Txn_DIPOffLineScan`（下线）**只校验批号当前节点**，不校验 MAC 是否已写、不校验写号是否已过。

### 1.4 正式库实证（已确认）

- 198 板样本中 **78 组同秒重复 DC 行**，全部 size=2，**100% 同 UserId + 同 WorkcenterId** → 是同一操作员/客户端一秒内提交两次，不是两个工位撞车。
- 042xx 段 100 板中 **36 板**链路为「炉后目检 → DIP 下线」，跳过写号。

---

## 二、测试环境可用性（已核实）

| 检验项 | 结果 |
|---|---|
| `TxnBase_LotMove` | 测试库 ≡ 正式库，**diff 无输出** |
| `Txn_DCStoveStationScan` | 竞态段（L280 / L301 / L941 / L961）逐行一致；整体仅差 AB 面改动 |
| `Txn_DIPOffLineScan` | 测试库 ≡ 正式库，diff 无输出 |
| `DIP_SubmitWriteData` | 测试库 ≡ 正式库，diff 无输出 |
| `SysCheckSpecification` | 测试库 ≡ 正式库，diff 无输出 |
| `DCStoveStationScan` 唯一约束 | **无**（与正式库同样缺） |
| 数据规模 | Lot 1.44 亿 / DCStoveStationScan 1.64 亿 / DataChain 9.34 亿 —— 与正式库同量级 |

**结论：竞态在测试库可 1:1 复现。**

---

## 三、试验料（已选定，无需新建）

### 3.1 首选料：走完整链路（含写号 → 下线）

| 字段 | 值 |
|---|---|
| LotId | `LOT1006PKA4R` / `LOT1006PKA4S` / `LOT1006PKA4T` / `LOT1006PKA4U` / `LOT1006PKA4V` / `LOT1006PKA4W`（还有 ~124 块同工单） |
| LotSN | `515C90110M05Y/1011043606-00125` ~ `-00130` |
| MOId | `MOD10000HOF8`（工单 `1011043606`，产出 130 块） |
| WorkflowId | `WKF10000011H` |
| 当前节点 | `WFS100000494` = **SMT 炉后目检 1.0**，规程 `SPE10000019B` |
| 下一节点 | `WFS10000049C` = **DIP 写号 1.0**（规程 `SPE10000024M`） |
| 默认路径 | `494 → 49C`（`494 → 498` 单板维修为非默认，`CheckIsDefect_PathCondition`） |
| 数据干净度 | `DataChainMove` 0 条、`DCStoveStationScan` 0 条、`DataChain` 仅 1 条 START |
| 锁定状态 | WIPLockItem 0 / WIPIsolationItem 0 / ExceptionLot 0 |
| MOItemLot | 1 条（已建） |

> 该链 `494 → 49C → 495 → 4J6(手压测试)` 与出事批号 `515C55864M72` 完全同构。

### 3.2 备选料：规格不同但同构（用于对照组）

`LOT1005VLB36/37/38`（`515C90104M09/1010798801-05690~92`，MOId `MOD10000F34T`），同样停在 `WFS100000494`，`DataChainMove` 0 条。**该工单仅 3 块干净料**，只够做对照组，不够跑 A-3 命中率统计。

### 3.3 可用料总量（已实测）

| MOId | 干净可用料 | 说明 |
|---|---|---|
| `MOD10000HOF8` | **130 块** | 主力，够跑 A-3（50 轮）|
| `MOD10000F34T` | 3 块 | 对照组 |

`race_lotmove.py` 取料条件已实测可用（走 `IX_MOId_WorkflowId_WorkflowStepId` + `NOT EXISTS` 排除已过站的料）。

### 3.4 写号/下线链路完整性确认

| 节点 | WorkflowStepId | 规程 | 默认下一站 |
|---|---|---|---|
| SMT 炉后目检 1.0 | `WFS100000494` | `SPE10000019B` | `WFS10000049C` |
| DIP 写号 1.0 | `WFS10000049C` | `SPE10000024M` | `WFS100000495` |
| DIP 下线 1.0 | `WFS100000495` | `SPE10000019G` | `WFS1000004J6`（手压测试） |

---

## 四、绕过校验的做法（不改生产逻辑）

炉后目检过程 `Txn_DCStoveStationScan` 前置校验很多，其中**时效类**校验在测试库必然失败（数据是历史快照）：

| 校验 | 生产现场 | 测试库现状 | 绕过办法 |
|---|---|---|---|
| L206 `MOLink` AB反转 | 无此关系 | 无此关系 | 不需要绕 |
| L194 `PersonInfo` 工号存在 | SC1227~SC1230 等 | 测试库 PersonInfo **无 SC12xx 工号** | 用 `PersonInfo` 里存在的数字工号（如 `1001714`），`@Operator` 传该值 |
| L398 `MOLotOnRecord` 上料记录 | 当日 | 2024/2026-10-24 旧数据 | 用 `MOD10000JWMZ` 配套齐的料，或**直接调 `TxnBase_LotMove` 跳过炉后过程** |
| L406~460 品质 30 分钟未复核 | 有复核 | `MOLotOnRecord.CreateDate` 远早于 GETDATE()-1 → 条件不成立 | 自然不触发 |
| L464 `ToolCollect` 钢网记录 | 当日 | `MOD10000HOF8` 有 6 条，`MOD10000F34T` 有 6 条 | 选 `MOD10000HOF8` 即通过 |
| L580 钢网 60 分钟清洗 | 有 | `ToolClear.ClearScanTime` 过期 → **会拦** | 见 §四.1 |
| L830 `SMTStoveStationCheckDoMethod` 料站表 | 有 | `MOD10000JWMZ` 有 `LotOnSMT` 445 条 / `PCBOnSMT` 60 条 | 用 `MOD10000JWMZ` 配套料 |
| L87 `SysCheckSpecification` | 通过 | `MESTxnObjectSpecification` 已维护 `DC StoveStation Scan ↔ SPE10000019B` | 不需绕 |

### 四.1 首选路线：**绕开炉后目检过程，直接并发调 `TxnBase_LotMove`**

**理由**：`TxnBase_LotMove` 本身不依赖上料/钢网/清洗/料站表等时效数据 —— 它只读 Lot、算路径、UPDATE Lot、写 DataChain/DataChainMove。竞态窗口（L249 UPDATE → L268 回读）100% 落在这一个过程里。

- **绕过内容**：不调 `Txn_DCStoveStationScan`，直接 `EXEC dbo.TxnBase_LotMove @LotSN=..., @I_OrBitUserId=..., @I_PlugInCommand='DSSS'`
- **绕过理由**：炉后目检过程只是竞态的**触发器**，不是竞态本身；且 `DSSS` 插件命令在 `TxnBase_LotMove` 里会写进 DataChain 的 PluginId，能保持链上插件名与生产一致。
- **副作用**：`DCStoveStationScan` 表不会有记录 → 需在验证时区分「炉后目检扫描记录缺失」是预期的。

### 四.2 次选路线：走完整 `Txn_DCStoveStationScan`

需要补测试库脏数据（**只写测试库**）：
1. `MOLotOnRecord` 造一条 `MOD10000HOF8 / WKC1000001ML / Side='A'` 的上料记录，`CreateDate = GETDATE()`，`QCCheckFlag = 1`
2. `ToolClear` 造一条 `ClearScanTime = GETDATE()`、`IsActive = 1`
3. `ToolClean` 造一条 `CreateDate = GETDATE()`
4. `LotOnSMT` / `PCBOnSMT` 补 `MOD10000HOF8` 的记录
5. `PersonInfo` 造一个测试工号（`IsActivity=1`），`SysUser` 里对应用户带 `WorkcenterId`

---

## 五、测试用例

### 用例组 A：竞态复现（核心，验证根因）

**前置**：每轮取 1 块未过站的料（3.1 列表），单线程先跑一次做基线，其余用于竞态轮次。

| 编号 | 步骤 | 预期 |
|---|---|---|
| **A-1 基线** | 单连接调 1 次 `TxnBase_LotMove` | `DataChainMove` 1 条：`494 → 49C`；`DataChain` 1 条 MOVE，PluginId=`DSSS`；Lot 当前节点 = `49C` |
| **A-2 并发双调** | **两个独立连接**，同一秒、同一 LotSN、各自调 1 次 `TxnBase_LotMove`（线程同时起跑） | 竞态命中时：<br>• `DataChainMove` 出现 **2 条** `494 → X`<br>• 两条 `X` 不一致（一条 `49C` 一条 `495`）或两条都是 `495`<br>• `DataChain` 里 **`49C` 缺失**（写号漏过站）<br>• `DataChainMove` 出现 **`495`**（下线被记成炉后直跳下线） |
| **A-3 竞态窗口量化** | 重复 A-2 共 N=50 轮（不同料），统计命中轮次 | 命中率应与正式库同秒双扫比例同量级（生产 ~40%：43/100 板链错乱、78 组同秒重复） |
| **A-4 回读值溯源** | 命中后比对两条 `DataChainMove.ToWorkflowStepId` 与 `DataChain.WorkflowStepId` | 证明 `ToWorkflowStepId` 取自 L268 回读（会拿到对方事务的值），而非内存中的 `@RealWorkflowStepId` |

**命中判定 SQL**（每块料跑一次）：

```sql
SELECT dc.WorkflowStepId, dc.PluginId, dc.CreateDate, dm.ToWorkflowStepId, dm.CreateDate AS MoveDate
FROM dbo.DataChain dc
LEFT JOIN dbo.DataChainMove dm ON dm.DataChainId = dc.DataChainId
WHERE dc.LotId = @LotId
ORDER BY dc.CreateDate;
```

**命中特征**：`DataChain` 有行而对应 `DataChainMove.ToWorkflowStepId` ≠ `DataChain.WorkflowStepId`；或 `DataChain` 缺 `WFS10000049C` 而 `DataChainMove` 有 `WFS100000495`。

### 用例组 B：现有防线为什么没拦住（验证分析结论）

| 编号 | 步骤 | 预期 |
|---|---|---|
| **B-1** | 同秒并发两次调 `Txn_DCStoveStationScan`（同 LotSN 同 Side） | 两笔都过 L280 检查 → `DCStoveStationScan` 出现 **2 行同 LotSN 同 Side** |
| **B-2** | 检查表约束 | `DCStoveStationScan` 除 PK 外无唯一索引 → 物理上允许重复行 |
| **B-3** | 串行两次（不并发） | 第二次被 L280 拦下，返回「已扫描!」→ **确认只有并发才能绕过** |

### 用例组 C：修复方案验证（各方案独立跑一遍用例组 A）

| 方案 | 改动位置 | 预期结果 |
|---|---|---|
| **C-1 条件更新（CAS）** | `TxnBase_LotMove` L249 改 `UPDATE ... WHERE LotId=@LotId AND WorkflowStepId=@OldCurrentStepId`，随后判 `@@ROWCOUNT`；为 0 则返回「重复扫描」并退出 | A-2 变为：两笔中 **一笔成功、一笔被拒**；`DataChainMove` 只有 1 条且 `494→49C` 正确；**写号不再漏过站** |
| **C-2 唯一约束** | `DCStoveStationScan` 加 `UNIQUE (LotSN, Side)` | B-1 变为：并发插入 **一笔失败**（唯一键冲突）→ 拦在表层，不进 `TxnBase_LotMove` |
| **C-3 节点校验** | `Txn_DCStoveStationScan` 增加「批号当前 `WorkflowStepId` 必须是炉后目检节点」判断 | 拦**串行**重复（当前节点已不是炉后 → 拒）；**并发时仍可能漏**（两笔都读到更新前的节点）→ 只能作辅助防线 |
| **C-4 下线侧兜底** | `Txn_DIPOffLineScan` 增加「本批号必须有写号记录」校验 | 缺写号记录的板被拦在站外 → 堵住「没写号就上站」 |

### 用例组 D：性能与产能回归（不能加限速）

| 编号 | 步骤 | 预期 |
|---|---|---|
| **D-1** | 单笔 `TxnBase_LotMove` 耗时，改前 vs 改后 | 改后不增加（CAS 是一次 UPDATE 的谓词扩展，不加锁） |
| **D-2** | 并发 50 笔不同料（非同料）总耗时，改前 vs 改后 | 无明显劣化（不加 `WAITFOR`、不加 `SERIALIZABLE`、不加 `sp_getapplock`） |
| **D-3** | 并发 50 笔**同料** | 同料冲突走 CAS 快速失败（不等锁），**不产生排队等待** |

### 用例组 E：数据链完整性回归

| 编号 | 步骤 | 预期 |
|---|---|---|
| **E-1** | 全链跑一遍 `494 → 49C → 495 → 4J6`，每站一次 | `DataChain` 与 `DataChainMove` 逐站一一对应，`ToWorkflowStepId` 与 `DataChain.WorkflowStepId` 完全一致 |
| **E-2** | 走 `DIP_SubmitWriteData` 写号 + `Txn_DIPOffLineScan` 下线 | `DIPOrderSetItem.UseDate`（MAC 写入时间）与写号过站时间一致；下线不产生重复记录 |

---

## 六、执行方式

### 6.1 并发必须用独立连接

`mcp__jiban-mes-test__execute` 是串行的，且带参调用有已知缺陷（dict key 被当值）。
**并发测试必须用一次性直连脚本**：

```
.venv/Scripts/python.exe -I scripts/xxx.py      # 脚本内用 pymssql 开两个连接
```

脚本模板：`scripts/race_lotmove.py`（已附，见 §六.2）。

### 6.2 并发脚本要点

```python
# 两个线程，各自 new 一个 pymssql 连接（连接不能共用）
# 用 threading.Barrier 保证同一瞬间发起
# 每次只对 1 块料打一发并发，跑完这块料就弃用（避免残留状态污染下一轮）
```

### 6.3 查询纪律

- `Lot` / `DataChain` / `DataChainMove` 是 P0/P1 大表（1.44 亿 / 9.34 亿 / 3.96 亿行）：
  - 一律**带 `LotId` 等值条件**走 `IX_Lot_V2024_LotSN` / `idex_datachainlotid` / `IX_DataChainMoveLotid` 索引 seek
  - 禁止 `SELECT *`、禁止裸 `TOP`、禁止无过滤全表
- 大结果落 `var/*.json` 再本地筛，不进对话
- 正式库只读，不做任何写操作

---

## 七、执行顺序建议

```
1. A-1 基线（单连接，先确认脚本和料都对）
2. A-2 / A-3 并发复现 + 命中率
3. A-4 溯源确认回读值来源
4. B-1 / B-2 / B-3 防线验证
5. C-1 改 CAS → 重跑 A 组 → 对比
6. C-2 加唯一约束 → 重跑 B 组 → 对比
7. C-3 / C-4 → 各自重跑相关组
8. D 组性能回归（确认不限速）
9. E 组完整性回归
```

---

## 八、风险与注意

| 项 | 说明 |
|---|---|
| 测试库是 2TB 共享库 | 大查询会拖累同机其他环境（GY-MES 不可访问）；严格按 §六.3 纪律 |
| 试验料会被写脏 | 3.1 的 130 块料一旦过站就推进节点，不可复用；A-3 需要 50 块以上，需按工单 `MOD10000HOF8` 备料或换 `MOD10000F34T` / `MOD10000HOF8` 以外的工单 |
| 改过程只在测试库 | C 组如需改 `TxnBase_LotMove` / `Txn_DCStoveStationScan`，**只改测试库**（正式库有 `zhuozheny` 可 ALTER 权限，但按"不要直接修改"的要求，正式库一律不动） |
| 改过程前先备份 | 把正式库版本的两份过程源码留在 `var/procs/jiban-mes-prod/`（已有），测试库改后用 `scripts/proc_local.py --source jiban-mes-test` 拉回做 diff |
| 存储过程硬规则 | 改过程遵守 `.claude/skills/stored-procedure-rules/SKILL.md`：禁止显式事务、必须 TRY/CATCH、统一 `RETURN 0/-1` + `ServerMessage:` 前缀、`SET @var=''` 前置单行 SELECT |
| C-1 CAS 的边界 | `Lot` 表**无 rowversion 列**（37 列，只有 PK `PK_Lot_V2024` on LotId），所以 CAS 只能用 `WorkflowStepId` 谓词，无法用版本号；需确认「同一批号连续两次合法推进」的场景（如过站后又回到同节点）不会被误判为冲突 |

---

## 九、附件

| 文件 | 说明 |
|---|---|
| `scripts/race_lotmove.py` | 并发双调脚本（直连测试库，两个独立连接 + Barrier） |
| `scripts/check_chain.sql` | 单板链完整性校验 SQL（A-2/A-4/E-1 用） |
