# 执行提示词：DIP 写号漏过站 / 下线连续过站 竞态复现

> 用途：把下面「提示词正文」整段交给 AI 会话（或工作台 super-agent）即可驱动执行。
> 配套：`TEST_PLAN.md`（完整计划）、`scripts/race_lotmove.py`、`scripts/check_chain.sql`。

---

## 提示词正文（复制以下内容）

```text
在基板 MES **测试库**（MCP: jiban-mes-test / 192.168.0.21 JIBAN）复现并验证一个已知的数据链竞态缺陷。

## 背景（已确认，不要重新推翻）
炉后目检站同一块板在同一秒被扫两次时，两个事务并发推进数据链，导致：
- 写号节点（WFS10000049C / 规格 SPE10000024M）在移站履历里消失
- 下线节点（WFS100000495）多出一条过站记录
- 正式库实证：198 板样本中 78 组同秒重复 DC 行，100% 同 UserId + 同 WorkcenterId；042xx 段 100 板中 36 板跳过写号

根因在 dbo.TxnBase_LotMove：
- L249 UPDATE Lot 写入新节点
- L268 UPDATE 之后【再回读一次】Lot，把 @fWorkFlowStepID 写进 DataChainMove.ToWorkflowStepId（L328）
- 隔离级别 READ UNCOMMITTED + 全部 Lot(NOLOCK) 读取 → 并发时 A 回读到 B 刚写的值
- 结果：DataChain 用内存里的 @RealWorkflowStepId（正确），DataChainMove 用回读值（串号）

触发侧在 dbo.Txn_DCStoveStationScan：
- L280 `IF EXISTS (SELECT * FROM DCStoveStationScan WHERE LotSN=@LotSN AND Side=@Side) → '已扫描!'`
- L941 才 INSERT INTO DCStoveStationScan；该表除 PK 外无任何唯一约束 → 两笔并发都通过 L280

## 硬约束
1. **只写测试库 jiban-mes-test，绝对不碰正式库 jiban-mes-prod**（正式库只允许只读 SELECT 比对）
2. 涉及过程改动（修复方案验证）**只在测试库改**，且改前先把正式库版本留在 var/procs/jiban-mes-prod/（已有），改后用 scripts/proc_local.py --source jiban-mes-test 拉回做 diff
3. **不得加入任何限速、等待、加锁**（不加 WAITFOR、不加 SERIALIZABLE、不加 sp_getapplock、不加节流）——修复后并发吞吐不得劣化
4. 大表纪律：Lot 1.44 亿行 / DataChain 9.34 亿行 / DataChainMove 3.96 亿行 / DCStoveStationScan 1.64 亿行
   - 一律带 LotId 等值条件走索引 seek（IX_Lot_V2024_LotSN / idex_datachainlotid / IX_DataChainMoveLotid）
   - 禁止裸 SELECT *、禁止无 ORDER BY 的裸 TOP、禁止无过滤全表
   - 大结果落 var/*.json 再本地筛，不要灌进对话
5. 改存储过程必须遵守 .claude/skills/stored-procedure-rules/SKILL.md：禁止显式事务、必须 TRY/CATCH、统一 RETURN 0/-1 且消息带 ServerMessage: 前缀、单行 SELECT 前先 SET @var=''
6. 每一步做完先报结论再继续；不要长篇复述计划

## 试验料（已核实可用，勿重新找）
- 主力：MOId = MOD10000HOF8，130 块干净料停在 WorkflowStepId = WFS100000494（SMT 炉后目检 1.0，规格 SPE10000019B），
  NextWorkflowStepId = WFS10000049C（DIP 写号），默认路径 494 → 49C → 495（DIP 下线）→ 4J6（手压测试）
  例：LOT1006PKA4R / LOT1006PKA4S / LOT1006PKA4T / LOT1006PKA4U / LOT1006PKA4V / LOT1006PKA4W
- 对照：MOId = MOD10000F34T，仅 3 块（LOT1005VLB36/37/38）
- 取料条件：DataChainMove 0 条、DCStoveStationScan 0 条、无 WIPLockItem / WIPIsolationItem / ExceptionLot
- 每块料过站后节点即推进，**不可复用**

## 执行步骤

### 第 1 步：基线（先确认脚本和料都对）
    .venv/Scripts/python.exe -I tasks/jiban-mes-test/ops/dip-writenumber-race/scripts/race_lotmove.py --mode single --rounds 1
预期：DataChainMove 1 条 494 → 49C；DataChain 1 条 MOVE 且 PluginId=DSSS；Lot 当前节点 = 49C

### 第 2 步：并发复现（核心）
    .venv/Scripts/python.exe -I tasks/jiban-mes-test/ops/dip-writenumber-race/scripts/race_lotmove.py --mode race --rounds 50
- 脚本为每轮开 1 块新料，两个独立连接用 threading.Barrier 同瞬间发起两笔 TxnBase_LotMove
- 命中判据（脚本自动判定，见 analyze()）：
  a) DataChain 里缺 WFS10000049C  → 写号漏过站
  b) DataChainMove 到 WFS100000495 的记录 > 1 条 → 下线连续过站
  c) 同起点的两条移站目标不一致 → 回读串号
  d) DataChain.WorkflowStepId ≠ 对应 DataChainMove.ToWorkflowStepId
- 命中率应对照正式库量级（生产 43/100 板链错乱）。若 50 轮 0 命中，**不要判定为不复现**，改为：
  在两个线程的调用之间插入可控延迟（例如第二个线程 sleep 5~50ms）再试——因为两个事务必须重叠在
  「L249 UPDATE」与「L268 回读」之间才串号，纯同时发起可能都串行化过去了

### 第 3 步：溯源确认
用 scripts/check_chain.sql 对命中的料跑一遍（改 @LotId），确认 DataChainMove.ToWorkflowStepId 取自 L268 回读而非内存 @RealWorkflowStepId

### 第 4 步：防线验证（B 组）
- B-1：并发两次调 dbo.Txn_DCStoveStationScan（同 LotSN 同 Side）→ 预期 DCStoveStationScan 出现 2 行同 LotSN 同 Side
  （若被前置校验挡住：炉后目检过程有一堆时效类校验在测试库必然失败——钢网 60 分钟清洗 ToolClear、
  上料记录 30 分钟品质复核 MOLotOnRecord、料站表 LotOnSMT/PCBOnSMT、PersonInfo 工号。
  测试库 PersonInfo 没有 SC12xx 工号，要用数字工号如 1001714。
  优先改走第 4 步的替代方案：在测试库补上述脏数据，CreateDate/ClearScanTime 一律填 GETDATE()）
- B-2：确认该表除 PK 外无唯一索引
- B-3：串行两次调 → 第二次应被 L280 拦下返回「已扫描!」，证明只有并发能绕过

### 第 5 步：修复方案验证（每个方案单独跑，改过程只改测试库）
- C-1 条件更新 CAS（推荐）：TxnBase_LotMove L249 改
      UPDATE Lot SET ... WHERE LotId = @LotId AND WorkflowStepId = @OldCurrentStepId
  随后判 @@ROWCOUNT，为 0 则 SET @I_ReturnMessage = 'ServerMessage:重复扫描！批号[' + @LotSN + ']已被其他事务推进' 并 RETURN -1
  预期：并发两笔变为一笔成功一笔被拒；DataChainMove 只 1 条且 494 → 49C 正确；写号不再漏过站
  **注意**：Lot 表 37 列无 rowversion，CAS 只能用 WorkflowStepId 谓词。改前先确认
  「同一批号合法连续两次经过同一节点」的场景不会被误判为冲突
- C-2 唯一约束：DCStoveStationScan 加 UNIQUE (LotSN, Side)
  预期：B-1 的并发插入一笔报唯一键冲突，拦在表层不进 TxnBase_LotMove
  评估：1.64 亿行的表加唯一索引的代价与耗时；确认存量数据本身没有重复（否则索引建不上）
- C-3 节点校验：Txn_DCStoveStationScan 增加「批号当前 WorkflowStepId 必须是炉后目检节点」判断
  预期：能拦串行重复；**并发时仍可能漏**（两笔都读到更新前的节点）→ 只能作辅助防线
- C-4 下线侧兜底：Txn_DIPOffLineScan 增加「本批号必须有写号记录」校验
  预期：缺写号记录的板被拦在站外。先确认所有 DIP 下线规格的下线前都确实经过写号，否则会误拦正常板

### 第 6 步：不降产能回归（D 组，硬门槛）
- D-1 单笔 TxnBase_LotMove 耗时：改前 vs 改后，不得变慢
- D-2 并发 50 笔**不同料**总耗时：改前 vs 改后，不得明显劣化
- D-3 并发 50 笔**同料**：同料冲突必须快速失败（不排队等待）
- 任一项劣化 → 方案不通过，回退重做

### 第 7 步：完整性回归（E 组）
- E-1 全链跑 494 → 49C → 495 → 4J6，每站一次：DataChain 与 DataChainMove 逐站一一对应，ToWorkflowStepId 与 DataChain.WorkflowStepId 完全一致
- E-2 走 DIP_SubmitWriteData 写号 + Txn_DIPOffLineScan 下线：DIPOrderSetItem.UseDate（MAC 实际写入时间）与写号过站时间一致，下线不产生重复记录

## 交付要求
- 每步输出：命令 → 实际结果 → 结论（命中/未命中）
- 命中时把该料的完整链（DataChain + DataChainMove）贴出来
- 最终汇总一张表：方案 / 复现是否被挡住 / 写号是否仍漏过站 / 性能是否劣化 / 结论
- 产物落到 tasks/jiban-mes-test/ops/dip-writenumber-race/ 下（新目录或文件），不要覆盖现有 TEST_PLAN.md
- 结论里明确区分：① 已验证事实 ② 推断 ③ 仍需现场确认
```

---

## 精简版提示词（只要核心动作）

```text
在基板 MES 测试库（jiban-mes-test）复现 DIP 写号漏过站的竞态，并验证修复方案。

根因：TxnBase_LotMove 在 L249 UPDATE Lot 后于 L268 回读 Lot，把回读值写进 DataChainMove.ToWorkflowStepId；
READ UNCOMMITTED + NOLOCK 下并发两笔事务会串号。触发侧 Txn_DCStoveStationScan L280 的「已扫描」检查
是读-判-插三步分离，且 DCStoveStationScan 无唯一约束，两笔并发都放行。

料：MOD10000HOF8 的 130 块干净料停在 WFS100000494（炉后目检），下游 49C（写号）→ 495（下线）。每块只可用一次。

动作：
1. .venv/Scripts/python.exe -I tasks/jiban-mes-test/ops/dip-writenumber-race/scripts/race_lotmove.py --mode single --rounds 1  做基线
2. 同脚本 --mode race --rounds 50 复现并统计命中率；若 0 命中，在两个线程间加 5~50ms 延迟再试
3. 用 scripts/check_chain.sql 对命中料溯源，确认 ToWorkflowStepId 取自回读
4. 只改测试库，验证：C-1 条件更新 CAS（UPDATE 加 AND WorkflowStepId=@OldCurrentStepId + 判 @@ROWCOUNT）、
   C-2 DCStoveStationScan 加 UNIQUE(LotSN,Side)、C-3 节点校验（只能防串行）、C-4 下线侧校验写号
5. 性能回归必须过：单笔耗时、并发 50 笔不同料总耗时不得劣化，同料冲突要快速失败不排队
6. 不得加限速/等待/加锁；只写测试库，正式库只读；大表必带 LotId 走索引 seek

交付：每步给「命令 → 结果 → 结论」，命中时贴完整链，最后一张方案对比表。
```
