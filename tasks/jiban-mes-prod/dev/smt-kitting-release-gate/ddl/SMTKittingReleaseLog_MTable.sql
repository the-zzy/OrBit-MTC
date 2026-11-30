--**==================================================------
--**注意：执行脚本后会修改表结构，请确认执行
--****************************************************------
--**==================================================------
-- 表：SMTKittingReleaseLog
-- 用途：SMT 套料检查核对流水：每次确认事件一行，只增不改，是核对报表的唯一数据源
-- 环境：基板 MES（jiban-mes-prod / jiban-mes-test）
--**==================================================------

-----=====================[SMTKittingReleaseLog](创建表、修改表)==================================---
IF NOT EXISTS (SELECT * FROM dbo.sysobjects WHERE [name] = N'SMTKittingReleaseLog' AND xtype = N'U')
BEGIN
    CREATE TABLE [dbo].[SMTKittingReleaseLog]
    (
        [SMTKittingReleaseLogId] BIGINT NOT NULL IDENTITY(1, 1) CONSTRAINT [PK_SMTKittingReleaseLog] PRIMARY KEY,
        [MOId] CHAR(12) NOT NULL DEFAULT '',
        [MachineNumber] NVARCHAR(50) NOT NULL DEFAULT '',
        [Side] NVARCHAR(10) NOT NULL DEFAULT '',
        [SMTMountId] CHAR(12) NOT NULL DEFAULT '',
        [ShiftDate] DATE NULL DEFAULT NULL,
        [ShiftCode] VARCHAR(4) NOT NULL DEFAULT '',
        [RoundNo] INT NOT NULL DEFAULT 0,
        [ConfirmSource] VARCHAR(10) NOT NULL DEFAULT '',
        [ConfirmOperator] NVARCHAR(50) NOT NULL DEFAULT '',
        [ConfirmTime] DATETIME NOT NULL DEFAULT GETDATE(),
        [ResultStatus] INT NOT NULL DEFAULT 0,
        [StatusBeforeReset] INT NOT NULL DEFAULT 0,
        [ClosureStatus] INT NOT NULL DEFAULT 0,
        [SlotTotal] INT NOT NULL DEFAULT 0,
        [SlotOK] INT NOT NULL DEFAULT 0,
        [SlotMiss] INT NOT NULL DEFAULT 0,
        [SlotMismatch] INT NOT NULL DEFAULT 0,
        [SlotReplace] INT NOT NULL DEFAULT 0,
        [SlotDataIssue] INT NOT NULL DEFAULT 0,
        [AbnormalCount] INT NOT NULL DEFAULT 0,
        [DurationSec] INT NOT NULL DEFAULT 0,
        [Remark] NVARCHAR(200) NOT NULL DEFAULT '',
        [CreateDate] DATETIME NOT NULL DEFAULT GETDATE()
    );
END
ELSE
BEGIN
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseLog', N'U') AND name = N'SMTKittingReleaseLogId')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseLog] ADD [SMTKittingReleaseLogId] BIGINT NOT NULL IDENTITY(1, 1) CONSTRAINT [PK_SMTKittingReleaseLog] PRIMARY KEY;
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseLog', N'U') AND name = N'MOId')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseLog] ADD [MOId] CHAR(12) NOT NULL DEFAULT '';
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseLog', N'U') AND name = N'MachineNumber')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseLog] ADD [MachineNumber] NVARCHAR(50) NOT NULL DEFAULT '';
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseLog', N'U') AND name = N'Side')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseLog] ADD [Side] NVARCHAR(10) NOT NULL DEFAULT '';
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseLog', N'U') AND name = N'SMTMountId')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseLog] ADD [SMTMountId] CHAR(12) NOT NULL DEFAULT '';
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseLog', N'U') AND name = N'ShiftDate')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseLog] ADD [ShiftDate] DATE NULL DEFAULT NULL;
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseLog', N'U') AND name = N'ShiftCode')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseLog] ADD [ShiftCode] VARCHAR(4) NOT NULL DEFAULT '';
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseLog', N'U') AND name = N'RoundNo')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseLog] ADD [RoundNo] INT NOT NULL DEFAULT 0;
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseLog', N'U') AND name = N'ConfirmSource')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseLog] ADD [ConfirmSource] VARCHAR(10) NOT NULL DEFAULT '';
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseLog', N'U') AND name = N'ConfirmOperator')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseLog] ADD [ConfirmOperator] NVARCHAR(50) NOT NULL DEFAULT '';
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseLog', N'U') AND name = N'ConfirmTime')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseLog] ADD [ConfirmTime] DATETIME NOT NULL DEFAULT GETDATE();
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseLog', N'U') AND name = N'ResultStatus')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseLog] ADD [ResultStatus] INT NOT NULL DEFAULT 0;
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseLog', N'U') AND name = N'StatusBeforeReset')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseLog] ADD [StatusBeforeReset] INT NOT NULL DEFAULT 0;
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseLog', N'U') AND name = N'ClosureStatus')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseLog] ADD [ClosureStatus] INT NOT NULL DEFAULT 0;
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseLog', N'U') AND name = N'SlotTotal')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseLog] ADD [SlotTotal] INT NOT NULL DEFAULT 0;
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseLog', N'U') AND name = N'SlotOK')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseLog] ADD [SlotOK] INT NOT NULL DEFAULT 0;
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseLog', N'U') AND name = N'SlotMiss')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseLog] ADD [SlotMiss] INT NOT NULL DEFAULT 0;
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseLog', N'U') AND name = N'SlotMismatch')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseLog] ADD [SlotMismatch] INT NOT NULL DEFAULT 0;
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseLog', N'U') AND name = N'SlotReplace')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseLog] ADD [SlotReplace] INT NOT NULL DEFAULT 0;
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseLog', N'U') AND name = N'SlotDataIssue')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseLog] ADD [SlotDataIssue] INT NOT NULL DEFAULT 0;
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseLog', N'U') AND name = N'AbnormalCount')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseLog] ADD [AbnormalCount] INT NOT NULL DEFAULT 0;
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseLog', N'U') AND name = N'DurationSec')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseLog] ADD [DurationSec] INT NOT NULL DEFAULT 0;
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseLog', N'U') AND name = N'Remark')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseLog] ADD [Remark] NVARCHAR(200) NOT NULL DEFAULT '';
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseLog', N'U') AND name = N'CreateDate')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseLog] ADD [CreateDate] DATETIME NOT NULL DEFAULT GETDATE();
    END
END
GO

-- 索引 IX_SMTKittingLog_Key
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_SMTKittingLog_Key' AND object_id = OBJECT_ID(N'dbo.SMTKittingReleaseLog'))
BEGIN
    CREATE INDEX [IX_SMTKittingLog_Key]
        ON [dbo].[SMTKittingReleaseLog] ([MOId], [MachineNumber], [Side], [ConfirmTime] DESC);
END
GO

-- 索引 IX_SMTKittingLog_Time
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_SMTKittingLog_Time' AND object_id = OBJECT_ID(N'dbo.SMTKittingReleaseLog'))
BEGIN
    CREATE INDEX [IX_SMTKittingLog_Time]
        ON [dbo].[SMTKittingReleaseLog] ([ShiftDate], [ShiftCode], [ConfirmTime] DESC);
END
GO

-- 索引 IX_SMTKittingLog_OpenNG
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_SMTKittingLog_OpenNG' AND object_id = OBJECT_ID(N'dbo.SMTKittingReleaseLog'))
BEGIN
    CREATE INDEX [IX_SMTKittingLog_OpenNG]
        ON [dbo].[SMTKittingReleaseLog] ([ClosureStatus], [ConfirmTime] DESC)
        WHERE [ClosureStatus] = 1;
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseLog')
      AND minor_id = 0
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'SMT 套料检查核对流水：每次确认事件一行，只增不改，是核对报表的唯一数据源',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseLog';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseLog')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseLog'), N'SMTKittingReleaseLogId', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'主键',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseLog',
        @level2type = N'COLUMN', @level2name = N'SMTKittingReleaseLogId';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseLog')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseLog'), N'MOId', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'工单ID',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseLog',
        @level2type = N'COLUMN', @level2name = N'MOId';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseLog')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseLog'), N'MachineNumber', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'机台号',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseLog',
        @level2type = N'COLUMN', @level2name = N'MachineNumber';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseLog')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseLog'), N'Side', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'面别（A/B）',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseLog',
        @level2type = N'COLUMN', @level2name = N'Side';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseLog')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseLog'), N'SMTMountId', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'本次使用的料站表（贴片表）ID',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseLog',
        @level2type = N'COLUMN', @level2name = N'SMTMountId';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseLog')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseLog'), N'ShiftDate', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'归属班次日期',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseLog',
        @level2type = N'COLUMN', @level2name = N'ShiftDate';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseLog')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseLog'), N'ShiftCode', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'班别（D=白班 07:30-18:30，N=夜班）',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseLog',
        @level2type = N'COLUMN', @level2name = N'ShiftCode';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseLog')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseLog'), N'RoundNo', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'该班次内该机台+面别的第几轮核对',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseLog',
        @level2type = N'COLUMN', @level2name = N'RoundNo';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseLog')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseLog'), N'ConfirmSource', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'确认来源（EMP=品质人工，SYS_RESET=班次重置，ENG=工程放行）',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseLog',
        @level2type = N'COLUMN', @level2name = N'ConfirmSource';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseLog')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseLog'), N'ConfirmOperator', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'确认人工号（取 PDA 页面参数；系统来源固定写 SYSTEM）',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseLog',
        @level2type = N'COLUMN', @level2name = N'ConfirmOperator';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseLog')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseLog'), N'ConfirmTime', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'确认时刻',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseLog',
        @level2type = N'COLUMN', @level2name = N'ConfirmTime';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseLog')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseLog'), N'ResultStatus', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'核对结论（1=NG，2=OK，0=班次重置放行）',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseLog',
        @level2type = N'COLUMN', @level2name = N'ResultStatus';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseLog')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseLog'), N'StatusBeforeReset', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'重置前的状态（仅 SYS_RESET 行填：1=重置时仍为NG，2=重置时为OK，0=无状态）',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseLog',
        @level2type = N'COLUMN', @level2name = N'StatusBeforeReset';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseLog')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseLog'), N'ClosureStatus', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'NG闭环标记（0=不适用，1=未闭环，2=已闭环）',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseLog',
        @level2type = N'COLUMN', @level2name = N'ClosureStatus';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseLog')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseLog'), N'SlotTotal', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'站位总数',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseLog',
        @level2type = N'COLUMN', @level2name = N'SlotTotal';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseLog')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseLog'), N'SlotOK', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'正常站位数',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseLog',
        @level2type = N'COLUMN', @level2name = N'SlotOK';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseLog')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseLog'), N'SlotMiss', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'未扫描站位数',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseLog',
        @level2type = N'COLUMN', @level2name = N'SlotMiss';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseLog')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseLog'), N'SlotMismatch', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'料号不符站位数',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseLog',
        @level2type = N'COLUMN', @level2name = N'SlotMismatch';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseLog')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseLog'), N'SlotReplace', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'替代料待确认站位数',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseLog',
        @level2type = N'COLUMN', @level2name = N'SlotReplace';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseLog')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseLog'), N'SlotDataIssue', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'上料记录缺机台或面别的站位数（不计入异常）',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseLog',
        @level2type = N'COLUMN', @level2name = N'SlotDataIssue';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseLog')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseLog'), N'AbnormalCount', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'异常站位数（未扫 + 料号不符 + 替代料）',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseLog',
        @level2type = N'COLUMN', @level2name = N'AbnormalCount';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseLog')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseLog'), N'DurationSec', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'本轮核对耗时（秒）',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseLog',
        @level2type = N'COLUMN', @level2name = N'DurationSec';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseLog')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseLog'), N'Remark', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'备注（如：班次重置）',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseLog',
        @level2type = N'COLUMN', @level2name = N'Remark';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseLog')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseLog'), N'CreateDate', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'创建时间',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseLog',
        @level2type = N'COLUMN', @level2name = N'CreateDate';
END
GO
