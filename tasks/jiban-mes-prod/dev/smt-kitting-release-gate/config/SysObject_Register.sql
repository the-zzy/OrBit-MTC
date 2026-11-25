-- =============================================
-- Description:	SMT 套料检查放行门禁 —— 业务表元对象登记
-- Remark:		两张业务表登记到 SysObject（取主键前缀 + 标准元维护入口）
--				日志表 SMTKittingReleaseLog 是自增主键，不登记
-- 环境：基板 MES
-- =============================================

DECLARE @ObjectId CHAR(12) = '';
DECLARE @ReturnMessage NVARCHAR(MAX) = N'';
DECLARE @IsNewRow BIT = 0;
DECLARE @ExceptionFieldName NVARCHAR(100) = N'';

IF NOT EXISTS (SELECT 1 FROM dbo.SysObject WHERE ObjectName = N'SMTKittingRelease')
BEGIN
    EXEC dbo.SysGetObjectPKId
        @ObjectName = N'SysObject',
        @PKID = @ObjectId OUTPUT;

    EXEC dbo.SysObjectSaveData
        @I_ReturnMessage = @ReturnMessage OUTPUT,
        @I_IsNewRow = @IsNewRow OUTPUT,
        @I_ExceptionFieldName = @ExceptionFieldName OUTPUT,
        @I_PKId = @ObjectId,
        @ObjectName = N'SMTKittingRelease',
        @ObjectDescription = N'SMT 套料检查放行状态',
        @ObjectType = N'O',
        @ObjectRev = N'10.00',
        @ObjectPKHeader = 'SKRE',
        @ObjectPKCounter = 0;

    SELECT  N'SMTKittingRelease' AS ObjectName,
            @ReturnMessage AS ReturnMessage,
            @ExceptionFieldName AS ExceptionFieldName,
            @ObjectId AS ObjectId;
END
ELSE
BEGIN
    SELECT  N'SMTKittingRelease' AS ObjectName,
            N'已登记，跳过' AS ReturnMessage,
            ObjectPKHeader,
            ObjectId
    FROM    dbo.SysObject
    WHERE   ObjectName = N'SMTKittingRelease';
END
GO

DECLARE @ObjectId2 CHAR(12) = '';
DECLARE @ReturnMessage2 NVARCHAR(MAX) = N'';
DECLARE @IsNewRow2 BIT = 0;
DECLARE @ExceptionFieldName2 NVARCHAR(100) = N'';

IF NOT EXISTS (SELECT 1 FROM dbo.SysObject WHERE ObjectName = N'SMTKittingReleaseItem')
BEGIN
    EXEC dbo.SysGetObjectPKId
        @ObjectName = N'SysObject',
        @PKID = @ObjectId2 OUTPUT;

    EXEC dbo.SysObjectSaveData
        @I_ReturnMessage = @ReturnMessage2 OUTPUT,
        @I_IsNewRow = @IsNewRow2 OUTPUT,
        @I_ExceptionFieldName = @ExceptionFieldName2 OUTPUT,
        @I_PKId = @ObjectId2,
        @ObjectName = N'SMTKittingReleaseItem',
        @ObjectDescription = N'SMT 套料检查异常站位明细',
        @ObjectType = N'O',
        @ObjectRev = N'10.00',
        @ObjectPKHeader = 'SKIT',
        @ObjectPKCounter = 0;

    SELECT  N'SMTKittingReleaseItem' AS ObjectName,
            @ReturnMessage2 AS ReturnMessage,
            @ExceptionFieldName2 AS ExceptionFieldName,
            @ObjectId2 AS ObjectId;
END
ELSE
BEGIN
    SELECT  N'SMTKittingReleaseItem' AS ObjectName,
            N'已登记，跳过' AS ReturnMessage,
            ObjectPKHeader,
            ObjectId
    FROM    dbo.SysObject
    WHERE   ObjectName = N'SMTKittingReleaseItem';
END
GO
