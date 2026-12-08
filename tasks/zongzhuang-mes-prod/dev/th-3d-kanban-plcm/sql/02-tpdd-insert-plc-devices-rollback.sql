-- =====================================================================
-- 回滚：撤销「TPDD 插件台账新增 5 台 PLCM 设备」
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 撤销三件事，顺序与发布相反：
--   1) 删 dbo.TemperatureDevice 里本批实际写入的行
--   2) 删 dbo.UserCode 里本批实际写入的型号项
--   3) dbo.THPlatform_ViewList 的下拉恢复为只有 1weilian / quectel
--
-- 2026-12-08 十一轮修订：回滚键改为「库内 Platform='PLC' 的这 5 行」，
--   不再引入额外的记账表。
--   依据：这 5 个 SN 发布前在台账里不存在（发布前只读核对：台账 6 行、Platform 无 PLC），
--   库内出现且 Platform='PLC' 的这 5 行就是本批插入的，不存在误删既有行的可能。
--   中途失败只插了前 2 台时，剩下 3 个 SN 本来就不存在，删 2 行即可。
--
-- 事务：脚本内不开事务（与发布文件一致，事务由执行器统一管理）。
--   三步按顺序独立生效；重复执行第二次影响 0 行。
-- ⚠ 若看板已引用这 5 台，回滚后看板不再显示该设备。
-- ⚠ 本批不删 dbo.TemperatureDeviceData / dbo.TemperatureDeviceDataWarn：
--   本批只发布台账侧，没有发布取数过程 dbo.APIBP_PLCEnvPull，
--   那两张表里这 5 台的数据不是本批写入的。
-- =====================================================================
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

-- 批次 3：平台下拉恢复为**发布前旧定义**（逐字一致，见证据包 A1）。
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
