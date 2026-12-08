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
-- 2026-12-08 二轮审查后改：改为单批次动态 ALTER（EXEC + 字符串），
--   去掉中间的 GO —— 过程定义必须独立成批，动态执行可避免执行器 GO 分批的不确定性。
--   目标库已存在该过程（最后修改 2026-11-06），IF NOT EXISTS 分支仅为测试库兜底。
-- 2026-12-08 六轮审查后改（阻断项）：缺少存储过程强制规则第 3 条的返回值/消息契约。
--   旧定义只有 @QueryParameter 一个入参，没有 @I_ReturnMessage。
--   整改方式（兼容既有调用）：新增 @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT，
--   放在参数列表**末尾**且带默认值 —— 既有调用方（插件下拉、元对象 ValueList）
--   只传 @QueryParameter 或不传参，调用方式完全不变。
--   成功时 SET @I_ReturnMessage = N'ServerMessage:操作成功'，失败时带具体信息。
--   回滚脚本恢复的是发布前的旧定义（逐字一致，本就无 @I_ReturnMessage）：
--   那是「回到发布前状态」，不是新写的过程，规则第 3 条不追溯适用。
-- =====================================================================
SET NOCOUNT ON;

IF OBJECT_ID(N'dbo.THPlatform_ViewList', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.THPlatform_ViewList AS BEGIN SET NOCOUNT ON; SELECT N'''' AS value; END');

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

        -- 数据来源平台：''PLC'' = 总装自有 PLCM 温湿度设备（2026-12-07 新增）
        SELECT v.Platform
        FROM (VALUES (N''1weilian'')
                   , (N''quectel'')
                   , (N''PLC'')) v(Platform);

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

-- 复核：下拉现在返回哪些，并检查过程返回码、消息与三个结果值
-- 2026-12-08 四轮审查后改（阻断项）：末尾复核没检查过程返回码，
--   过程返回 -1（异常已写 SqlProcedureIssueLog）时复核照样「成功」返回空结果，看不出失败。
-- 2026-12-08 七轮审查后改（阻断项）：只判断返回码不够，
--   还要断言成功消息与三个结果值（1weilian / quectel / PLC）。
DECLARE @Rc  INT = 0;
DECLARE @Msg NVARCHAR(MAX) = N'';
DECLARE @Cnt INT = 0;

EXEC @Rc = dbo.THPlatform_ViewList @QueryParameter = N'', @I_ReturnMessage = @Msg OUTPUT;
IF @Rc <> 0
BEGIN
    RAISERROR(N'平台下拉重建后自检失败：dbo.THPlatform_ViewList 返回 %d（%s），脚本中止（请查 dbo.SqlProcedureIssueLog）', 16, 1, @Rc, @Msg);
    RETURN;
END;

IF @Msg <> N'ServerMessage:操作成功'
BEGIN
    RAISERROR(N'平台下拉重建后自检失败：成功消息不符，实际为 %s', 16, 1, @Msg);
    RETURN;
END;

DECLARE @Platforms TABLE (Platform NVARCHAR(100) NOT NULL);

INSERT INTO @Platforms (Platform)
EXEC dbo.THPlatform_ViewList @QueryParameter = N'';

SELECT @Cnt = COUNT(*) FROM @Platforms;

IF @Cnt <> 3
   OR NOT EXISTS (SELECT 1 FROM @Platforms WHERE Platform = N'1weilian')
   OR NOT EXISTS (SELECT 1 FROM @Platforms WHERE Platform = N'quectel')
   OR NOT EXISTS (SELECT 1 FROM @Platforms WHERE Platform = N'PLC')
BEGIN
    RAISERROR(N'平台下拉重建后自检失败：返回值条数=%d（应为 3：1weilian/quectel/PLC），请核对', 16, 1, @Cnt);
    RETURN;
END;

SELECT Platform FROM @Platforms ORDER BY Platform;
