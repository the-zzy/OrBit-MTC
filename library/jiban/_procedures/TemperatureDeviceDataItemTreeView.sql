
-- =============================================================
-- 6) dbo.TemperatureDeviceDataItemTreeView —— 记录明细
--    标准温度/标准湿度用推送时落库的 StdTemperature / StdHumidity，
--    去掉按单一 sn 写死标准值的老硬编码（台账不再存上下限，此页不再关联台账）
-- =============================================================
CREATE PROCEDURE [dbo].[TemperatureDeviceDataItemTreeView]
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
                t.TemperatureDeviceDataID,
                t.sn,
                t.deviceName,
                t.status,
                t.deviceTypes,
                t.electricity,
                t.temperature,
                t.humidity,
                t.formaldehyde,
                t.tvoc,
                t.pm25,
                t.pm10,
                t.pm100,
                t.carbonDioxide,
                t.ammonia,
                t.light,
                t.pressure,
                t.ph,
                t.do1,
                t.do2,
                t.warning,
                t.di1,
                t.di2,
                t.RecordDate,
                t.CreateTime
            FROM dbo.TemperatureDeviceData t WITH (NOLOCK)
            WHERE t.TemperatureDeviceDataID = @I_PKId;

            RETURN 0;
        END

        IF LTRIM(RTRIM(@I_ParentPKId)) <> ''
        BEGIN
            SELECT
                t.TemperatureDeviceDataID,
                t.sn,
                t.deviceName,
                CASE WHEN t.status = 0 THEN '在线' ELSE '离线' END AS status,
                CONVERT(NVARCHAR(20), t.RecordDate, 120) AS RecordDate,
                t.StdTemperature AS '标准温度',
                t.temperature,
                t.StdHumidity AS '标准湿度',
                t.humidity
            FROM dbo.TemperatureDeviceData t WITH (NOLOCK)
            WHERE t.sn = @I_ParentPKId
            ORDER BY t.RecordDate DESC;

            RETURN 0;
        END

        SELECT
            t.sn AS TemperatureDeviceDataID,
            t.sn,
            t.deviceName
        FROM dbo.TemperatureDeviceData t WITH (NOLOCK)
        GROUP BY t.sn, t.deviceName
        ORDER BY t.deviceName;

        RETURN 0;
    END TRY
    BEGIN CATCH
        INSERT INTO dbo.SqlProcedureIssueLog
              (ProcName, IssueType, StepCode, Message, ErrNumber, ErrLine, ErrMessage, OrBitUserId)
        VALUES (N'TemperatureDeviceDataItemTreeView', N'SQL_EXCEPTION', N'CATCH', N'温湿度记录明细查询异常',
                ERROR_NUMBER(), ERROR_LINE(), ERROR_MESSAGE(), @I_OrBitUserId);

        SET @I_ReturnMessage = N'ServerMessage:' + ERROR_MESSAGE();
        RETURN -1;
    END CATCH
END
