-- =====================================================================
-- 基板 TPDD 温湿度设备台账 · 回滚：TemperatureDeviceTreeView 恢复为发布前定义
-- 目标库：基板 MES 正式 OrBitXIZC（jiban-mes-prod / 172.16.9.111）
-- 来源：2026-12-10 procedure_pull 拉到的现网原文，只把 CREATE 改成 ALTER。
-- =====================================================================


ALTER PROCEDURE [dbo].[TemperatureDeviceTreeView]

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

            t.DeviceName

        FROM dbo.TemperatureDevice t WITH (NOLOCK)

        WHERE t.IsCancel = 0

        ORDER BY t.SN DESC;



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

