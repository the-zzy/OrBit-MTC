# 部署审查输入（需求 2 · TPDD 插件新增 PLC 设备 + 温湿度历史落插件表）

给**独立只读审查会话（GPT‑6.2 Sol）**的材料包。审查会话不连业务库、不跑发布脚本，
所有库内证据都已摘录在本文里，审查时不必再查库。

- 需求来源：本任务 `tasks/zongzhuang-mes-prod/dev/th-3d-kanban-plcm/plan.md` 的「需求 2」章节
- 目标环境：总装 MES 正式 `zongzhuang-mes-prod`（172.16.8.31，库 `OrBitXIZC`）
- 测试环境：总装 MES 测试 `zongzhuang-mes-test`（172.16.9.112，库 `TV`）
- 账号：正式 `Zhuozy`、测试 `AIAssistant`（凭据在 `secrets/{MCP名}.env`，不在本文）
- 审查依据：`plans/sql-file-review.md`（含 GPT‑6.2 Sol 审查清单）

---

# 补充：2026-12-08 第一批（仅「TPDD 插 PLC 设备」三件套）的审查输入

本批只提交三个发布文件，取数过程与核心采集过程**不在本批**：

| 序 | 文件 | 动作 |
|---:|---|---|
| 1 | `sql/02-THPlatform_ViewList.sql` | ALTER 过程，下拉加 `'PLC'` |
| 2 | `sql/02-UserCode-plc-device-type.sql` | `dbo.UserCode` 加型号 `'PLCM 温湿度'` |
| 3 | `sql/02-tpdd-register-plc-devices.sql` | `dbo.TemperatureDevice` 加 5 行台账 |

回滚文件 `sql/02-tpdd-register-plc-devices-rollback.sql`（仅回滚，不进发布清单）、验收文件
`sql/02-verify-tpdd-plc.sql`（只读，不参与发布）。涉及过程：`dbo.THPlatform_ViewList`（修改）。

## A. 三轮审查要求补的证据（全部来自正式库只读核对）

### A1. 旧定义（发布前原文）

**`dbo.THPlatform_ViewList`（发布前，modify_date 2026-11-06 10:45:34）**：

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

发布后签名、参数、返回约定（`@QueryParameter`、返回 0/-1）**完全不变**，只多一个 VALUES 行，
调用方 `dbo.THSupplierDeviceType_ViewList` 之外无其它调用方引用本过程。

### A2. 目标表结构与约束

**`dbo.TemperatureDevice`**（台账）：

| 列 | 类型 | 可空 | 默认 |
|---|---|---|---|
| `SN` | char(12) | 否（**主键 PK_TemperatureDevice**，唯一聚簇） | — |
| `DeviceName` | nvarchar(400) | 否 | — |
| `Floor` | int | 是 | — |
| `Location` | nvarchar(400) | 否 | — |
| `Platform` | varchar(20) | 否 | `(N'1weilian')` |
| `IsActivity` | bit | 否 | `((1))` |
| `CreateDate` / `ModifyDate` | datetime | 否 | `(getdate())` |
| `IsCancel` | bit | 否 | `((0))` |
| `DeviceShortName` | nvarchar(200) | 是 | — |
| `LocationNo` | int | 是 | — |
| `SupplierDeviceType` | nvarchar(200) | 是 | — |
| `SysPKId` | char(12) | 是 | — |

索引：仅 `PK_TemperatureDevice`（SN，唯一聚簇）。**无其它唯一索引**。
→ 并发插入同一 SN 会被主键约束挡住（ErrNumber 2601/2627），不会产生重复行。
`SN` 是主键，**不可能为 NULL**（三轮审查提到的「SN 为 NULL 的占位行」在本表不成立；
即便如此，脚本的槽位校验仍按 CASE 显式处理 NULL，见下）。

**`dbo.UserCode`**（码表）：

| 列 | 类型 | 可空 | 默认 |
|---|---|---|---|
| `UserCodeId` | char(12) | 否（**主键 PK_UserCode**） | `(substring(convert(char(36),newid(),0),1,12))` |
| `UserCodeName` | nvarchar(200) | 是 | — |
| `UserCodeDescription` | nvarchar(400) | 是 | `(space((0)))` |
| `Protected` | bit | 是 | `((1))` |
| `ParentUserCodeId` | char(12) | 是 | `(space((0)))` |
| `CreateDate` | datetime | 是 | — |
| `Divisionid` | varchar(12) | 是 | `(N'')` |
| `CreateUserId` | char(12) | 是 | — |

索引：`PK_UserCode`（UserCodeId，唯一聚簇）、`IX_UserCode`(ParentUserCodeId)、
`IX_UserCode_1`(UserCodeName)、`IX_UserCode_Divisionid`(Divisionid)。
→ **(父节点, 名称) 没有唯一约束**，并发下「先查再插」会插重复行。
本批脚本用 `sp_getapplock`（会话级 Exclusive 锁）把「查 + 插」串行化。

`dbo.SysParameter` 的 `[UCOD:Supplier Device Type]`：只读核对确认**恰好 1 行**，值 `URC1000003T0`。

### A3. 取号过程契约

`dbo.SysGetObjectPKId @ObjectId CHAR(12) = '', @ObjectName NVARCHAR(100) = '', @PKID CHAR(12) = '' OUTPUT`
- 返回 0 成功、-1 取不到号；`@PKID` 输出 = `SysObject.ObjectPKHeader` + 8 位 36 进制。
- `SysObject` 中：`TemperatureDevice` → 表头 `TEMP`（ObjectId `SOB1000002RB`）；
  `UserCode` → 表头 `URC1`（ObjectId `SOB1000000SF`）。
- 序列 `dbo.TemperatureDevice_PK`、`dbo.UserCode_PK` 均存在（`SysGetObjectPKId` 优先用序列，
  失败才回退 `SysObject.ObjectPKCounter`）。
- 既有 6 行台账的 `SysPKId` 形如 `TEMP000000S0`/`TEMP000000RZ`/`TEMP000000RY`/`TEMP000000RX`/
  `TEMP000000S1`/`TEMP000000S2` —— 与 `TEMP` + 8 位一致，本批新增行沿用同一规则。
- 插件树/主视图 `dbo.TemperatureDeviceTreeView` / `TemperatureDeviceMainView` 都按
  `t.SN = @I_PKId OR t.SysPKId = @I_PKId` 命中，两种键都认。

### A4. 调用方过滤与结果兼容性（新增 `'PLC'` 是否影响既有两条拉取过程）

两条既有拉取过程都**按 Platform 精确等值过滤**，新增 `'PLC'` 不进入它们的设备清单：

```sql
-- dbo.APIBP_1weilianHistoryPull（modify_date 2026-11-03 11:45:29）
INSERT INTO @Dev (sn)
SELECT RTRIM(SN) FROM dbo.TemperatureDevice WITH (NOLOCK)
WHERE IsActivity = 1
  AND ISNULL(IsCancel, 0) = 0
  AND ISNULL(Platform, N'1weilian') = N'1weilian';   -- 精确等值

-- dbo.APIBP_QuectelEnvPull（modify_date 2026-11-06 16:24:57）
INSERT INTO @Dev (DeviceKey, DeviceName, SN)
SELECT RTRIM(SN), DeviceName, RTRIM(SN)
FROM dbo.TemperatureDevice WITH (NOLOCK)
WHERE IsActivity = 1 AND ISNULL(IsCancel, 0) = 0
  AND ISNULL(Platform, N'1weilian') = N'quectel'     -- 精确等值
  AND (ISNULL(@OnlyDev, N'') = N'' OR RTRIM(SN) = @OnlyDev);
```

→ 新增 `'PLC'` 后，这两条过程取到的设备集合**完全不变**（`'PLC' ≠ '1weilian'` 且 `'PLC' ≠ 'quectel'`）。
本批只改 `THPlatform_ViewList` 的下拉内容，不改这两个过程的过滤逻辑。

### A5. 台账维护过程对新增行的校验（`dbo.TemperatureDeviceSaveData`）

- `SupplierDeviceType` 必须在 `UserCode` 的 `[UCOD:Supplier Device Type]` 父节点下 → 证实
  第 2 步必须先于第 3 步（否则插件界面保存这 5 台会被拒）。
- `Floor` 必须填数字且在 -1~7 且不为 2 → 本批用 3/4/5，合法。
- `LocationNo` 必须为 0~999 的整数 → 本批用 1/2，合法。
- `SN` 是主键、不允许修改 → 本批用 PLC 设备号作 SN，合法。

## B. 本批数据口径

| SN | Floor | LocationNo | DeviceName | Location | SupplierDeviceType |
|---|---:|---:|---|---|---|
| `3007667` | 3 | 1 | 三1线 温湿度 PLCM | TV总装 三楼1线 Z301 | PLCM 温湿度 |
| `SZ4F1M` | 4 | 1 | 四11线 温湿度 PLCM | TV总装 四楼11线 Z411 | PLCM 温湿度 |
| `SZ4F8-1M` | 4 | 2 | 四8线 温湿度 PLCM | TV总线 四楼8线 Z408 | PLCM 温湿度 |
| `SZ5F1M` | 5 | 1 | 五8线 温湿度 PLCM | TV总装 五楼8线 Z508 | PLCM 温湿度 |
| `SZ5F7M` | 5 | 2 | 五7线 温湿度 PLCM | TV总装 五楼7线 Z507 | PLCM 温湿度 |

楼层来源：`dbo.Workcenter.WorkcenterDescription`（Z301 三楼1线、Z411 四楼11线、Z408 四楼8线、
Z508 五楼8线、Z507 五楼7线）。`Workcenter.WorkFloorId` 五台全为 NULL，楼层只能按名称/描述推导。
槽位与既有台账不冲突：既有 3/4/5 楼各只有 1 行仓库设备且 `LocationNo=3`，本批占 1/2 号
（已只读核对 `Floor IN (3,4,5) AND LocationNo IN (1,2) AND IsActivity=1` → 0 行）。

## D. 回滚文件（`sql/02-tpdd-register-plc-devices-rollback.sql`，**仅回滚，不进发布执行清单**）

回滚文件不能放进 `paths`：那会让执行器把回滚当成发布步骤直接跑掉。
为便于审查逐行核对删除范围，下面是它的**实际 SQL 全文**（2026-12-08 五轮审查后修订版，
与文件内容一致）。

### D0. 回滚口径（六轮审查后定稿）

1. **台账行**：只按本次实际插入的主键 `(SN, SysPKId)` 成对匹配删除，**取消时间窗兜底**。
   - 只按 SN 删 → 同 SN 的替换行（SysPKId 不同）会被误删；
   - 只按时间窗删 → 不能证明行归属。
   - 删除条件同时限定 `Platform='PLC'`，与批次 0 预览范围完全一致。
   - **台账键清单为空时，只跳过台账删除（批次 1、2）**，码表与平台下拉的回退照常执行
     —— 避免「只需恢复平台或码表」的部分回退被整体阻断。
2. **插件明细/告警**：**本批不删**。本批只发布台账侧三件套，没有发布取数过程
   `dbo.APIBP_PLCEnvPull`，明细表与告警表里这 5 台的数据不是本批写入的，
   按设备关联删会超出本批写入范围。
3. **码表项**：按本次实际插入的 `UserCodeId` 删（发布脚本第 02 号文件会输出该值）；
   不按「父节点 + 名称」删 —— 那会删掉发布时被幂等跳过的既有项。
4. **平台下拉**：按发布前的旧定义逐字恢复（VALUES 去掉 `(N'PLC')`）。
   说明：恢复的是**发布前已存在的过程定义**（该定义本就没有 `@I_ReturnMessage`），
   属「回到发布前状态」，存储过程强制规则第 3 条不追溯适用；
   本批**发布**的新定义已按规则补上 `@I_ReturnMessage` 输出契约。

### D0b. 尚未验证（放行前必须补）

- 回滚执行器是否提供外层事务、失败时是否整体回滚（回滚脚本自身不开事务）。
- 02/03 末尾 `GO` 的执行器分批与遇错停止行为。
- 目标库执行账号的写权限。
- SQL Server 2016 实际编译（`validate_sql_parse.ps1`）。
- 本版文件哈希与测试记录的绑定。
- 首次执行 / 重跑 / 取号失败 / 并发冲突 / 冲突中止 / 回滚保留范围的实际结果。


### D1. 回滚脚本实际 SQL（全文）

```sql
SET NOCOUNT ON;
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

-- ↓↓↓ 执行前把发布脚本输出的本次插入台账主键填进来（SN + SysPKId 必须成对）↓↓↓
DECLARE @InsertedKeys TABLE (
    SN      CHAR(12) NOT NULL PRIMARY KEY,
    SysPKId CHAR(12) NOT NULL
);
-- INSERT INTO @InsertedKeys (SN, SysPKId) VALUES ('3007667', 'TEMP000000XX'), ...;

-- ↓↓↓ 执行前把发布脚本第 02 号文件输出的本次新增码表主键填进来 ↓↓↓
-- ↓↓↓ 留空表示「本次没有新增码表项」（即发布时型号已存在、被幂等跳过）↓↓↓
DECLARE @InsertedUserCodeIds TABLE (
    UserCodeId CHAR(12) NOT NULL PRIMARY KEY
);
-- INSERT INTO @InsertedUserCodeIds (UserCodeId) VALUES ('URC100000XXX');

-- 批次 0（只读）：核对回滚范围。台账键清单为空 → 只跳过台账删除（批次 1、2），
--   码表与平台下拉的回退照常执行，避免「仅需恢复平台或码表」的部分回退被整体阻断。
IF NOT EXISTS (SELECT 1 FROM @InsertedKeys)
    SELECT N'提示：@InsertedKeys 为空，本次跳过台账行删除（批次 1、2），仅回退码表与平台下拉。' AS Notice;

-- 批次 0（只读）：列出将被删除的台账行，以及不匹配主键、因而被保留的行
SELECT t.SN, t.SysPKId, t.DeviceName, t.Floor, t.LocationNo, t.Platform,
       t.CreateDate, t.ModifyDate,
       CASE WHEN EXISTS (SELECT 1 FROM @InsertedKeys k
                         WHERE  RTRIM(k.SN) = RTRIM(t.SN)
                            AND  RTRIM(k.SysPKId) = RTRIM(t.SysPKId))
            THEN N'本次插入（主键清单命中）→ 将删除'
            ELSE N'主键不匹配 → 保留（可能是发布前已存在、被幂等跳过的行）' END AS RollbackDecision
FROM   dbo.TemperatureDevice t WITH (NOLOCK)
WHERE  ISNULL(t.Platform, N'1weilian') = N'PLC'
  AND  RTRIM(t.SN) IN (SELECT RTRIM(SN) FROM @InsertedKeys)
ORDER BY t.SN;

-- 批次 1：删台账行（SN + SysPKId 必须成对命中；限定 Platform='PLC'，与预览范围一致）
IF EXISTS (SELECT 1 FROM @InsertedKeys)
BEGIN
    DELETE FROM dbo.TemperatureDevice
    WHERE  ISNULL(Platform, N'1weilian') = N'PLC'
      AND EXISTS (SELECT 1 FROM @InsertedKeys k
                  WHERE  RTRIM(k.SN) = RTRIM(dbo.TemperatureDevice.SN)
                     AND  RTRIM(k.SysPKId) = RTRIM(dbo.TemperatureDevice.SysPKId));
    SELECT @@ROWCOUNT AS DeletedDeviceRows;
END
ELSE
    SELECT 0 AS DeletedDeviceRows;

-- 批次 2：复核（这 5 台应已不在台账里；键清单为空则跳过）
IF EXISTS (SELECT 1 FROM @InsertedKeys)
    SELECT t.SN, t.SysPKId, t.Platform, t.Floor, t.LocationNo, t.CreateDate
    FROM   dbo.TemperatureDevice t WITH (NOLOCK)
    WHERE  RTRIM(t.SN) IN (SELECT RTRIM(SN) FROM @InsertedKeys)
    ORDER BY t.SN;

-- 批次 3：码表项回退（只删本次实际插入的 UserCodeId；既有 4 项与幂等跳过项都不动）
DELETE FROM dbo.UserCode
WHERE  EXISTS (SELECT 1 FROM @InsertedUserCodeIds u
               WHERE  RTRIM(u.UserCodeId) = RTRIM(dbo.UserCode.UserCodeId));
SELECT @@ROWCOUNT AS DeletedUserCodeRows;

-- 批次 4：复核码表（URC1000003T0 下应回到既有 4 项）
SELECT u.UserCodeId, u.UserCodeName, u.Protected, u.CreateDate
FROM   dbo.UserCode u WITH (NOLOCK)
WHERE  u.ParentUserCodeId = 'URC1000003T0'
ORDER BY u.UserCodeName;

-- 批次 5：平台下拉回退（把 'PLC' 从下拉里去掉，恢复到发布前旧定义，逐字一致）
EXEC (N'
ALTER PROCEDURE [dbo].[THPlatform_ViewList]
    @QueryParameter NVARCHAR(100) = ''''
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    BEGIN TRY
        SELECT v.Platform
        FROM (VALUES (N''1weilian'')
                   , (N''quectel'')) v(Platform);

        RETURN 0;
    END TRY
    BEGIN CATCH
        INSERT INTO dbo.SqlProcedureIssueLog
              (ProcName, IssueType, StepCode, Message, ErrNumber, ErrLine, ErrMessage, OrBitUserId)
        VALUES (N''THPlatform_ViewList'', N''SQL_EXCEPTION'', N''CATCH'', N''数据来源平台值列表异常'',
                ERROR_NUMBER(), ERROR_LINE(), ERROR_MESSAGE(), NULL);

        RETURN -1;
    END CATCH
END
');

-- 批次 6：复核下拉已回到两项（并检查返回码）
DECLARE @Rc INT = 0;
EXEC @Rc = dbo.THPlatform_ViewList @QueryParameter = N'';
IF @Rc <> 0
    RAISERROR(N'平台下拉恢复后自检失败：dbo.THPlatform_ViewList 返回 %d，请查 dbo.SqlProcedureIssueLog', 16, 1, @Rc);
```

（脚本尾部另有注释说明：本批不删 `dbo.TemperatureDeviceData` / `dbo.TemperatureDeviceDataWarn`，
理由见 D0 第 2 条。）

### D2. 幂等与事务

- 重复执行：批次 1 的目标行已不存在 → 影响 0 行，不会误删别的行；
  批次 3 同理；批次 5 是覆盖为同一份定义，幂等。
- 脚本内不开事务（事务由执行器统一管理）。若执行器无外层事务，各批次按顺序独立生效。

## E. 尚未提供的证据（放行前必须补）

1. **SHA256**：本批 3 个发布文件 + 回滚 + 验收共 5 个文件的哈希，需发布人执行
   `Get-FileHash -Algorithm SHA256 -LiteralPath <文件>`。
2. **语法验证**：`scripts/validate_sql_parse.ps1 -SqlFile <文件> -EnvName zongzhuang-mes-test`。
3. **测试库行为验证**：在 `zongzhuang-mes-test` 跑 01→02→03，再跑 `02-verify-tpdd-plc.sql`
   的【A】【A2】，确认台账 5 行、槽位互斥、重复执行幂等、冲突中止、回滚结果。
4. **与本版哈希绑定的实测结果**。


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
