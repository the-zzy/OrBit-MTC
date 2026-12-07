-- =====================================================================
-- 需求 2 · 第一步：数据来源平台新增一个类型 'PLC'
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
-- 背景：插件台账 dbo.TemperatureDevice 的「数据来源平台」字段由元对象
--       TemperatureDeviceData(MTD1000002GW) 的字段 Platform(MDF100000G5P) 定义，
--       IsValueListUsage=1、ValueList='THPlatform_ViewList'、ControlLine=1（必填下拉）。
--       下拉内容来自 dbo.THPlatform_ViewList，当前只有 '1weilian'、'quectel' 两项。
--       原来的 1weilian / quectel 都按 Platform 过滤设备，新增 'PLC' 后：
--         - APIBP_1weilianHistoryPull 仍只取 Platform='1weilian'；
--         - APIBP_QuectelEnvPull 仍只取 Platform='quectel'；
--         - dbo.APIBP_PLCEnvPull 只取 Platform='PLC'。
--         三条互不影响。
-- 影响：只改一个下拉过程，不动表结构、不动其它过程。
-- 备注：基板正式库没有 THPlatform_ViewList（基板台账无 Platform 字段），本次不用改。
-- 回滚：把下面 VALUES 里的 , (N'PLC') 一行去掉再 ALTER 回去即可。
-- =====================================================================

IF OBJECT_ID(N'dbo.THPlatform_ViewList', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.THPlatform_ViewList AS BEGIN SET NOCOUNT ON; SELECT N'''' AS value; END');
GO

ALTER PROCEDURE [dbo].[THPlatform_ViewList]
    @QueryParameter NVARCHAR(100) = ''
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    BEGIN TRY
        -- 数据来源平台：'PLC' = 总装自有 PLCM 温湿度设备（2026-12-07 新增）
        SELECT v.Platform
        FROM (VALUES (N'1weilian')
                   , (N'quectel')
                   , (N'PLC')) v(Platform);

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
GO
