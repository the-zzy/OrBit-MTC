# 测试库行为验证操作单（第一批）· 总装 MES 测试库 `zongzhuang-mes-test`

> 目的：补齐审查（编号 `ac4b20d1d04f40f699132421979ce1a1`，deploy=true）要求的写行为实测证据。
> 缺这份证据，正式库发布会被拦（静态审查本身零阻断）。
> 执行人需要有该测试库的写权限（SSMS / 有写权限的直连脚本）。
> 执行后把每步的**实际行数/结果**填回本文件末尾「实测记录」表，或直接贴给 Agent 补进 `VERIFICATION.md`。

## 前置

- 目标：**测试**库 `zongzhuang-mes-test`（TV @ 172.16.9.112），**不是**正式库。
- 相关文件（相对仓库根）：
  - `tasks/zongzhuang-mes-prod/dev/th-3d-kanban-plcm/sql/02a-THPlatform_ViewList.sql`
  - `tasks/zongzhuang-mes-prod/dev/th-3d-kanban-plcm/sql/02b-tpdd-insert-plc-devices.sql`
  - `tasks/zongzhuang-mes-prod/dev/th-3d-kanban-plcm/sql/02b-tpdd-insert-plc-devices-rollback.sql`
- 执行前基线（2026-12-08 只读核对，已核）：台账 6 行、`Platform='PLC'` 0 行、
  目标 5 个 SN 0 行、码表同名项 0 行、`[UCOD:Supplier Device Type]` 参数 1 行。
  执行前再核一次，确认基线未被别的操作改动。

## 步骤

### 步骤 0 · 执行前基线（只读）

```sql
SELECT (SELECT COUNT(*) FROM dbo.TemperatureDevice) AS DevRows,
       (SELECT COUNT(*) FROM dbo.TemperatureDevice WHERE Platform='PLC') AS PlcRows,
       (SELECT COUNT(*) FROM dbo.TemperatureDevice
         WHERE RTRIM(SN) IN ('3007667','SZ4F1M','SZ4F8-1M','SZ5F1M','SZ5F7M')) AS TargetRows,
       (SELECT COUNT(*) FROM dbo.UserCode
         WHERE ParentUserCodeId='URC1000003T0') AS TypeRows,
       (SELECT COUNT(*) FROM dbo.UserCode
         WHERE ParentUserCodeId='URC1000003T0' AND RTRIM(UserCodeName)=N'PLCM 温湿度') AS SameNameRows;
```

### 步骤 1 · 首次执行 02a（过程）

执行 `sql/02a-THPlatform_ViewList.sql`，然后实调核对（这一步同时覆盖审查要求
「动态串内的过程体 SET PARSEONLY 不覆盖」）：

```sql
DECLARE @Msg NVARCHAR(MAX) = N'';
DECLARE @Rc INT;
EXEC @Rc = dbo.THPlatform_ViewList @QueryParameter = N'', @I_ReturnMessage = @Msg OUTPUT;
SELECT @Rc AS Rc, @Msg AS Msg;
```

期望：`Rc = 0`，`Msg = ServerMessage:操作成功`，结果集 3 行（`1weilian` / `quectel` / `PLC`）。

### 步骤 2 · 首次执行 02b（纯数据）

执行 `sql/02b-tpdd-insert-plc-devices.sql`。
期望：末尾 SELECT 输出 **5 行**（SN = 3007667 / SZ4F1M / SZ4F8-1M / SZ5F1M / SZ5F7M），
且计数列为 `TargetDeviceRows = 5`、`TargetDeviceTypeRows = 1`，
`NewUserCodeId` 非空、`UserCodeInsertedThisRun = 1`。

### 步骤 3 · 执行后基线（只读）

重跑步骤 0 的查询。期望：`DevRows = 11`（步骤 0 的台账行数 + 5）、`PlcRows = 5`、`TargetRows = 5`、
`TypeRows = 1`、`SameNameRows = 1`。

> 注：测试库基线台账 6 行与正式库一致，但**测试库 `dbo.UserCode` 父节点 `URC1000003T0` 下原本 0 项**
> （正式库 4 项），所以测试库执行后该父节点下应为 **1 项**（只有本次插的 'PLCM 温湿度'）。
> 台账行数按步骤 0 的实测值 + 5 计算（测试库与正式库同为 6 + 5 = 11 行）。

### 步骤 4 · 重跑幂等（02a + 02b 各再执行一次）

再执行 02a、02b 一次。期望：
- 02b 的 INSERT 全部走 `NOT EXISTS` 跳过，末尾 SELECT 仍输出 5 行，
  `TargetDeviceRows = 5`、`TargetDeviceTypeRows = 1`，
  **`NewUserCodeId` 为空、`UserCodeInsertedThisRun = 0`**；
- 步骤 3 的计数**不变**（无新增行）。

### 步骤 5 · 取号失败中止（可选，验证 RAISERROR 分支）

在测试库把取号调用临时改坏（例如把 02b 里的 `@ObjectName = N'TemperatureDevice'`
改成不存在的对象名），执行一次。期望：脚本 `RAISERROR` 中止并 `RETURN`，
**不写入空键**（台账不新增行、`SysPKId` 不为空值）。
验证完丢弃改动，不提交。

### 步骤 6 · 回滚（用回滚脚本）

1. 先记下步骤 2 输出的 `NewUserCodeId`。
2. 执行 `sql/02b-tpdd-insert-plc-devices-rollback.sql`：
   - 把脚本里的 `@NewUserCodeId` 填成步骤 2 输出的值（走主键精确删）。
3. 期望：
   - `DeletedDeviceRows = 5`；
   - `DeletedUserCodeRows = 1`；
   - 批次 4 的核对输出：`RemainingTargetDeviceRows = 0`、`RemainingPlcDeviceRows = 0`、
     `RemainingDeviceTypeRows = 0`；
   - 回滚后的下拉执行结果为 **2 行**（`1weilian` / `quectel`，不含 `PLC`）。

### 步骤 7 · 回滚可重复执行

把回滚脚本**再执行一次**（`@NewUserCodeId` 仍填原值）。
期望：三个计数全 0，无报错，不影响任何既有行（**回滚幂等**）。

### 步骤 8 · 收尾复原

回滚后测试库应回到步骤 0 的基线（台账行数回到原值、`Platform='PLC'` 0 行、
码表同名项 0 行、下拉 2 行）。

## 实测记录（执行人填写）

| 步骤 | 期望 | 实际 | 执行人/时间 |
|---|---|---|---|
| 0 基线 | — |  |  |
| 1 02a + 实调 | Rc=0，Msg=ServerMessage:操作成功，3 行 |  |  |
| 2 02b 首次 | 5 行输出，TargetDeviceTypeRows=1，NewUserCodeId 非空 |  |  |
| 3 基线复核 | PlcRows=5，TargetRows=5，同名码表项=1 |  |  |
| 4 重跑 | 无新增行，NewUserCodeId 为空 |  |  |
| 5 取号失败 | RAISERROR 中止，无空键 |  |  |
| 6 回滚 | DeletedDeviceRows=5，DeletedUserCodeRows=1，残留全 0，下拉 2 行 |  |  |
| 7 回滚重跑 | 全 0，无报错 |  |  |
| 8 复原 | 回到步骤 0 基线 |  |  |

填好后把本文件交回 Agent，补进 `VERIFICATION.md` 后即可提 `deploy=true` 发布到
总装正式库 `zongzhuang-mes-prod`。
