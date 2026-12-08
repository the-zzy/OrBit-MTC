-- =====================================================================
-- 需求 2 · 02a：台账「数据来源平台」下拉增加 'PLC'
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 本文件只做一件事：改写存储过程 dbo.THPlatform_ViewList，
--   返回的 Platform 下拉里多一个 'PLC'。不写任何业务数据。
--
-- 为什么必须先发这一步：
--   dbo.TemperatureDevice.Platform 是必填下拉
--   （SysMetadataField.MetadataFieldId = MDF100000G5P，ValueList='THPlatform_ViewList'，
--     ControlLine=1，IsMustInput=1）。
--   下拉里没有 'PLC' 时，插件界面打开 02b 新增的 5 台设备，Platform 显示为空，
--   用户随手一存就会被写回列默认值 '1weilian'，02b 写入的数据被改掉。
--
-- 与发布前定义的差异：
--   参数：@QueryParameter 位置与默认值不变；
--         末尾新增 @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT（带默认值），
--         既有调用方只传 @QueryParameter 或不传参，调用方式完全不变。
--   结果：结果列仍是 Platform（形状不变）；返回码仍是 0 / -1。
--   行数：2 行（1weilian / quectel）→ 3 行（1weilian / quectel / PLC）。
--
-- 用动态 EXEC(ALTER PROCEDURE) 的原因：ALTER PROCEDURE 必须是批次内第一条语句，
--   放前面的 SET 会让它单独成批。
--
-- 调用方不受影响：库内除 dbo.THSupplierDeviceType_ViewList 外无其它过程引用本过程；
--   元对象 Platform 字段由插件框架直接调用（传 @QueryParameter 或不传参）。
--
-- 回滚：sql/02b-tpdd-insert-plc-devices-rollback.sql 的批次 3
--   （恢复为发布前旧定义，逐字一致，见 SQL-REVIEW-INPUT-BATCH1.md A1）
-- =====================================================================
SET NOCOUNT ON;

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
GO
