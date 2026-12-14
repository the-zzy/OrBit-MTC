-- =====================================================================
-- 基板 TPDD 温湿度设备台账 · 01：TreeView 重设计
-- 目标库：基板 MES 正式 OrBitXIZC（jiban-mes-prod / 172.16.9.111）
--
-- 改动：
--   1) 列表结果集加第三列「仓库名称」（Location），第一列仍是 SN（客户端树的主键列不变）。
--   2) 排序由 `ORDER BY SN DESC` 改为 `LocationNo, SN`（按房间顺序；LocationNo 为空的排最后）。
--   3) 单行分支（@I_PKId 非空）保持只认 SN（基板 TemperatureDevice 没有 SysPKId 列），列与原来一致（6 列）。
--   4) 其余（参数签名、TRY/CATCH、返回码、日志）不变。
--
-- 基板台账 16 台全部在 2 楼（SaveData 已限制楼层只能填 2），故列表不再按楼层分组。
-- =====================================================================
CREATE PROCEDURE [dbo].[TemperatureDeviceTreeView]
    @I_ReturnMessage  NVARCHAR(MAX) = '' OUTPUT,
    @I_LanguageId     CHAR(1)       = '1',
    @I_PlugInCommand  VARCHAR(5)    = '',
    @I_FiltCondition  NVARCHAR(MAX) = '',
    @I_OrBitUserId    CHAR(12)      = '',
    @I_OrBitUserName  NVARCHAR(100) = '',
    @I_ResourceId     CHAR(12)      = '',
    @I_ResourceName   NVARCHAR(100) = '',
    @I_PKId           CHAR(12)      = '',
    @I_ParentPKId     CHAR(12)      = '',
    @I_Parameter      NVARCHAR(100) = ''
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    BEGIN TRY
        IF LTRIM(RTRIM(@I_PKId)) <> ''
        BEGIN
            SELECT
                t.SN,
                t.DeviceName,
                t.DeviceShortName,
                t.Floor,
                t.LocationNo,
                t.SupplierDeviceType
            FROM dbo.TemperatureDevice t WITH (NOLOCK)
            WHERE t.SN = @I_PKId;

            RETURN 0;
        END

        SELECT
            t.SN,
            t.DeviceName,
            t.Location AS WarehouseLocationName
        FROM dbo.TemperatureDevice t WITH (NOLOCK)
        WHERE t.IsCancel = 0
        ORDER BY ISNULL(t.LocationNo, 9999), t.SN;

        RETURN 0;
    END TRY
    BEGIN CATCH
        INSERT INTO dbo.SqlProcedureIssueLog
              (ProcName, IssueType, StepCode, Message, ErrNumber, ErrLine, ErrMessage, OrBitUserId)
        VALUES (N'TemperatureDeviceTreeView', N'SQL_EXCEPTION', N'CATCH', N'温湿度设备台账树查询异常',
                ERROR_NUMBER(), ERROR_LINE(), ERROR_MESSAGE(), @I_OrBitUserId);

        SET @I_ReturnMessage = N'ServerMessage:' + ERROR_MESSAGE();
        RETURN -1;
    END CATCH
END
