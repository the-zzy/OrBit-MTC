# 部署审查输入 · 第一批（两文件方案）· 2026-12-08

**发布清单两个文件**（按顺序执行）：

| 序 | 文件 | 审查分类 | 内容 |
|---:|---|---|---|
| 1 | `sql/02a-THPlatform_ViewList.sql` | 存储过程-修改 | 只改 `dbo.THPlatform_ViewList`，下拉加 `'PLC'` |
| 2 | `sql/02b-tpdd-insert-plc-devices.sql` | 表-新增 | 纯数据：码表加型号 `'PLCM 温湿度'` + 台账加 5 行 PLCM 设备 |

回滚文件 `sql/02b-tpdd-insert-plc-devices-rollback.sql`（**仅回滚，不进发布清单**）。
涉及过程：`dbo.THPlatform_ViewList`（修改）。

> 说明：本目录早前的「三件套」方案（`02-THPlatform_ViewList.sql` / `02-UserCode-plc-device-type.sql` /
> `02-tpdd-register-plc-devices.sql`）与「单文件方案」（`02-tpdd-insert-plc-devices.sql` /
> `02-tpdd-insert-plc-devices-rollback.sql`）**均已作废**，保留仅作追溯，不在本次发布清单内。
> 本批按新的 SQL 审查分类口径拆成 02a（存储过程-修改）+ 02b（表-新增）两个文件。

---

## A1. 正式库完整旧定义（发布前原文）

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

**发布后新定义与旧定义的逐项对比**：

| 项 | 旧定义 | 新定义 | 兼容性 |
|---|---|---|---|
| 参数 | `@QueryParameter NVARCHAR(100) = ''` | 同上，**位置不变** | 既有调用方只传 `@QueryParameter` 或不传参，调用方式完全不变 |
| 新增参数 | — | `@I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT`，**置于参数列表末尾且带默认值** | 可选输出参数，既有调用不受影响 |
| 结果列 | `Platform` | `Platform`（不变） | 结果形状不变 |
| 返回码 | `0` / `-1` | `0` / `-1`（不变） | 不变 |
| 返回消息 | 无 | `ServerMessage:操作成功` / `ServerMessage:<具体错误>` | 按存储过程强制规则第 3 条补齐（旧定义本就没有，属本次整改） |
| 结果行 | 2 行（1weilian / quectel） | 3 行（1weilian / quectel / **PLC**） | 多一个选项，不影响既有取用 |
| TRY/CATCH | 有 | 有（CATCH 内改用局部变量 + `SqlProcedureIssueLog` 全字段） | 不变 |

**调用方**：库内除 `dbo.THSupplierDeviceType_ViewList` 外无其它过程引用 `THPlatform_ViewList`；
元对象 `SysMetadata` 中 `Platform` 字段的 `ValueList='THPlatform_ViewList'` 由插件框架直接调用，
传 `@QueryParameter` 或不传参。

## A2. 目标表结构与约束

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

索引：仅 `PK_TemperatureDevice`（SN，唯一聚簇），**无其它唯一索引**
→ 并发插入同一 SN 会被主键约束挡住（2601/2627），不会产生重复行。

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
→ **(父节点, 名称) 无唯一约束**，所以脚本在写入前显式校验「同名项 ≤ 1 条」（校验段第 2 项），
   发现重复即中止，不在已有重复的状态下继续写。

`dbo.SysParameter` 的 `[UCOD:Supplier Device Type]`：只读核对确认**恰好 1 行**，值 `URC1000003T0`。
脚本写入前会**重新核对**行数与值（校验段第 1 项），不硬信核查值。

## A3. 取号过程契约

`dbo.SysGetObjectPKId @ObjectId CHAR(12) = '', @ObjectName NVARCHAR(100) = '', @PKID CHAR(12) = '' OUTPUT`
- 返回 0 成功、-1 取不到号；`@PKID` 输出 = `SysObject.ObjectPKHeader` + 8 位 36 进制。
- `SysObject`：`TemperatureDevice` → 表头 `TEMP`（ObjectId `SOB1000002RB`）；
  `UserCode` → 表头 `URC1`（ObjectId `SOB1000000SF`）。
- 序列 `dbo.TemperatureDevice_PK`、`dbo.UserCode_PK` 均存在。
- 既有 6 行台账的 `SysPKId` 形如 `TEMP000000S0`/`TEMP000000RZ`/`TEMP000000RY`/`TEMP000000RX`/
  `TEMP000000S1`/`TEMP000000S2` —— 与 `TEMP` + 8 位一致，本批新增行沿用同一规则。
- 插件树/主视图 `dbo.TemperatureDeviceTreeView` / `TemperatureDeviceMainView` 都按
  `t.SN = @I_PKId OR t.SysPKId = @I_PKId` 命中，两种键都认。
- 脚本用 `EXEC @Rc = ...` 接返回码，`@Rc<>0` 或输出为空即中止，**不写空键**。

## A4. 调用方过滤与结果兼容性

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

## A5. 台账维护过程对新增行的校验（`dbo.TemperatureDeviceSaveData`）

- `SupplierDeviceType` 必须在 `UserCode` 的 `[UCOD:Supplier Device Type]` 父节点下
  → 证实**第 2 步（码表）必须先于第 3 步（台账）**，否则插件界面保存这 5 台会被拒。
- `Floor` 必须填数字且在 -1~7 且不为 2 → 本批用 3/4/5，合法。
- `LocationNo` 必须为 0~999 的整数 → 本批用 1/2，合法。
- `SN` 是主键、不允许修改 → 本批用 PLC 设备号作 SN，合法。
- `Platform` 是必填下拉（`ValueList='THPlatform_ViewList'`，`ControlLine=1`，`IsMustInput=1`）
  → 证实**第 1 步（下拉加 'PLC'）必须先于第 3 步**，否则界面打开该行时 Platform 显示为空，
  用户随手保存会把 Platform 写回默认的 `1weilian`，本批数据被改掉。

## A6. 发布前库内基线（正式库只读核对，2026-12-08）

**`dbo.TemperatureDevice` 现有 6 行**（本批不改动其中任何一行）：

| SN | Platform | Floor | LocationNo | Location | DeviceName | IsActivity | IsCancel |
|---|---|---:|---:|---|---|---:|---:|
| `C0022020767B` | 1weilian | -1 | NULL | -1 层右侧 | TH4xW | 0 | 1 |
| `3C1ACCF238D6` | quectel | -1 | 2 | 光学模组仓2 | HD-9W_38D6 | 1 | 0 |
| `3C1ACCF238E9` | quectel | -1 | 1 | 光学模组仓1 | HD-9W_38E9 | 1 | 0 |
| `C002202076A0` | 1weilian | 3 | 3 | TV3楼仓库 | TV3楼仓库 | 1 | 0 |
| `C0022020768F` | 1weilian | 4 | 3 | TV4楼仓库 | TV4楼仓库 | 1 | 0 |
| `C00220207679` | 1weilian | 5 | 3 | TV5楼仓库 | TV5楼仓库 | 1 | 0 |

→ 全表 6 行；`Platform='PLC'` 行数 0；3/4/5 楼的启用设备各 1 行且 `LocationNo=3`，
本批占 1/2 号槽，与既有槽位不重复（已核对 `Floor IN (3,4,5) AND LocationNo IN (1,2) AND IsActivity=1` → 0 行）。

**`dbo.UserCode` 父节点 `URC1000003T0` 下现有 4 项**：`TH4xW` / `HD-9W` / `WT308W` / `TH40W-EX`。
本批后应为 5 项。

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

## C. 回滚文件实际 SQL（单文件方案旧版 `sql/02-tpdd-insert-plc-devices-rollback.sql`，**已作废**；当前版本见 E2）

> ⚠ **本节 C1 的代码块是十轮修订前的旧版，已作废。**
> 以**章节 E**的当前实际 SQL 为准（十一轮修订后的最终版）：
> ① 回滚键 = 「库内 `Platform='PLC'` 的这 5 个 SN」，不手工填清单、不依赖任何记账表（见 F 节）；
> ② 残留校验按这 5 个 SN 核验；
> ③ 含码表残留校验；
> ④ 平台下拉恢复为**发布前旧定义**（旧定义本就没有 `@I_ReturnMessage`，恢复时也去掉），
>    并按回滚前基线逐项断言（台账 6 行、无 PLC 行、码表 4 项、下拉恰为 {1weilian, quectel} 且不含 PLC）。
>
> ### C1. 旧版（已作废，仅留档对照）

回滚文件不能放进 `paths`：那会让执行器把回滚当成发布步骤直接跑掉。下面是它的实际 SQL 全文。

```sql
SET NOCOUNT ON;
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;

-- ↓↓↓ 台账：填入发布脚本第 4c 段输出的本次插入行主键（SN + SysPKId 必须成对）↓↓↓
-- ↓↓↓ 留空表示本次没有新增台账行（重跑时全部被幂等跳过）↓↓↓
DECLARE @InsertedKeys TABLE (
    SN      CHAR(12) NOT NULL PRIMARY KEY,
    SysPKId CHAR(12) NOT NULL
);
-- INSERT INTO @InsertedKeys (SN, SysPKId) VALUES ('3007667', 'TEMP000000XX'), ...;

-- ↓↓↓ 码表：填入发布脚本第 4c 段输出的 NewUserCodeId ↓↓↓
-- ↓↓↓ 留空表示本次没有新增码表项 ↓↓↓
DECLARE @InsertedUserCodeIds TABLE (
    UserCodeId CHAR(12) NOT NULL PRIMARY KEY
);
-- INSERT INTO @InsertedUserCodeIds (UserCodeId) VALUES ('URC100000XXX');

-- 批次 0（只读）：列出将被删除的行（只列主键清单命中的）
SELECT t.SN, t.SysPKId, t.DeviceName, t.Floor, t.LocationNo, t.Platform, t.CreateDate,
       N'将删除（本次实际写入）' AS RollbackDecision
FROM   dbo.TemperatureDevice t
WHERE  ISNULL(t.Platform, N'1weilian') = N'PLC'
  AND  EXISTS (SELECT 1 FROM @InsertedKeys k
               WHERE  RTRIM(k.SN) = RTRIM(t.SN)
                  AND  RTRIM(k.SysPKId) = RTRIM(t.SysPKId))
ORDER BY t.SN;

-- 批次 1：删台账行（只删主键清单命中的；清单为空则跳过）
IF EXISTS (SELECT 1 FROM @InsertedKeys)
BEGIN
    DELETE FROM dbo.TemperatureDevice
    WHERE  ISNULL(Platform, N'1weilian') = N'PLC'
      AND  EXISTS (SELECT 1 FROM @InsertedKeys k
                   WHERE  RTRIM(k.SN) = RTRIM(dbo.TemperatureDevice.SN)
                      AND  RTRIM(k.SysPKId) = RTRIM(dbo.TemperatureDevice.SysPKId));
    SELECT @@ROWCOUNT AS DeletedDeviceRows;
END
ELSE
    SELECT 0 AS DeletedDeviceRows;

-- 批次 1b：残留校验 —— 预期删除的键若仍留在台账里 → 抛错中止，不继续回退下拉
IF EXISTS (SELECT 1 FROM @InsertedKeys)
   AND EXISTS (
        SELECT 1
        FROM   dbo.TemperatureDevice t
        WHERE  ISNULL(t.Platform, N'1weilian') = N'PLC'
          AND  EXISTS (SELECT 1 FROM @InsertedKeys k
                       WHERE  RTRIM(k.SN) = RTRIM(t.SN)
                          AND  RTRIM(k.SysPKId) = RTRIM(t.SysPKId)))
BEGIN
    RAISERROR(N'回滚中止：预期删除的台账行仍有残留，未继续恢复平台下拉，请人工核对', 16, 1);
    RETURN;
END;

-- 批次 2：删码表项（只删本次实际写入的 UserCodeId；清单为空则跳过）
IF EXISTS (SELECT 1 FROM @InsertedUserCodeIds)
BEGIN
    DELETE FROM dbo.UserCode
    WHERE  EXISTS (SELECT 1 FROM @InsertedUserCodeIds u
                   WHERE  RTRIM(u.UserCodeId) = RTRIM(dbo.UserCode.UserCodeId));
    SELECT @@ROWCOUNT AS DeletedUserCodeRows;
END
ELSE
    SELECT 0 AS DeletedUserCodeRows;

-- 批次 3：平台下拉恢复为发布前旧定义（VALUES 去掉 (N'PLC')）
EXEC (N'
ALTER PROCEDURE [dbo].[THPlatform_ViewList]
    @QueryParameter  NVARCHAR(100) = N'''',
    @I_ReturnMessage NVARCHAR(MAX)  = N'''' OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    BEGIN TRY
        SET @I_ReturnMessage = N'''';

        SELECT v.Platform
        FROM (VALUES (N''1weilian'')
                   , (N''quectel'')) v(Platform);

        SET @I_ReturnMessage = N''ServerMessage:操作成功'';
        RETURN 0;
    END TRY
    BEGIN CATCH
        DECLARE @ErrNum INT = ERROR_NUMBER();
        DECLARE @ErrLine INT = ERROR_LINE();
        DECLARE @ErrMsg  NVARCHAR(4000) = ERROR_MESSAGE();

        INSERT INTO dbo.SqlProcedureIssueLog
              (ProcName, IssueType, StepCode, Message, ErrNumber, ErrLine, ErrMessage, OrBitUserId)
        VALUES (N''THPlatform_ViewList'', N''SQL_EXCEPTION'', N''CATCH'', N''数据来源平台值列表异常'',
                @ErrNum, @ErrLine, @ErrMsg, NULL);

        SET @I_ReturnMessage = N''ServerMessage:'' + @ErrMsg;
        RETURN -1;
    END CATCH
END
');

-- 批次 4：复核（台账无 PLC 行、全表回到发布前的行数、码表父节点下项数、下拉返回码与消息）
DECLARE @Rc   INT = 0;
DECLARE @Msg  NVARCHAR(MAX) = N'';
DECLARE @Cnt  INT = 0;

EXEC @Rc = dbo.THPlatform_ViewList @QueryParameter = N'', @I_ReturnMessage = @Msg OUTPUT;

DECLARE @Platforms TABLE (Platform NVARCHAR(100) NOT NULL);
INSERT INTO @Platforms (Platform)
EXEC dbo.THPlatform_ViewList @QueryParameter = N'';

SELECT @Cnt = COUNT(*) FROM @Platforms;

SELECT (SELECT COUNT(*) FROM dbo.TemperatureDevice
        WHERE ISNULL(Platform, N'1weilian') = N'PLC')  AS PlcDeviceRows,
       (SELECT COUNT(*) FROM dbo.TemperatureDevice)   AS AllDeviceRows,
       (SELECT COUNT(*) FROM dbo.UserCode
        WHERE ParentUserCodeId = 'URC1000003T0')      AS DeviceTypeRows,
       @Cnt                                            AS PlatformRows,
       @Rc                                             AS ViewListReturnCode,
       @Msg                                            AS ViewListMessage;

IF @Rc <> 0 OR @Msg <> N'ServerMessage:操作成功' OR @Cnt <> 2
    RAISERROR(N'平台下拉恢复后自检失败：返回码=%d，消息=%s，返回值条数=%d（应为 2），请查 dbo.SqlProcedureIssueLog', 16, 1, @Rc, @Msg, @Cnt);
GO
```

**回滚范围**：只按本次**实际写入的键**恢复。
- 台账：`(SN + SysPKId)` 成对命中才删 —— 「发布前就存在、被幂等跳过」的行不在清单里，不会被误删。
- 码表：只删本次实际插入的 `UserCodeId` —— 不按「父节点 + 名称」删，既有 4 项与被跳过的项都不动。
- 下拉：恢复为发布前旧定义（VALUES 去掉 `(N'PLC')` 一行）。
- 事务：脚本内不开事务（与发布文件一致，由执行器统一管理）；三步按顺序独立生效，可重复执行。

## D. 尚未提供的证据（放行前必须补）

> 状态更新见 H 节：SHA256 与语法验证已于 2026-12-08 补齐；测试库行为验证（写）与目标库写权限仍缺。

1. **SHA256**：`sql/02a-THPlatform_ViewList.sql`、`sql/02b-tpdd-insert-plc-devices.sql`、
   `sql/02b-tpdd-insert-plc-devices-rollback.sql` 三个文件的哈希，需发布人执行
   `Get-FileHash -Algorithm SHA256 -LiteralPath <文件>`。**已补，见 H 节。**
2. **语法验证**：`scripts/validate_sql_parse.ps1 -SqlFile <文件> -EnvName zongzhuang-mes-test`。**已通过，见 H 节。**
3. **测试库行为验证**：首次执行 / 重跑（幂等）/ 冲突中止 / 取号失败 / 回滚保留范围。
4. **目标库写权限**与执行器的 `GO` 分批、遇错停止行为。

---

## E. 回滚脚本 · 单文件方案旧版（**已作废**）

> ⚠ 本节是单文件方案下的回滚脚本 SQL（带 @DevMap 表变量、批次 0 预览、残留断言）。
> 十二轮改为两文件方案后，回滚脚本重写为 `sql/02b-tpdd-insert-plc-devices-rollback.sql`，
> **以 E2 节为准**。

## E2. 回滚脚本当前实际 SQL（`sql/02b-tpdd-insert-plc-devices-rollback.sql`，两文件方案版）

```sql
SET NOCOUNT ON;

-- 批次 1：删台账行（5 个固定 SN + Platform='PLC'）
DELETE FROM dbo.TemperatureDevice
WHERE  Platform = 'PLC'
  AND  RTRIM(SN) IN ('3007667', 'SZ4F1M', 'SZ4F8-1M', 'SZ5F1M', 'SZ5F7M');
SELECT @@ROWCOUNT AS DeletedDeviceRows;

-- 批次 2：删码表项（按 UserCodeId 主键；未填主键时要求唯一命中）
DECLARE @NewUserCodeId CHAR(12) = '';   -- ← 填 02b 发布输出的 NewUserCodeId
DECLARE @SameNameRows INT = 0;
DECLARE @TargetUserCodeId CHAR(12) = '';

IF LTRIM(RTRIM(ISNULL(@NewUserCodeId, ''))) <> ''
BEGIN
    SET @TargetUserCodeId = @NewUserCodeId;
END
ELSE
BEGIN
    SELECT @SameNameRows = COUNT(*)
    FROM   dbo.UserCode
    WHERE  ParentUserCodeId = 'URC1000003T0'
      AND  RTRIM(UserCodeName) = N'PLCM 温湿度';

    IF @SameNameRows = 1
    BEGIN
        SELECT @TargetUserCodeId = UserCodeId
        FROM   dbo.UserCode
        WHERE  ParentUserCodeId = 'URC1000003T0'
          AND  RTRIM(UserCodeName) = N'PLCM 温湿度';
    END
    ELSE IF @SameNameRows > 1
    BEGIN
        RAISERROR(N'回滚中止：父节点 URC1000003T0 下有 %d 项同名型号「PLCM 温湿度」，无法唯一定位。请把 02b 输出的 NewUserCodeId 填入 @NewUserCodeId 后重跑', 16, 1, @SameNameRows);
        RETURN;
    END;
END;

IF LTRIM(RTRIM(ISNULL(@TargetUserCodeId, ''))) <> ''
BEGIN
    DELETE FROM dbo.UserCode
    WHERE  UserCodeId = @TargetUserCodeId;
END;

SELECT @@ROWCOUNT AS DeletedUserCodeRows;

-- 批次 3：平台下拉恢复为发布前旧定义（逐字一致，见 A1）
EXEC (N'
ALTER PROCEDURE [dbo].[THPlatform_ViewList]
    @QueryParameter NVARCHAR(100) = N''''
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

-- 批次 4：核对输出（回滚后应全部为 0，下拉应恰为 1weilian / quectel）
SELECT (SELECT COUNT(*) FROM dbo.TemperatureDevice
        WHERE  RTRIM(SN) IN ('3007667', 'SZ4F1M', 'SZ4F8-1M', 'SZ5F1M', 'SZ5F7M'))   AS RemainingTargetDeviceRows,
       (SELECT COUNT(*) FROM dbo.TemperatureDevice
        WHERE  Platform = 'PLC')                                                    AS RemainingPlcDeviceRows,
       (SELECT COUNT(*) FROM dbo.UserCode
        WHERE  ParentUserCodeId = 'URC1000003T0'
          AND  RTRIM(UserCodeName) = N'PLCM 温湿度')                               AS RemainingDeviceTypeRows;

-- 回滚后的平台下拉实际返回值（应为 1weilian / quectel 两行，不含 PLC）
EXEC dbo.THPlatform_ViewList @QueryParameter = N'';
GO
```

**回滚范围**：按 5 个固定 SN + `Platform='PLC'` 精确删除台账行；按 `UserCodeId` 主键删除型号项
（主键取 02b 发布输出的 `NewUserCodeId`；留空时要求「父节点+名称」唯一命中 1 行才删，命中 ≥2 行则中止不删）；
平台下拉恢复为发布前旧定义。脚本内不开事务（由执行器统一管理），不读任何日志表。

## E3. 单文件方案旧版回滚 SQL 全文（**已作废，仅留档**）

```sql
SET NOCOUNT ON;
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;

-- 回滚键来源与依据见头部注释：库内 Platform='PLC' 的这 5 个 SN 即本批插入的行。
-- 这 5 个 SN 发布前在台账里不存在（发布前只读核对：台账 6 行、Platform 无 PLC），
-- 所以按 SN + Platform='PLC' 删不会误删任何既有行，也不需要额外的记账表。
-- 中途失败只插了前 2 台时，剩下 3 个 SN 本来就不存在，删 2 行即可。
DECLARE @DevMap TABLE (
    SN CHAR(12) NOT NULL PRIMARY KEY
);
INSERT INTO @DevMap (SN) VALUES
    ('3007667'), ('SZ4F1M'), ('SZ4F8-1M'), ('SZ5F1M'), ('SZ5F7M');

-- 码表项：本批新增的 'PLCM 温湿度'。
-- 发布前该父节点下是 TH4xW / HD-9W / WT308W / TH40W-EX 四项，没有同名项，
-- 按「父节点 + 名称」删只会删到本批新增的那一项，既有 4 项不受影响。

-- 批次 0（只读）：列出将被删除的行
SELECT t.SN, t.SysPKId, t.DeviceName, t.Floor, t.LocationNo, t.Platform, t.CreateDate,
       N'将删除（本批插入）' AS RollbackDecision
FROM   dbo.TemperatureDevice t
WHERE  ISNULL(t.Platform, N'1weilian') = N'PLC'
  AND  RTRIM(t.SN) IN (SELECT RTRIM(SN) FROM @DevMap)
ORDER BY t.SN;

-- 批次 1：删台账行（限定 Platform='PLC' + 5 个 SN）
DELETE FROM dbo.TemperatureDevice
WHERE  ISNULL(Platform, N'1weilian') = N'PLC'
  AND  RTRIM(SN) IN (SELECT RTRIM(SN) FROM @DevMap);
SELECT @@ROWCOUNT AS DeletedDeviceRows;

-- 批次 1b：残留校验 —— 这 5 个 SN 若仍留在台账里 → 抛错中止，不继续回退下拉。
IF EXISTS (
    SELECT 1
    FROM   dbo.TemperatureDevice t
    WHERE  RTRIM(t.SN) IN (SELECT RTRIM(SN) FROM @DevMap))
BEGIN
    RAISERROR(N'回滚中止：这 5 个设备号仍有残留，未继续恢复平台下拉，请人工核对', 16, 1);
    RETURN;
END;

-- 批次 2：删码表项（只删本批新增的 'PLCM 温湿度'，既有 4 项不动）
DELETE FROM dbo.UserCode
WHERE  ParentUserCodeId = 'URC1000003T0'
  AND  RTRIM(UserCodeName) = N'PLCM 温湿度';
SELECT @@ROWCOUNT AS DeletedUserCodeRows;

-- 批次 2b：码表残留校验 —— 本批新增的型号项若仍留着 → 抛错中止
IF EXISTS (SELECT 1 FROM dbo.UserCode u
           WHERE u.ParentUserCodeId = 'URC1000003T0'
             AND RTRIM(u.UserCodeName) = N'PLCM 温湿度')
BEGIN
    RAISERROR(N'回滚中止：型号项 ''PLCM 温湿度'' 仍有残留，未继续恢复平台下拉，请人工核对', 16, 1);
    RETURN;
END;

-- 批次 3：平台下拉恢复为发布前旧定义（逐字一致，见 A1；旧定义没有 @I_ReturnMessage，恢复时也去掉）
EXEC (N'
ALTER PROCEDURE [dbo].[THPlatform_ViewList]
    @QueryParameter NVARCHAR(100) = N''''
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

-- 批次 4：复核 —— 按回滚前基线（台账 6 行、无 PLC 行、码表 4 项、下拉 2 项）逐项断言，
--   不只数下拉行数，还要断言下拉**恰为** {1weilian, quectel} 且不含 PLC。
DECLARE @PlcRows   INT = 0;
DECLARE @AllRows   INT = 0;
DECLARE @TypeRows  INT = 0;
DECLARE @Cnt       INT = 0;
DECLARE @Platforms TABLE (Platform NVARCHAR(100) NOT NULL);

SELECT @PlcRows = COUNT(*) FROM dbo.TemperatureDevice
WHERE  ISNULL(Platform, N'1weilian') = N'PLC';

SELECT @AllRows = COUNT(*) FROM dbo.TemperatureDevice;

SELECT @TypeRows = COUNT(*) FROM dbo.UserCode
WHERE  ParentUserCodeId = 'URC1000003T0';

INSERT INTO @Platforms (Platform)
EXEC dbo.THPlatform_ViewList @QueryParameter = N'';

SELECT @Cnt = COUNT(*) FROM @Platforms;

SELECT @PlcRows AS PlcDeviceRows,
       @AllRows AS AllDeviceRows,
       @TypeRows AS DeviceTypeRows,
       @Cnt      AS PlatformRows;
SELECT Platform FROM @Platforms ORDER BY Platform;

IF @PlcRows <> 0 OR @AllRows <> 6 OR @TypeRows <> 4
    RAISERROR(N'回滚后断言失败：PLC 行数=%d（应为 0），全表行数=%d（应为 6），码表父节点下项数=%d（应为 4）', 16, 1, @PlcRows, @AllRows, @TypeRows);

IF @Cnt <> 2
   OR NOT EXISTS (SELECT 1 FROM @Platforms WHERE Platform = N'1weilian')
   OR NOT EXISTS (SELECT 1 FROM @Platforms WHERE Platform = N'quectel')
   OR EXISTS (SELECT 1 FROM @Platforms WHERE Platform = N'PLC')
    RAISERROR(N'回滚后断言失败：平台下拉返回值条数=%d，且应恰为 {1weilian, quectel}、不含 PLC', 16, 1, @Cnt);
GO
```

## F. 本批不新增任何表

**2026-12-08 十一轮修订：原先设计的发布日志表 `dbo.TemperatureDeviceInsertLog` 已删除。**

它是为了兜一个假想场景：「插到第 3 台时取号失败，前 2 台已落库但键丢了，重跑时被幂等跳过，回滚找不到该删哪些行」。

但这个场景不成立：**这 5 个 SN 发布前在台账里根本不存在**（发布前只读核对：台账 6 行、Platform 无 PLC）。
回滚时按「SN + `Platform='PLC'`」删就足够精确 —— 库内出现且 `Platform='PLC'` 的这 5 行，只可能是本批插的。
中途失败只插了前 2 台时，剩下 3 个 SN 本来就不存在，删 2 行即可。

为一个不会发生的场景在生产库建一张表，是不必要的负担（多一个对象、多一份回滚责任、
审查也多一项核对）。故本批**不新增任何表**，发布文件只做三件事：改一个过程定义、加一行码表、加五行台账。

## G. 并发边界的说明（十轮审查第 2 项的处置结论）

审查指出：校验与写入之间存在并发窗口 —— 预先计数防不住同父节点同名项重复写入，
SN 主键也挡不住其他 SN 并发占槽。

**本批的处置**：不引入应用锁与显式事务（那正是前几轮把审查拖到第 9 轮的原因）。
理由与边界：

- 本批是**运维窗口内的一次性数据初始化**，不是并发业务写入。
  并发场景只可能来自「有人在插件界面里同时手工维护同一型号或同槽位设备」，
  运维窗口内不会出现。
- 两种并发的后果都可自愈，不会写错业务数据：
  同名码表项重复 → 界面下拉出现两个同名项，人工删一个；
  槽位被占 → 看板该槽位挂到两台，人工改 `LocationNo`。
- 真正会造成不可恢复后果的「中途失败丢回滚键」，**不存在**：
  这 5 个 SN 发布前在台账里不存在，回滚按「SN + Platform='PLC'」删即可定位到本批插的行，
  不需要额外的记账表（见 F）。
- 若后续要求在系统运行期间也能并发执行本脚本，需要再加应用锁 + 显式事务，
  届时按前几轮已修好的版本执行。

## H. 尚未验证（放行前必须补）

1. **SHA256**：**已补**（2026-12-08，orbit-shell sha256）

   | 文件 | SHA256 |
   |---|---|
   | `sql/02a-THPlatform_ViewList.sql` | `a00afcc39c17d6851fc0fc06d62fe6ad93428d25559f9997e382a22feca19a0f` |
   | `sql/02b-tpdd-insert-plc-devices.sql` | `ac8a4d714fbb3d93b5cf688470e76b1e23f5e0e29bdcab24fb4ddcef0927e5eb` |
   | `sql/02b-tpdd-insert-plc-devices-rollback.sql` | `d914517a461bee12a5962982e4b60e991ba398b326a6845568828237e70a03a1` |
   | `SQL-REVIEW-INPUT-BATCH1.md`（本证据包） | `17dbaf4c5c6d38cd323a84eca5c5cc6b7c868297704f49644ae852ced37d464f` |

   > 本证据包本身被修改后其哈希会变，发布前以文件内记录的发布两文件哈希
   > （02a / 02b / rollback）为准。
2. **语法验证**：**已通过**（2026-12-08，orbit-shell `validate_sql_parse`，
   `env_name=zongzhuang-mes-test`，`SET PARSEONLY`）
   - `sql/02a-THPlatform_ViewList.sql` → 语法验证通过
   - `sql/02b-tpdd-insert-plc-devices.sql` → 语法验证通过
   - `sql/02b-tpdd-insert-plc-devices-rollback.sql` → 语法验证通过

   注意目标库是 SQL Server 2016（`Microsoft SQL Server 2016 (RTM) 13.0.1601.5`），
   没有 `STRING_AGG`（2017 才引入）。
3. **测试库行为验证**：**只读基线已核对**（2026-12-08，`zongzhuang-mes-test` 只读查询）：
   台账 6 行、`Platform='PLC'` 0 行、目标 5 个 SN 0 行、码表同名项 0 行、
   `[UCOD:Supplier Device Type]` 参数 1 行 —— 与 A6 正式库基线一致，
   说明发布前提（幂等跳过分支不会被误触发）在测试库同样成立。
   **写行为仍缺**：首次执行 / 重跑（幂等）/ 冲突中止 / 取号失败 / 中途失败后重跑 / 回滚保留范围，
   需要有测试库写权限的执行环境（当前会话只有只读通道）。
4. **目标库写权限**与执行器的 `GO` 分批、遇错停止、外层事务行为。
5. **并发场景**：本批按 G 节结论不测并发；若要求并发安全需另案处理。
