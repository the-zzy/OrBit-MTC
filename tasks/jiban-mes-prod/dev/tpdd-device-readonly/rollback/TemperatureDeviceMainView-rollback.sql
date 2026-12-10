-- =====================================================================
-- 基板 TPDD 温湿度设备台账 · 回滚：TemperatureDeviceMainView 恢复为发布前定义
-- 目标库：基板 MES 正式 OrBitXIZC（jiban-mes-prod / 172.16.9.111）
-- 来源：2026-12-10 procedure_pull 拉到的现网原文，只把 CREATE 改成 ALTER。
-- =====================================================================
ALTER PROCEDURE [dbo].[TemperatureDeviceMainView]
    @I_PKId CHAR(12) = ''
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    BEGIN TRY
        SELECT
            t.SN,
            t.DeviceName,
            t.DeviceShortName,
            t.Floor,
            t.LocationNo,
            t.Location AS WarehouseLocationName,
            t.SupplierDeviceType
        FROM dbo.TemperatureDevice t WITH (NOLOCK)
        WHERE t.SN = @I_PKId;

        RETURN 0;
    END TRY
    BEGIN CATCH
        INSERT INTO dbo.SqlProcedureIssueLog
              (ProcName, IssueType, StepCode, Message, ErrNumber, ErrLine, ErrMessage, OrBitUserId)
        VALUES (N'TemperatureDeviceMainView', N'SQL_EXCEPTION', N'CATCH', N'温湿度设备台账主视图查询异常',
                ERROR_NUMBER(), ERROR_LINE(), ERROR_MESSAGE(), NULL);

        RETURN -1;
    END CATCH
END
