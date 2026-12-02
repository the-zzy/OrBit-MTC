# 上线记录：DIP 下线「写号测试记录存在性」校验

| 项 | 内容 |
|---|---|
| 上线时间 | 2026-12-02 15:09:16 |
| 环境 | `jiban-mes-prod`（172.16.9.111 / OrBitXIZC） |
| 过程 | `dbo.Txn_DIPOffLineScan` |
| 变更 | 新增写号测试记录存在性校验（原位插入，其余逻辑未动） |
| 回滚 | 库内备份表 `dbo.Txn_DIPOffLineScan_bak_20261202` |

---

## 一、生效行为

在 DIP 下线站扫批号时，**同时满足两个条件才拦截**：

1. 本流程中，`DIP下线` 节点（`SPE10000019G`）的**上一站是 DIP 写号**（`SPE10000024M`）
2. 该板在 `dbo.WriteDataTest`（写号测试记录表）**查不到任何记录**

拦截提示：

```
产品批号 [xxx] 没有写号测试记录，不允许下线!
```

其他 45 个「上一站不是写号」的下线节点**不受影响**。

## 二、覆盖范围

| 事务对象 | 是否生效 |
|---|---|
| DIP OffLineScan | 生效 |
| DIP OffLineScanAuto | 生效 |
| DIP OffLineScanAuto2 | 生效 |
| DIP OffLineScanToShelf | 生效 |
| SpecialCirDIPOffLineScan | 不生效（独立过程，按需求不纳入） |

## 三、现场观察要点

- 正常板：扫批号后照常下线，**无任何新增提示**
- 跳站板（无写号测试）：被拦，提示「没有写号测试记录，不允许下线!」
- 若出现**正常板被拦**，立即执行回滚

## 四、回滚

```sql
USE OrBitXIZC;
DECLARE @def NVARCHAR(MAX);
SELECT @def = definition FROM sys.sql_modules WHERE object_id = OBJECT_ID('dbo.Txn_DIPOffLineScan');
-- 从备份表取原始定义执行
SELECT definition FROM dbo.Txn_DIPOffLineScan_bak_20261202;
```

备份表单行 `definition` 就是改动前的完整过程定义，把其中的 `CREATE PROCEDURE` 改成 `ALTER PROCEDURE` 执行即可还原。

原始定义同时留存在：`var/procs/jiban-mes-prod/Txn_DIPOffLineScan.sql`（改动前拉取，32439 字节）。

## 五、性能

- `WorkflowPath` 按 `(WorkflowId, ToWorkflowStepId)` 查，13 条边量级
- `WriteDataTest` 走 `IX_WriteDataTestLotid`（LotId）索引 seek
- 无锁、无等待、无限速，不影响下线节拍

## 六、相关

- 测试报告：`tasks/jiban-mes-test/ops/dip-writenumber-race/deploy/TEST_REPORT.md`
- 部署脚本：`tasks/jiban-mes-test/ops/dip-writenumber-race/deploy/apply_patch.py`
- 问题分析：`tasks/jiban-mes-prod/ops/dip-writenumber-race/HANDOFF.md`
