-- =====================================================================
-- 回滚：撤销 02a + 02b（TPDD 插件台账新增 5 台 PLCM 设备）
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 撤销三件事，顺序与发布相反：
--   1) 删 dbo.TemperatureDevice 里本批插入的 5 行（5 个固定 SN + Platform='PLC'）
--   2) 删 dbo.UserCode 里本批新增的型号项（按 UserCodeId 主键精确删）
--   3) dbo.THPlatform_ViewList 恢复为发布前旧定义（只含 1weilian / quectel）
--
-- 精确性依据：这 5 个 SN 发布前在台账里不存在
--   （发布前只读核对：台账 6 行、无 Platform='PLC' 行），
--   所以按「SN + Platform='PLC'」删不会误删任何既有行。
--
-- 码表回滚为什么按主键而不是按名称：
--   dbo.UserCode 只有 UserCodeId 主键，没有 (父节点,名称) 唯一约束。
--   若库里存在与 'PLCM 温湿度' 同名的另一项，按名称删会把它一起删掉。
--   所以：把 02b 发布输出的 NewUserCodeId 填进下面的 @NewUserCodeId，
--   回滚按主键删这一行。
--   留空时的兜底：只有当「父节点 + 名称」恰好命中 1 行时才删那唯一的一行；
--   命中 0 行 = 本批没插过（幂等跳过），不删；命中 ≥2 行 = 有同名歧义，
--   RAISERROR 中止，不删任何一行（宁可留残，也不误删既有行）。
--
-- 事务：脚本内不开事务（与发布文件一致，由执行器统一管理）。
--   三步按顺序独立生效；重复执行第二次影响 0 行。
-- ⚠ 本批不删 dbo.TemperatureDeviceData / dbo.TemperatureDeviceDataWarn：
--   本批只发布台账侧，没有发布取数过程 dbo.APIBP_PLCEnvPull，
--   那两张表里这 5 台的数据不是本批写入的。
-- =====================================================================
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
    -- 已填主键：只删这一行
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

-- 批次 3：平台下拉恢复为发布前旧定义（逐字一致，见 SQL-REVIEW-INPUT-BATCH1.md A1）
--   注意：旧定义没有 @I_ReturnMessage 参数，恢复时也去掉 —— 回到发布前状态。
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
