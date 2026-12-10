--**==================================================------
--**注意：执行脚本后会修改表结构，请确认执行
--**==================================================------
--
-- 表名：MonthlyEarlyShiftSchedule
-- 说明：每月早班排班（基板正式库 jiban-mes-prod）
-- 用途：静态事务对象 DutySchedule 的「每月早班排班」网格，页面可直接增删改行后保存
-- 关联：SysUser.EmployeeNo / SysUser.UserDescription（人员来源，仅作业务关联，不建外键）
--

-----=====================[MonthlyEarlyShiftSchedule](创建表、修改表)==================================---
IF NOT EXISTS (SELECT * FROM dbo.sysobjects WHERE [name] = N'MonthlyEarlyShiftSchedule' AND xtype = N'U')
BEGIN
    CREATE TABLE [dbo].[MonthlyEarlyShiftSchedule]
    (
        [MonthlyEarlyShiftScheduleId] CHAR(12) NOT NULL CONSTRAINT [PK_MonthlyEarlyShiftSchedule] PRIMARY KEY,
        [ShiftDate]                    DATETIME NOT NULL DEFAULT GETDATE(),
        [ShiftName]                    NVARCHAR(20) NOT NULL DEFAULT '',
        [EmployeeNo]                   NVARCHAR(50) NOT NULL DEFAULT '',
        [EmployeeName]                 NVARCHAR(50) NOT NULL DEFAULT '',
        [Remark]                       NVARCHAR(200) NOT NULL DEFAULT '',
        [CreateDate]                   DATETIME NOT NULL DEFAULT GETDATE(),
        [ModifyDate]                   DATETIME NOT NULL DEFAULT GETDATE(),
        [IsCancel]                     BIT NOT NULL DEFAULT 0
    );
END
ELSE
BEGIN
    IF NOT EXISTS (
        SELECT * FROM dbo.syscolumns
        WHERE id = OBJECT_ID(N'dbo.MonthlyEarlyShiftSchedule', N'U') AND name = N'ShiftDate'
    )
    BEGIN
        ALTER TABLE [dbo].[MonthlyEarlyShiftSchedule] ADD [ShiftDate] DATETIME NOT NULL DEFAULT GETDATE();
    END;

    IF NOT EXISTS (
        SELECT * FROM dbo.syscolumns
        WHERE id = OBJECT_ID(N'dbo.MonthlyEarlyShiftSchedule', N'U') AND name = N'ShiftName'
    )
    BEGIN
        ALTER TABLE [dbo].[MonthlyEarlyShiftSchedule] ADD [ShiftName] NVARCHAR(20) NOT NULL DEFAULT '';
    END;

    IF NOT EXISTS (
        SELECT * FROM dbo.syscolumns
        WHERE id = OBJECT_ID(N'dbo.MonthlyEarlyShiftSchedule', N'U') AND name = N'EmployeeNo'
    )
    BEGIN
        ALTER TABLE [dbo].[MonthlyEarlyShiftSchedule] ADD [EmployeeNo] NVARCHAR(50) NOT NULL DEFAULT '';
    END;

    IF NOT EXISTS (
        SELECT * FROM dbo.syscolumns
        WHERE id = OBJECT_ID(N'dbo.MonthlyEarlyShiftSchedule', N'U') AND name = N'EmployeeName'
    )
    BEGIN
        ALTER TABLE [dbo].[MonthlyEarlyShiftSchedule] ADD [EmployeeName] NVARCHAR(50) NOT NULL DEFAULT '';
    END;

    IF NOT EXISTS (
        SELECT * FROM dbo.syscolumns
        WHERE id = OBJECT_ID(N'dbo.MonthlyEarlyShiftSchedule', N'U') AND name = N'Remark'
    )
    BEGIN
        ALTER TABLE [dbo].[MonthlyEarlyShiftSchedule] ADD [Remark] NVARCHAR(200) NOT NULL DEFAULT '';
    END;

    IF NOT EXISTS (
        SELECT * FROM dbo.syscolumns
        WHERE id = OBJECT_ID(N'dbo.MonthlyEarlyShiftSchedule', N'U') AND name = N'CreateDate'
    )
    BEGIN
        ALTER TABLE [dbo].[MonthlyEarlyShiftSchedule] ADD [CreateDate] DATETIME NOT NULL DEFAULT GETDATE();
    END;

    IF NOT EXISTS (
        SELECT * FROM dbo.syscolumns
        WHERE id = OBJECT_ID(N'dbo.MonthlyEarlyShiftSchedule', N'U') AND name = N'ModifyDate'
    )
    BEGIN
        ALTER TABLE [dbo].[MonthlyEarlyShiftSchedule] ADD [ModifyDate] DATETIME NOT NULL DEFAULT GETDATE();
    END;

    IF NOT EXISTS (
        SELECT * FROM dbo.syscolumns
        WHERE id = OBJECT_ID(N'dbo.MonthlyEarlyShiftSchedule', N'U') AND name = N'IsCancel'
    )
    BEGIN
        ALTER TABLE [dbo].[MonthlyEarlyShiftSchedule] ADD [IsCancel] BIT NOT NULL DEFAULT 0;
    END;
END
GO

-- 业务表：表新建或补列之后都检查序列
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE name = N'MonthlyEarlyShiftSchedule_PK' AND schema_id = SCHEMA_ID(N'dbo'))
BEGIN
    CREATE SEQUENCE [dbo].[MonthlyEarlyShiftSchedule_PK]
        AS BIGINT
        START WITH 1
        INCREMENT BY 1
        NO CYCLE;
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.MonthlyEarlyShiftSchedule')
      AND minor_id = 0
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'每月早班排班',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'MonthlyEarlyShiftSchedule';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.MonthlyEarlyShiftSchedule')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.MonthlyEarlyShiftSchedule'), N'MonthlyEarlyShiftScheduleId', 'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'每月早班排班主键',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'MonthlyEarlyShiftSchedule',
        @level2type = N'COLUMN', @level2name = N'MonthlyEarlyShiftScheduleId';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.MonthlyEarlyShiftSchedule')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.MonthlyEarlyShiftSchedule'), N'ShiftDate', 'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'早班日期',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'MonthlyEarlyShiftSchedule',
        @level2type = N'COLUMN', @level2name = N'ShiftDate';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.MonthlyEarlyShiftSchedule')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.MonthlyEarlyShiftSchedule'), N'ShiftName', 'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'班次名称',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'MonthlyEarlyShiftSchedule',
        @level2type = N'COLUMN', @level2name = N'ShiftName';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.MonthlyEarlyShiftSchedule')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.MonthlyEarlyShiftSchedule'), N'EmployeeNo', 'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'早班工号',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'MonthlyEarlyShiftSchedule',
        @level2type = N'COLUMN', @level2name = N'EmployeeNo';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.MonthlyEarlyShiftSchedule')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.MonthlyEarlyShiftSchedule'), N'EmployeeName', 'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'早班人姓名',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'MonthlyEarlyShiftSchedule',
        @level2type = N'COLUMN', @level2name = N'EmployeeName';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.MonthlyEarlyShiftSchedule')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.MonthlyEarlyShiftSchedule'), N'Remark', 'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'备注',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'MonthlyEarlyShiftSchedule',
        @level2type = N'COLUMN', @level2name = N'Remark';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.MonthlyEarlyShiftSchedule')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.MonthlyEarlyShiftSchedule'), N'CreateDate', 'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'创建时间',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'MonthlyEarlyShiftSchedule',
        @level2type = N'COLUMN', @level2name = N'CreateDate';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.MonthlyEarlyShiftSchedule')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.MonthlyEarlyShiftSchedule'), N'ModifyDate', 'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'修改时间',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'MonthlyEarlyShiftSchedule',
        @level2type = N'COLUMN', @level2name = N'ModifyDate';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.MonthlyEarlyShiftSchedule')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.MonthlyEarlyShiftSchedule'), N'IsCancel', 'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'是否作废',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'MonthlyEarlyShiftSchedule',
        @level2type = N'COLUMN', @level2name = N'IsCancel';
END
GO

-- =============================================
-- 登记元对象（SysObject）
-- =============================================
DECLARE @ObjectId CHAR(12) = '';
DECLARE @ReturnMessage NVARCHAR(MAX) = N'';
DECLARE @IsNewRow BIT = 0;
DECLARE @ExceptionFieldName NVARCHAR(100) = N'';

IF NOT EXISTS (SELECT 1 FROM dbo.SysObject WHERE ObjectName = N'MonthlyEarlyShiftSchedule')
BEGIN
    EXEC dbo.SysGetObjectPKId
        @ObjectName = N'SysObject',
        @PKID = @ObjectId OUTPUT;

    EXEC dbo.SysObjectSaveData
        @I_ReturnMessage = @ReturnMessage OUTPUT,
        @I_IsNewRow = @IsNewRow OUTPUT,
        @I_ExceptionFieldName = @ExceptionFieldName OUTPUT,
        @I_PKId = @ObjectId,
        @ObjectName = N'MonthlyEarlyShiftSchedule',
        @ObjectDescription = N'每月早班排班',
        @ObjectType = N'O',
        @ObjectRev = N'10.00',
        @ObjectPKHeader = 'MES1',
        @ObjectPKCounter = 0;

    SELECT @ReturnMessage AS ReturnMessage, @ExceptionFieldName AS ExceptionFieldName;
END
GO

SELECT ObjectId, ObjectName, ObjectPKHeader
FROM dbo.SysObject WITH(NOLOCK)
WHERE ObjectName = N'MonthlyEarlyShiftSchedule';
GO
