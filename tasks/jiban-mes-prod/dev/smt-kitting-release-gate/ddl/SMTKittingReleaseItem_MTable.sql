--**==================================================------
--**注意：执行脚本后会修改表结构，请确认执行
--****************************************************------
--**==================================================------
-- 表：SMTKittingReleaseItem
-- 用途：SMT 套料检查异常站位明细：记录每次核对发现的异常站位，是上料门禁的白名单依据
-- 环境：基板 MES（jiban-mes-prod / jiban-mes-test）
--**==================================================------

-----=====================[SMTKittingReleaseItem](创建表、修改表)==================================---
IF NOT EXISTS (SELECT * FROM dbo.sysobjects WHERE [name] = N'SMTKittingReleaseItem' AND xtype = N'U')
BEGIN
    CREATE TABLE [dbo].[SMTKittingReleaseItem]
    (
        [SMTKittingReleaseItemId] CHAR(12) NOT NULL CONSTRAINT [PK_SMTKittingReleaseItem] PRIMARY KEY,
        [SMTKittingReleaseId] CHAR(12) NOT NULL DEFAULT '',
        [SLotNO] NVARCHAR(50) NOT NULL DEFAULT '',
        [LineSequence] INT NOT NULL DEFAULT 0,
        [BOMProductId] CHAR(12) NOT NULL DEFAULT '',
        [LotProductId] CHAR(12) NOT NULL DEFAULT '',
        [LotSN] NVARCHAR(100) NOT NULL DEFAULT '',
        [AbnormalType] INT NOT NULL DEFAULT 0,
        [IsProcessed] BIT NOT NULL DEFAULT 0,
        [ProcessTime] DATETIME NULL DEFAULT NULL,
        [ProcessOperator] NVARCHAR(50) NOT NULL DEFAULT '',
        [IsCancel] BIT NOT NULL DEFAULT 0,
        [CreateDate] DATETIME NOT NULL DEFAULT GETDATE(),
        [ModifyDate] DATETIME NOT NULL DEFAULT GETDATE()
    );
END
ELSE
BEGIN
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseItem', N'U') AND name = N'SMTKittingReleaseItemId')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseItem] ADD [SMTKittingReleaseItemId] CHAR(12) NOT NULL CONSTRAINT [PK_SMTKittingReleaseItem] PRIMARY KEY;
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseItem', N'U') AND name = N'SMTKittingReleaseId')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseItem] ADD [SMTKittingReleaseId] CHAR(12) NOT NULL DEFAULT '';
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseItem', N'U') AND name = N'SLotNO')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseItem] ADD [SLotNO] NVARCHAR(50) NOT NULL DEFAULT '';
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseItem', N'U') AND name = N'LineSequence')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseItem] ADD [LineSequence] INT NOT NULL DEFAULT 0;
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseItem', N'U') AND name = N'BOMProductId')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseItem] ADD [BOMProductId] CHAR(12) NOT NULL DEFAULT '';
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseItem', N'U') AND name = N'LotProductId')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseItem] ADD [LotProductId] CHAR(12) NOT NULL DEFAULT '';
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseItem', N'U') AND name = N'LotSN')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseItem] ADD [LotSN] NVARCHAR(100) NOT NULL DEFAULT '';
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseItem', N'U') AND name = N'AbnormalType')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseItem] ADD [AbnormalType] INT NOT NULL DEFAULT 0;
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseItem', N'U') AND name = N'IsProcessed')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseItem] ADD [IsProcessed] BIT NOT NULL DEFAULT 0;
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseItem', N'U') AND name = N'ProcessTime')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseItem] ADD [ProcessTime] DATETIME NULL DEFAULT NULL;
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseItem', N'U') AND name = N'ProcessOperator')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseItem] ADD [ProcessOperator] NVARCHAR(50) NOT NULL DEFAULT '';
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseItem', N'U') AND name = N'IsCancel')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseItem] ADD [IsCancel] BIT NOT NULL DEFAULT 0;
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseItem', N'U') AND name = N'CreateDate')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseItem] ADD [CreateDate] DATETIME NOT NULL DEFAULT GETDATE();
    END
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.SMTKittingReleaseItem', N'U') AND name = N'ModifyDate')
    BEGIN
        ALTER TABLE [dbo].[SMTKittingReleaseItem] ADD [ModifyDate] DATETIME NOT NULL DEFAULT GETDATE();
    END
END
GO

-- 业务表：主键取号序列
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE name = N'SMTKittingReleaseItem_PK' AND schema_id = SCHEMA_ID(N'dbo'))
BEGIN
    CREATE SEQUENCE [dbo].[SMTKittingReleaseItem_PK]
        AS BIGINT
        START WITH 1
        INCREMENT BY 1
        NO CYCLE;
END
GO

-- 索引 IX_SMTKittingReleaseItem_Release
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_SMTKittingReleaseItem_Release' AND object_id = OBJECT_ID(N'dbo.SMTKittingReleaseItem'))
BEGIN
    CREATE INDEX [IX_SMTKittingReleaseItem_Release]
        ON [dbo].[SMTKittingReleaseItem] ([SMTKittingReleaseId], [SLotNO]);
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseItem')
      AND minor_id = 0
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'SMT 套料检查异常站位明细：记录每次核对发现的异常站位，是上料门禁的白名单依据',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseItem';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseItem')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseItem'), N'SMTKittingReleaseItemId', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'主键',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseItem',
        @level2type = N'COLUMN', @level2name = N'SMTKittingReleaseItemId';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseItem')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseItem'), N'SMTKittingReleaseId', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'关联放行状态ID',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseItem',
        @level2type = N'COLUMN', @level2name = N'SMTKittingReleaseId';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseItem')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseItem'), N'SLotNO', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'站位号',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseItem',
        @level2type = N'COLUMN', @level2name = N'SLotNO';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseItem')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseItem'), N'LineSequence', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'料站表中的站位顺序',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseItem',
        @level2type = N'COLUMN', @level2name = N'LineSequence';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseItem')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseItem'), N'BOMProductId', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'应扫料号',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseItem',
        @level2type = N'COLUMN', @level2name = N'BOMProductId';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseItem')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseItem'), N'LotProductId', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'实扫料号（未扫描时为空）',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseItem',
        @level2type = N'COLUMN', @level2name = N'LotProductId';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseItem')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseItem'), N'LotSN', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'实物批号',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseItem',
        @level2type = N'COLUMN', @level2name = N'LotSN';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseItem')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseItem'), N'AbnormalType', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'异常类型（1=未扫描 2=料号不符 3=替代料待确认 4=上料记录缺机台或面别）',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseItem',
        @level2type = N'COLUMN', @level2name = N'AbnormalType';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseItem')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseItem'), N'IsProcessed', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'是否已处理',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseItem',
        @level2type = N'COLUMN', @level2name = N'IsProcessed';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseItem')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseItem'), N'ProcessTime', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'处理时间（未处理时为空）',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseItem',
        @level2type = N'COLUMN', @level2name = N'ProcessTime';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseItem')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseItem'), N'ProcessOperator', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'处理人工号',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseItem',
        @level2type = N'COLUMN', @level2name = N'ProcessOperator';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseItem')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseItem'), N'IsCancel', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'作废标记',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseItem',
        @level2type = N'COLUMN', @level2name = N'IsCancel';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseItem')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseItem'), N'CreateDate', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'创建时间',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseItem',
        @level2type = N'COLUMN', @level2name = N'CreateDate';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SMTKittingReleaseItem')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SMTKittingReleaseItem'), N'ModifyDate', N'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'修改时间',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SMTKittingReleaseItem',
        @level2type = N'COLUMN', @level2name = N'ModifyDate';
END
GO
