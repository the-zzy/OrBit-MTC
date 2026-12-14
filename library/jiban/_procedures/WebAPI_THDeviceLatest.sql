-- =====================================================================
-- 基板温湿度：按 SN 列表一次取每台最新一条
-- 目标库：基板 MES 正式 OrBitXIZC（jiban-mes-prod / 172.16.9.111）
-- 对象：dbo.WebAPI_THDeviceLatest
--
-- 用途：总装 3D 温湿度看板二层原来逐间房发跨实例请求（13 次），改成一次调本过程。
--   实测（2026-12-14）：13 次 seek 在本库本地执行不到 1 ms；
--   总装侧经链接服务器逐次请求一条语句 26 ms（热）/ 357 ms（冷）。
--
-- 跨库调用约束（总装侧用 OPENQUERY 调本过程）：
--   1) 只出一个结果集，任何路径都不提前 RETURN —— 零命中也返回列；
--   2) 用表变量、不建临时表，表变量上不带表提示；
--   3) 不用动态 SQL；
--   4) SN 列类型与 dbo.TemperatureDeviceData.sn 一致（VARCHAR(50)），保证走
--      IX_DeviceRealTimeData_SN_Date (sn, RecordDate) 索引 seek。
--
-- 参数：@SNs = 逗号分隔的 SN 清单（12 位设备号，无单引号）。
-- 回滚：rollback/02-WebAPI_THDeviceLatest.rollback.sql（删除过程，人工执行；
--       删除前总装侧 WebAPI_THKanbanFlash 必须已回滚）
-- =====================================================================
CREATE PROCEDURE dbo.WebAPI_THDeviceLatest
    @SNs NVARCHAR(MAX) = N''
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
    BEGIN TRY
        DECLARE @L TABLE (SN VARCHAR(50) NOT NULL PRIMARY KEY);
        INSERT INTO @L (SN)
        SELECT DISTINCT LTRIM(RTRIM(value))
        FROM STRING_SPLIT(ISNULL(@SNs, N''), N',')
        WHERE LTRIM(RTRIM(value)) <> N'';

        SELECT m.SN, d.temperature, d.humidity, d.StdTemperature, d.StdHumidity, d.RecordDate
        FROM @L m
        OUTER APPLY (
            SELECT TOP 1 x.temperature, x.humidity, x.StdTemperature, x.StdHumidity, x.RecordDate
            FROM dbo.TemperatureDeviceData x WITH (NOLOCK)
            WHERE x.SN = m.SN
            ORDER BY x.RecordDate DESC
        ) d
        ORDER BY m.SN;
        RETURN 0;
    END TRY
    BEGIN CATCH
        INSERT INTO dbo.SqlProcedureIssueLog
              (ProcName, IssueType, StepCode, Message, ErrNumber, ErrLine, ErrMessage, OrBitUserId)
        VALUES (N'WebAPI_THDeviceLatest', N'SQL_EXCEPTION', N'CATCH', N'温湿度设备最新一条查询异常',
                ERROR_NUMBER(), ERROR_LINE(), ERROR_MESSAGE(), NULL);
        RETURN -1;
    END CATCH
END
