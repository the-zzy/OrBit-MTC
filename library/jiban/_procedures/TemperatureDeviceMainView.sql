-- =====================================================================
-- 基板 TPDD 温湿度设备台账 · 02：MainView 重设计
-- 目标库：基板 MES 正式 OrBitXIZC（jiban-mes-prod / 172.16.9.111）
--
-- 改动：
--   1) 主键仍只认 SN（基板 TemperatureDevice 没有 SysPKId 列，不能照抄总装版）。
--   2) 结果列保持 7 列、顺序不变（SN / 设备名称 / 设备简称 / 楼层 / 仓库位置 / 仓库名称 /
--      供应商设备类型）—— 列名必须与 SysMetadataField.FieldName 对得上，不能增删。
--   3) 其余（参数签名、TRY/CATCH、返回码、日志）不变。
-- =====================================================================
CREATE PROCEDURE [dbo].[TemperatureDeviceMainView]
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
