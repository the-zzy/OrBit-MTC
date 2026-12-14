-- =====================================================================
-- 基板 TPDD 温湿度设备台账 · 04：DeleteData 一律拒绝（本页不允许删除）
-- 目标库：基板 MES 正式 OrBitXIZC（jiban-mes-prod / 172.16.9.111）
--
-- 口径（用户确认）：温湿度设备台账**不允许新增、不允许删除**，只允许改设备名称 / 设备简称。
--   客户端侧已把 SysMetadata.MainDelete 置空（不再出删除按钮），
--   本过程再兜一层：任何调用都直接拒绝，不改任何数据。
--
-- 参数签名与现网保持一致（客户端按元对象调用），TRY/CATCH 与返回码规范不变。
-- 回滚：rollback/04-TemperatureDeviceDeleteData.sql（= 现网原文改 ALTER）
-- =====================================================================
CREATE PROCEDURE [dbo].[TemperatureDeviceDeleteData]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT,
    @I_LanguageId CHAR(1) = '1',
    @I_PlugInCommand VARCHAR(5) = '',
    @I_OrBitUserId CHAR(12) = '',
    @I_OrBitUserName NVARCHAR(100) = '',
    @I_ResourceId CHAR(12) = '',
    @I_ResourceName NVARCHAR(100) = '',
    @I_PKId CHAR(12) = '',
    @I_ParentPKId CHAR(12) = '',
    @I_Parameter NVARCHAR(100) = ''
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

        SET @I_ReturnMessage = N'ServerMessage:温湿度设备台账不允许删除，如需停用设备请联系管理员';
        RETURN -1;
    END TRY
    BEGIN CATCH
        INSERT INTO dbo.SqlProcedureIssueLog (
            ProcName, IssueType, StepCode, Message,
            ErrNumber, ErrLine, ErrMessage, OrBitUserId, CreateDate
        )
        VALUES (
            N'TemperatureDeviceDeleteData', N'SQL_EXCEPTION', N'CATCH', N'温湿度设备台账删除异常',
            ERROR_NUMBER(), ERROR_LINE(), ERROR_MESSAGE(), @I_OrBitUserId, GETDATE()
        );

        SET @I_ReturnMessage = N'ServerMessage:' + ERROR_MESSAGE();
        RETURN -1;
    END CATCH
END;
