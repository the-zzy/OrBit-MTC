--**==================================================------
--****************************************************------
--**注意：执行脚本后会修改表结构，请确认执行
--****************************************************------
--**==================================================------
-- 表：SMTKittingRelease（SMT 套料检查放行状态）
-- 用途：记录每个「工单 + 机台 + 面别」当前的套料核对结论（NG / OK）
-- 环境：基板 MES（jiban-mes-prod / jiban-mes-test）
--**==================================================------

-----=====================[SMTKittingRelease](创建表、修改表)==================================---
IF NOT EXISTS (SELECT * FROM dbo.sysobjects WHERE [name] = N'SMTKittingRelease' AND xtype = N'U')
BEGIN
    CREATE TABLE [dbo].[SMTKittingRelease]
    (
        [SMTKittingReleaseId] CHAR(12) NOT NULL CONSTRAINT [PK_SMTKittingRelease] PRIMARY KEY,
        [MOId] CHAR(12) NOT NULL DEFAULT '',
        [MachineNumber] NVARCHAR(50) NOT NULL DEFAULT '',
        [Side] NVARCHAR(10) NOT NULL DEFAULT '',
        [SMTMountId] CHAR(12) NOT NULL DEFAULT '',
        [ReleaseStatus] INT NOT NULL DEFAULT 0,
        [AbnormalCount] INT NOT NULL DEFAULT 0,
        [ScanOperator] NVARCHAR(50) NOT NULL DEFAULT '',
        [ScanTime] DATETIME NOT NULL DEFAULT GETDATE(),
        [OKTime] DATETIME NULL DEFAULT NULL,
        [OKOperator] NVARCHAR(50) NOT NULL DEFAULT '',
        [IsCancel] BIT NOT NULL DEFAULT 0,
        [CreateDate] DATETIME NOT NULL DEFAULT GETDATE(),
        [ModifyDate] DATETIME NOT NULL DEFAULT GETDATE()
    );
END
ELSE
BEGIN
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingRelease', N'U') AND name = N'SMTKittingReleaseId')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingRelease] ADD [SMTKittingReleaseId] CHAR(12) NOT NULL;
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingRelease', N'U') AND name = N'MOId')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingRelease] ADD [MOId] CHAR(12) NOT NULL DEFAULT '';
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingRelease', N'U') AND name = N'MachineNumber')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingRelease] ADD [MachineNumber] NVARCHAR(50) NOT NULL DEFAULT '';
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingRelease', N'U') AND name = N'Side')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingRelease] ADD [Side] NVARCHAR(10) NOT NULL DEFAULT '';
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingRelease', N'U') AND name = N'SMTMountId')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingRelease] ADD [SMTMountId] CHAR(12) NOT NULL DEFAULT '';
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingRelease', N'U') AND name = N'ReleaseStatus')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingRelease] ADD [ReleaseStatus] INT NOT NULL DEFAULT 0;
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingRelease', N'U') AND name = N'AbnormalCount')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingRelease] ADD [AbnormalCount] INT NOT NULL DEFAULT 0;
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingRelease', N'U') AND name = N'ScanOperator')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingRelease] ADD [ScanOperator] NVARCHAR(50) NOT NULL DEFAULT '';
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingRelease', N'U') AND name = N'ScanTime')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingRelease] ADD [ScanTime] DATETIME NOT NULL DEFAULT GETDATE();
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingRelease', N'U') AND name = N'OKTime')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingRelease] ADD [OKTime] DATETIME NULL DEFAULT NULL;
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingRelease', N'U') AND name = N'OKOperator')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingRelease] ADD [OKOperator] NVARCHAR(50) NOT NULL DEFAULT '';
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingRelease', N'U') AND name = N'IsCancel')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingRelease] ADD [IsCancel] BIT NOT NULL DEFAULT 0;
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingRelease', N'U') AND name = N'CreateDate')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingRelease] ADD [CreateDate] DATETIME NOT NULL DEFAULT GETDATE();
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingRelease', N'U') AND name = N'ModifyDate')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingRelease] ADD [ModifyDate] DATETIME NOT NULL DEFAULT GETDATE();
    END
END
GO

-- 业务表：主键取号序列
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE name = N'SMTKittingRelease_PK' AND schema_id = SCHEMA_ID(N'dbo'))
BEGIN
    CREATE SEQUENCE [dbo].[SMTKittingRelease_PK]
        AS BIGINT
        START WITH 1
        INCREMENT BY 1
        NO CYCLE;
END
GO

-- 唯一索引：一个「工单 + 机台 + 面别」只能有一条有效状态
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_SMTKittingRelease' AND object_id = OBJECT_ID(N'dbo.SMTKittingRelease'))
BEGIN
    CREATE UNIQUE INDEX [UX_SMTKittingRelease]
        ON [dbo].[SMTKittingRelease] ([MOId], [MachineNumber], [Side])
        WHERE [IsCancel] = 0;
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingRelease')
      AND minor_id = 0
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'SMT 套料检查放行状态：记录每个工单+机台+面别当前的套料核对结论（1=NG 未通过，2=OK 已放行）',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingRelease';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingRelease')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingRelease'), N'SMTKittingReleaseId', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'主键',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingRelease',
        @level2type = N'COLUMN', @level2name = N'SMTKittingReleaseId';
END
GO
IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingRelease')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingRelease'), N'MOId', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'工单ID',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingRelease',
        @level2type = N'COLUMN', @level2name = N'MOId';
END
GO
IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingRelease')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingRelease'), N'MachineNumber', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'机台号（大写去空格后存储）',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingRelease',
        @level2type = N'COLUMN', @level2name = N'MachineNumber';
END
GO
IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingRelease')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingRelease'), N'Side', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'面别（A/B）',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingRelease',
        @level2type = N'COLUMN', @level2name = N'Side';
END
GO
IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingRelease')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingRelease'), N'SMTMountId', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'核对时使用的料站表（贴片表）ID',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingRelease',
        @level2type = N'COLUMN', @level2name = N'SMTMountId';
END
GO
IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingRelease')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingRelease'), N'ReleaseStatus', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'放行状态（1=NG 未通过，仅允许处理异常站位；2=OK 已通过，全部放行；无记录=未纳管）',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingRelease',
        @level2type = N'COLUMN', @level2name = N'ReleaseStatus';
END
GO
IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingRelease')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingRelease'), N'AbnormalCount', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'异常站位数（未扫 + 料号不符 + 替代料待确认）',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingRelease',
        @level2type = N'COLUMN', @level2name = N'AbnormalCount';
END
GO
IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingRelease')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingRelease'), N'ScanOperator', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'扫描人工号（取 PDA 页面参数）',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingRelease',
        @level2type = N'COLUMN', @level2name = N'ScanOperator';
END
GO
IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingRelease')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingRelease'), N'ScanTime', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'扫描时间',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingRelease',
        @level2type = N'COLUMN', @level2name = N'ScanTime';
END
GO
IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingRelease')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingRelease'), N'OKTime', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'点 OK 通过时间（未通过时为空）',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingRelease',
        @level2type = N'COLUMN', @level2name = N'OKTime';
END
GO
IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingRelease')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingRelease'), N'OKOperator', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'点 OK 工号（取 PDA 页面参数）',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingRelease',
        @level2type = N'COLUMN', @level2name = N'OKOperator';
END
GO
IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingRelease')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingRelease'), N'IsCancel', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'作废标记（班次重置时旧行置 1）',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingRelease',
        @level2type = N'COLUMN', @level2name = N'IsCancel';
END
GO
IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingRelease')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingRelease'), N'CreateDate', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'创建时间',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingRelease',
        @level2type = N'COLUMN', @level2name = N'CreateDate';
END
GO
IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingRelease')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingRelease'), N'ModifyDate', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'修改时间',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingRelease',
        @level2type = N'COLUMN', @level2name = N'ModifyDate';
END
GO
