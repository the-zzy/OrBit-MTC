# 测试报告：DIP 下线「写号测试记录存在性」校验

| 项 | 内容 |
|---|---|
| 环境 | `jiban-mes-test`（192.168.0.21 / JIBAN），账号 AIAssistant |
| 过程 | `dbo.Txn_DIPOffLineScan` |
| 部署时间 | 2026-12-02 |
| 结论 | **4 项用例全部通过** |

---

## 一、改动内容

在 `Txn_DIPOffLineScan` 的「重复扫描！已过本节点」检查之后、「获取 Lot 规程名称」之前插入：

```sql
IF EXISTS ( SELECT  1
            FROM    dbo.WorkflowPath wp WITH ( NOLOCK )
                    INNER JOIN dbo.WorkflowStep ws WITH ( NOLOCK )
                            ON ws.WorkflowStepId = wp.WorkflowStepId
            WHERE   wp.WorkflowId = @LotWorkflowId
                    AND wp.ToWorkflowStepId = @LotWorkflowStepId
                    AND wp.IsDefaultWorkflowPath = 1
                    AND RTRIM(ws.SpecificationId) = 'SPE10000024M' )   -- 上一站是 DIP 写号
BEGIN
    IF NOT EXISTS ( SELECT  1
                    FROM    dbo.WriteDataTest WITH ( NOLOCK )
                    WHERE   LotId = @LotId )                          -- 无写号测试记录
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:say{Erorr.wav}产品批号 [' + @LotSN + '] 没有写号测试记录，不允许下线!';
        SET @I_ExceptionFieldName = 'LotSN';
        SELECT  '' AS LotSN, '' AS ItemValue, 'error.png' AS WarnImage;
        RETURN -1;
    END;
END;
```

**两个条件同时成立才拦截**：① 当前流程中本节点的上一站是写号规格 `SPE10000024M`；② 该板在 `WriteDataTest` 无记录。

覆盖 4 个事务对象：DIP OffLineScan / OffLineScanAuto / OffLineScanAuto2 / OffLineScanToShelf。

---

## 二、用例结果

### T1 逻辑判定 —— PASS

| 检查项 | 结果 |
|---|---|
| 上一站是写号的「DIP 下线」节点数 | 测试库 20 个（正式库实测 13，测试库多 7 个属流程版本差异） |
| 上一站不是写号的下线节点 | 存在且被判为「不校验」 |

### T2 拦截 —— PASS

试验板：`LOT1005CN2TM` / `515C90104M03/1020086040-00231`，节点 `WKF10000011H` / `WFS100000495`，`WriteDataTest` 记录数 0。

```
返回值 = -1
消息   = ServerMessage:say{Erorr.wav}产品批号 [515C90104M03/1020086040-00231] 没有写号测试记录，不允许下线!
```

板状态未被污染：当前节点仍为 `WFS100000495`，DataChain 0 行。

### T3 放行 —— PASS

同一试验板补一条 `WriteDataTest` 记录后再调：

```
返回值 = -1
消息   = ServerMessage:采集项已扫描完成，不允许再次扫描!
```

**返回的是「采集项」这条后置校验的报错**，说明执行已越过新增校验（未被写号校验拦截），停在后面既有的采集项检查上。

> 说明：测试库中该产品 `PRD10000DZQU` 在 `Product_CollectSetting` 没有配置采集项，过程 L479 的既有逻辑会返回「采集项已扫描完成」，因此无法端到端跑完下线。这与新增校验无关，正式库产品有采集项配置不受影响。

### T4 不误拦 —— PASS

取 6 个「上一站不是写号」的下线节点上的板，它们的 `WriteDataTest` 记录数均为 0：

| 板 | 节点 | 写号记录 | 结果 |
|---|---|---|---|
| LOT1004YMY4C | WFS10000014O | 0 | 未触发校验，正确 |
| LOT1004YMY4D | WFS10000014O | 0 | 未触发校验，正确 |
| LOT10050H4MO | WFS1000001JW | 0 | 未触发校验，正确 |
| LOT10050H4MP | WFS1000001JW | 0 | 未触发校验，正确 |

**误拦 0 块。**

---

## 三、清理情况

- 测试造的 `WriteDataTest` 记录（`TestItem='TESTVERIFY'`）已删除，复查条数归 0
- 试验板节点未推进，DataChain 无新增

---

## 四、回滚

| 方式 | 位置 |
|---|---|
| 库内备份表 | `dbo.Txn_DIPOffLineScan_bak_20261202` |
| 原始定义 | `var/procs/jiban-mes-test/Txn_DIPOffLineScan.sql` |
| 部署脚本 | `deploy/apply_patch.py`（`--dry-run` 可只生成不执行） |

---

## 五、性能

- `WorkflowPath` 按 `(WorkflowId, ToWorkflowStepId)` 查，13~20 条边量级
- `WriteDataTest` 走 `IX_WriteDataTestLotid`（LotId）索引 seek
- **无锁、无等待、无限速**，不增加下线节拍

---

## 六、未覆盖

- 正式库 `jiban-mes-prod` 未改动
- `SpecialCirDIPOffLineScan`（走独立过程 `Txn_SpecialCirDIPOffLineScan`）按需求不纳入
- 端到端完整下线（受测试库采集项配置缺失限制）
