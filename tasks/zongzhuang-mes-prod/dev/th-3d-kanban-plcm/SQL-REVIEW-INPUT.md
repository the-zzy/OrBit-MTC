# 部署审查输入（需求 2 · TPDD 插件新增 PLC 设备 + 温湿度历史落插件表）

给**独立只读审查会话（GPT‑6.2 Sol）**的材料包。审查会话不连业务库、不跑发布脚本，
所有库内证据都已摘录在本文里，审查时不必再查库。

- 需求来源：本任务 `tasks/zongzhuang-mes-prod/dev/th-3d-kanban-plcm/plan.md` 的「需求 2」章节
- 目标环境：总装 MES 正式 `zongzhuang-mes-prod`（172.16.8.31，库 `OrBitXIZC`）
- 测试环境：总装 MES 测试 `zongzhuang-mes-test`（172.16.9.112，库 `TV`）
- 账号：正式 `Zhuozy`、测试 `AIAssistant`（凭据在 `secrets/{MCP名}.env`，不在本文）
- 审查依据：`plans/sql-file-review.md`（含 GPT‑6.2 Sol 审查清单）

## 一、要读的文件（绝对路径）

发布文件（按执行顺序）：

| 序 | 文件 | 作用 | 预计改动量 |
|---:|---|---|---|
| 1 | `E:\OrBitMES\tasks\zongzhuang-mes-prod\dev\th-3d-kanban-plcm\sql\02-THPlatform_ViewList.sql` | 台账「数据来源平台」下拉加 `'PLC'` | 1 个过程，只加 1 个 VALUES 行 |
| 2 | `E:\OrBitMES\tasks\zongzhuang-mes-prod\dev\th-3d-kanban-plcm\sql\02-UserCode-plc-device-type.sql` | `dbo.UserCode` 加供应商设备类型 `'PLCM 温湿度'` | 1 行 INSERT |
| 3 | `E:\OrBitMES\tasks\zongzhuang-mes-prod\dev\th-3d-kanban-plcm\sql\02-tpdd-register-plc-devices.sql` | 台账新增 5 台设备 | 5 行 INSERT |
| 4 | `E:\OrBitMES\tasks\zongzhuang-mes-prod\dev\th-3d-kanban-plcm\sql\02-APIBP_PLCEnvPull.sql` | 新建过程 `dbo.APIBP_PLCEnvPull` | 新过程 |
| 5 | `E:\OrBitMES\tasks\zongzhuang-mes-prod\dev\th-3d-kanban-plcm\sql\02-Interface_PLC_ValueSetAndGet.sql` | **核心采集过程加一段调用**（风险最高） | 整过程 ALTER，新增段约 25 行 |
| 6 | `E:\OrBitMES\tasks\zongzhuang-mes-prod\dev\th-3d-kanban-plcm\sql\02-verify-tpdd-plc.sql` | 只读验收查询 | 不参与发布 |

回滚文件：

| 文件 | 作用 |
|---|---|
| `...\sql\02-Interface_PLC_ValueSetAndGet-restore.sql` | 按新增段标记字符串切除后把过程原样 ALTER 回去（不做 DROP+CREATE），批次 1 只读展示将切除内容 |
| `...\sql\02-tpdd-register-plc-devices-rollback.sql` | 先删插件历史/告警行，再删台账行 |
| 平台/型号 | 平台：去掉 `THPlatform_ViewList` 的 `(N'PLC')` 再 ALTER；型号：`DELETE FROM dbo.UserCode WHERE ParentUserCodeId=… AND UserCodeName=N'PLCM 温湿度'` |

审查记录：`E:\OrBitMES\tasks\zongzhuang-mes-prod\dev\th-3d-kanban-plcm\SQL-REVIEW.md`

### 本次涉及的过程（`procedures`）

| 过程 | 动作 |
|---|---|
| `dbo.THPlatform_ViewList` | 修改（VALUES 加 `'PLC'`） |
| `dbo.APIBP_PLCEnvPull` | 新建 |
| `dbo.Interface_PLC_ValueSetAndGet` | 修改（新增一段调用） |

### 回滚与验收脚本的内容要点（文件在上面的路径里，可直接读全文）

`sql/02-Interface_PLC_ValueSetAndGet-restore.sql`（回滚核心过程）：

- 批次 1（只读）：`OBJECT_DEFINITION` 取当前定义，按标记串 `新增：PLC 温湿度写入 TPDD 插件明细表`
  定位新增段，截出 `WillBeRemoved` 展示，不改库。
- 批次 2：同样定位，切掉从 `-- ===` 到 `UPDATE dbo.EquipmentValue` 之间那一段，
  **校验切出来的内容里含 `APIBP_PLCEnvPull`**（不符就中止），再 `EXEC (@new)` 把剩下的定义原样 ALTER 回去。
  不做 `DROP + CREATE`，权限与依赖关系保留。

`sql/02-tpdd-register-plc-devices-rollback.sql`（回滚台账与插件数据）：

- 顺序：先删 `TemperatureDeviceDataWarn` 里这 5 台的行 → 再删 `TemperatureDeviceData` 里这 5 台的行
  → 最后删 `TemperatureDevice` 里 `Platform='PLC'` 且 SN 在五台清单内的行。
- 只删本次写入范围；已存在的历史行不越界删除。

**回滚顺序（发布后若要退）**：先恢复调用方 → `02-Interface_PLC_ValueSetAndGet-restore.sql`（把核心过程退回旧定义，
不再调用新过程）→ 再 `02-tpdd-register-plc-devices-rollback.sql`（按实际写入范围清数据与台账）
→ 平台/型号按原定义回退（`THPlatform_ViewList` 去掉 `(N'PLC')`；`UserCode` 删 `'PLCM 温湿度'`）。

`sql/02-verify-tpdd-plc.sql`（只读验收，5 段）：

- 【A】台账 5 行的 `SN/DeviceName/Floor/Location/LocationNo/Platform/IsActivity/IsCancel/ModifyDate`；
- 【B】插件历史表里每台的最新一条（`temperature`/`humidity`/`StdTemperature`/`StdHumidity`/`RecordDate`/`CreateTime`）；
- 【C】近 7 天按天最大·最小·平均（×10 还原口径已在过程里做好，这里直接读表）；
- 【D】告警明细；
- 【E】按天的超限次数与解除次数（`WrId` 1/2/3/4 为告警、101~104 为解除）。

## 二、发布顺序与依赖

1 → 2 → 3 → 4 → 5 → 6。

- 1、2 必须先于 3：插件界面下拉取不到 `Platform='PLC'` / 型号 `PLCM 温湿度` 时，台账不好维护。
- 4 必须先于 5：第 5 号文件在核心过程里 `EXEC dbo.APIBP_PLCEnvPull`。
- 6 是验收查询，不改库。

## 三、库内证据（审查会话不连库，请以此为准）

### 3.1 涉及对象与结构

**`dbo.TemperatureDevice`（台账，插件元对象 `TemperatureDeviceData` / `MTD1000002GW`）**

| 列 | 类型 | 可空 | 默认 |
|---|---|---|---|
| `SN` | char(12) | 否（主键） | — |
| `DeviceName` | nvarchar(400) | 否 | — |
| `Floor` | int | 是 | — |
| `Location` | nvarchar(400) | 否 | — |
| `Platform` | varchar(20) | 否 | `N'1weilian'` |
| `IsActivity` | bit | 否 | 1 |
| `CreateDate` / `ModifyDate` | datetime | 是 | `getdate()` |
| `IsCancel` | bit | 否 | 0 |
| `DeviceShortName` | nvarchar(200) | 是 | — |
| `LocationNo` | int | 是 | — |
| `SupplierDeviceType` | nvarchar(200) | 是 | — |
| `SysPKId` | char(12) | 是 | — |

现有 6 行，`Platform` 分布：`1weilian` 4 行、`quectel` 2 行，**无 PLC**。

**`dbo.TemperatureDeviceData`（插件历史表）**：主键 `TemperatureDeviceDataID` char(12)；唯一索引
`IX_TemperatureDeviceData_SN_RecordDate (sn, RecordDate)` 唯一；另有
`IX_TemperatureDeviceData_DeviceName_RecordDate`、`PK_TemperatureDeviceData`。
关键列：`sn` varchar(50)、`deviceName` varchar(100)、`temperature`/`humidity` varchar(20)、
`StdTemperature`/`StdHumidity` varchar(20)、`warning` nvarchar(200)、`RecordDate` datetime（必填）、
`CreateTime` datetime（默认 getdate()）、`ClientId` varchar(50)、`deviceTypes` varchar(50)、
`status`/`electricity`/`do1`/`do2` int（NOT NULL）。
现有 5 个 SN、7 377 行；最新一条 2026-12-07 11:29:49（来源 quectel）。

**`dbo.TemperatureDeviceDataWarn`（插件告警表）**：主键 `TemperatureDeviceDataWarnId` char(12)；
`SN` nvarchar(400)、`DeviceName` nvarchar(800)、`WrId` nvarchar(200)、`WrData` nvarchar(2000)、
`WarnContent` nvarchar(2000)、`RecordDate` datetime（必填）、`CreateDate` datetime。
**唯一索引 `IX_TemperatureDeviceDataWarn_SN_WrId_RecordDate (SN, WrId, RecordDate)` 唯一**
（2026-12-07 只读核对：索引存在，且按 (SN, WrId, RecordDate) 分组没有重复行）→ 告警落库的
`NOT EXISTS` 有唯一约束兜底，重复执行不会产生重复告警行。

**`dbo.UserCode`**：`UserCodeId` char(12)（主键）、`UserCodeName` nvarchar(200)、`UserCodeDescription` nvarchar(400)、
`Protected` bit、`ParentUserCodeId` char(12)、`CreateDate` datetime、`Divisionid` varchar(12)、`CreateUserId` char(12)。
序列 `dbo.UserCode_PK` 存在。

**主键生成**：`dbo.Fn_GetObjectPKId(12, N'<表名>', NEXT VALUE FOR dbo.<表名>_PK)`（标量函数）；
`dbo.SysGetObjectPKId @ObjectId='', @ObjectName=N'UserCode', @PKID=@id OUTPUT`（过程）亦可用。
`dbo.TemperatureDeviceData_PK`、`dbo.TemperatureDeviceDataWarn_PK`、`dbo.UserCode_PK` 三个序列都存在。

### 3.2 「数据来源平台」字段与选项来源（本次要改的点）

元对象 `SysMetadata.MetadataName='TemperatureDeviceData'`（`MTD1000002GW`，描述「温湿度设备信息」，
Tree/MainView/MainSave = `TemperatureDeviceTreeView` / `TemperatureDeviceMainView` / `TemperatureDeviceSaveData`）。
字段组 `MFG1000002ZP` 下：

- `Platform`：`MetadataFieldId=MDF100000G5P`，`IsValueListUsage=1`，`ValueList='THPlatform_ViewList'`，
  `ValueListFilterField=NULL`，`ControlLine=1`（下拉必填），`IsMustInput=1`。
- `SupplierDeviceType`：`MetadataFieldId=MDF100000G5S`，`ValueList='THSupplierDeviceType_ViewList'`。

**旧定义 `dbo.THPlatform_ViewList`（发布前原文）：**

```sql
CREATE PROCEDURE [dbo].[THPlatform_ViewList]
    @QueryParameter NVARCHAR(100) = ''
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    BEGIN TRY
        SELECT v.Platform
        FROM (VALUES (N'1weilian')
                   , (N'quectel')) v(Platform);

        RETURN 0;
    END TRY
    BEGIN CATCH
        INSERT INTO dbo.SqlProcedureIssueLog
              (ProcName, IssueType, StepCode, Message, ErrNumber, ErrLine, ErrMessage, OrBitUserId)
        VALUES (N'THPlatform_ViewList', N'SQL_EXCEPTION', N'CATCH', N'数据来源平台值列表异常',
                ERROR_NUMBER(), ERROR_LINE(), ERROR_MESSAGE(), NULL);

        RETURN -1;
    END CATCH
END
```

**旧定义 `dbo.THSupplierDeviceType_ViewList`（未改动，仅供参考）：**

```sql
CREATE PROCEDURE [dbo].[THSupplierDeviceType_ViewList]
    @QueryParameter NVARCHAR(100) = ''
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    DECLARE @ParentId CHAR(12);

    SELECT @ParentId = ParameterValue
    FROM dbo.SysParameter WITH (NOLOCK)
    WHERE ParameterName = N'[UCOD:Supplier Device Type]';

    SELECT '' AS SupplierDeviceType
    UNION ALL
    SELECT u.UserCodeName
    FROM dbo.UserCode u WITH (NOLOCK)
    WHERE u.ParentUserCodeId = @ParentId
      AND LTRIM(RTRIM(ISNULL(u.UserCodeName, N''))) <> N''
    ORDER BY SupplierDeviceType;

    RETURN 0;
END
```

`SysParameter '[UCOD:Supplier Device Type]'` 当前值 = `URC1000003T0`；该父节点下现有 4 项：
`TH4xW`、`HD-9W`、`WT308W`、`TH40W-EX`。

### 3.3 数据来源与口径

- 实时值：`dbo.PLC_ReadAndWrite`（`EquipmentNumber`）→ `dbo.PLC_ReadAndWriteItem`（`AddressRW='D12'` 温度、`'D14'` 湿度，
  `AddressArea='温湿A区'`），`ReadValue` 已是 °C / %RH。
- 历史值：`dbo.PLC_ReadAndWriteItemLog`，**存的是点位值 ÷ 10**（写入过程 `Interface_PLC_ValueSetAndGet` 内
  `CAST(b.ReadValue AS FLOAT) * 0.1`），落入插件表前必须 ×10 还原。
- 五台设备（`3007667`/`SZ4F1M`/`SZ4F8-1M`/`SZ5F1M`/`SZ5F7M`）在 `PLC_ReadAndWrite` 里的
  `WorkcenterId` → `Workcenter.WorkcenterDescription`：`Z301`「TV总装 三楼1线」、`Z411`「TV总装 四楼11线」、
  `Z408`「TV总线 四楼8线」、`Z508`「TV总装 五楼8线」、`Z507`「TV总装 五楼7线」；
  `Workcenter.WorkFloorId` 全为 NULL，楼宇图楼层只能按名称/描述推导。

### 3.4 第 5 号文件（核心过程）的旧定义与差异

`dbo.Interface_PLC_ValueSetAndGet`（生产高频调用的 PLC 采集过程）发布前定义已用
`OBJECT_DEFINITION` 只读导出核对，要点：

- 参数：`@I_ReturnMessage NVARCHAR(MAX) OUTPUT, @ItemId CHAR(12), @ItemName NVARCHAR(50), @JSONStr NVARCHAR(MAX),
  @IsSingle BIT, @ItemValue NVARCHAR(50), @TypeId CHAR(1), @EquipmentNumber NVARCHAR(50), @Moname NVARCHAR(50)`。
- `@TypeId='1'` 读 PLC 配置；`@TypeId='2'` 数据上传解析（**本次改的就是这个分支**）；
  `@TypeId='3'` 指令下发（走 HTTP `172.16.8.220:8021`）。
- `@TypeId='2'` 分支内的既有顺序：解析 JSON → 游标取数 → `UPDATE PLC_ReadAndWriteItem`（点位值×Rhythm×PYL，
  `UpdateTime=GETDATE()`）→ `UPDATE PLC_ReadAndWrite` → 写 `PLC_ReadAndWriteItemLog`（值 ×0.1，5 分钟一条）
  → `UPDATE dbo.EquipmentValue` → 白夜班记录 → `RETURN 0`。
- **本次新增段的插入位置**：在写完 `PLC_ReadAndWriteItemLog` 之后、`UPDATE dbo.EquipmentValue` 之前。
  新增段内容只有一段 `BEGIN TRY … EXEC dbo.APIBP_PLCEnvPull @I_EndTime=GETDATE(), @I_HistoryMode=0 … END TRY
  BEGIN CATCH … SqlProcedureIssueLog … END CATCH`，无事务、无参数变更、无返回值变更。
- 其余部分逐行照抄旧定义，**唯一一处非逻辑差异**：旧定义里 4 段被注释掉的调试 SELECT
  （`SELECT * FROM @PLC_ReadAndWriteItem`、`#EpValue` 的三段明细 SELECT）在发布文件里未带入（纯注释，无逻辑影响）。
  ⚠ 更正上一版摘要的措辞：`TypeId='3'` 分支里三段被注释掉的返回值校验（`@state`/`@errcode`/`@status`/`@msg`）
  **仍然保留在发布文件里**，没有被删。请对照确认这一处。

### 3.5 看板消费方式（决定为什么改插件就够）

`dbo.WebAPI_THKanbanFlash`：二层读基板库 `[172.16.9.111].OrBitXIZC.dbo.TemperatureDevice/TemperatureDeviceData`，
其余楼层读本库；挂点只看 `TemperatureDevice.Floor` + `LocationNo`（三/四/五楼各 4 个槽位），
每台取 `TemperatureDeviceData` 最新一条，并解析 `StdTemperature`/`StdHumidity` 上下限做分档。
→ 台账加行 + 插件表有数据，看板即可显示，无需改看板代码。

## 四、已完成与未完成的验证

已完成（只读核对，2026-12-07）：

- 正式库开关现状、点位读数与最后更新时间；`PLC_ReadAndWriteItemLog` 92 万行、最新一条 2026-12-07 11:58:17。
- `TemperatureDevice` 6 行、`TemperatureDeviceData` 5 个 SN 共 7 377 行、`TemperatureDeviceDataWarn` 结构、
  唯一索引、`Fn_GetObjectPKId`、三个 PK 序列、`SqlProcedureIssueLog` 均存在。
- `THPlatform_ViewList` / `THSupplierDeviceType_ViewList` / `UserCode` 现状与父节点参数值。
- `Interface_PLC_ValueSetAndGet` 旧定义逐段核对。

未完成（放行前必须补）：

1. **SHA256**：8 个文件的哈希待发布人用 `Get-FileHash -Algorithm SHA256 -LiteralPath <文件>` 填入
   `SQL-REVIEW.md`；上线时后端会重算比对。
2. **语法验证**：需 `scripts/validate_sql_parse.ps1 -SqlFile <文件> -EnvName zongzhuang-mes-test`，
   含 `GO` 的文件要用能按批处理的执行器在测试环境跑一遍。
3. **测试库行为验证**：第 1~5 号文件在测试库跑一遍 + `02-verify-tpdd-plc.sql` 的【B】段应有每台一条最新记录。
4. **GPT‑6.2 Sol 审查结论**：未开始。

## 五、请重点看的地方

1. 第 5 号文件对核心采集过程的影响面：新增段失败是否真的不影响主流程；`@TypeId='2'` 分支内调用顺序是否安全
   （`Interface_PLC_ValueSetAndGet` 自带 `SystemMethodLock` 锁，新增段在其内部不涉及锁）。
2. `APIBP_PLCEnvPull` 的幂等性：`(sn, RecordDate)` 唯一索引 + `NOT EXISTS` 去重，重复调用不会产生重复行；
   实时行 `RecordDate` 取点位 `UpdateTime`，缺值时取 `@EndTime`（会持续新增「缺值」行，是否接受）。
3. 值口径：`PLC_ReadAndWriteItemLog` 的 ÷10 与 `×10` 还原是否用对位置。
4. 缺值默认：温度/湿度缺失时写 `0` 并在 `warning` 列标 `缺值`，告警判定跳过 ≤0 的值——是否会与既有
   `NULLIF(temperature,'-999.0')`（1weilian 口径）冲突。
5. 平台新类型 `'PLC'` 是否会影响既有两条拉取过程（它们按 `Platform` 精确过滤，应互不影响）。
6. 台账 5 行的 `Floor`/`LocationNo`/`Location` 是否满足看板挂点规则（同层槽位不重复、`LocationNo` 在 1..4 内）。
