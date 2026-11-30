--**==================================================------
--****************************************************------
--**注意：执行脚本后会修改表结构，请确认执行
--****************************************************------
--**==================================================------
--
-- 基板正式。配载差异子页的表对象。行不落业务数据，页面取数仍走 KDOrderLoadDiffTreeView。
-- 表对象按钮 Auto Create Metaobject 要求有同名物理表。
--

-----=====================[KDOrderLoadDiff](创建表、修改表)==================================---
IF NOT EXISTS (SELECT * FROM dbo.sysobjects WHERE [name] = N'KDOrderLoadDiff' AND xtype = N'U')
BEGIN
    CREATE TABLE [dbo].[KDOrderLoadDiff]
    (
        [KDOrderLoadDiffId] CHAR(12) NOT NULL CONSTRAINT [PK_KDOrderLoadDiff] PRIMARY KEY,
        [KDOrderInfoId] CHAR(12) NOT NULL DEFAULT '',
        [OrderName] NVARCHAR(100) NOT NULL DEFAULT '',
        [CkdContainer] VARCHAR(30) NOT NULL DEFAULT '',
        [CkdLineQty] DECIMAL(18, 4) NOT NULL DEFAULT 0,
        [CkdPackQty] DECIMAL(18, 4) NOT NULL DEFAULT 0,
        [CkdLoadedQty] DECIMAL(18, 4) NOT NULL DEFAULT 0,
        [CkdDiffQty] DECIMAL(18, 4) NOT NULL DEFAULT 0,
        [CkdFinish] NVARCHAR(10) NOT NULL DEFAULT '',
        [CreateDate] DATETIME NOT NULL DEFAULT GETDATE(),
        [ModifyDate] DATETIME NOT NULL DEFAULT GETDATE(),
        [IsCancel] BIT NOT NULL DEFAULT 0
    );
END
ELSE
BEGIN
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.KDOrderLoadDiff', N'U') AND name = N'KDOrderInfoId')
        ALTER TABLE [dbo].[KDOrderLoadDiff] ADD [KDOrderInfoId] CHAR(12) NOT NULL DEFAULT '';
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.KDOrderLoadDiff', N'U') AND name = N'OrderName')
        ALTER TABLE [dbo].[KDOrderLoadDiff] ADD [OrderName] NVARCHAR(100) NOT NULL DEFAULT '';
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.KDOrderLoadDiff', N'U') AND name = N'CkdContainer')
        ALTER TABLE [dbo].[KDOrderLoadDiff] ADD [CkdContainer] VARCHAR(30) NOT NULL DEFAULT '';
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.KDOrderLoadDiff', N'U') AND name = N'CkdLineQty')
        ALTER TABLE [dbo].[KDOrderLoadDiff] ADD [CkdLineQty] DECIMAL(18, 4) NOT NULL DEFAULT 0;
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.KDOrderLoadDiff', N'U') AND name = N'CkdPackQty')
        ALTER TABLE [dbo].[KDOrderLoadDiff] ADD [CkdPackQty] DECIMAL(18, 4) NOT NULL DEFAULT 0;
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.KDOrderLoadDiff', N'U') AND name = N'CkdLoadedQty')
        ALTER TABLE [dbo].[KDOrderLoadDiff] ADD [CkdLoadedQty] DECIMAL(18, 4) NOT NULL DEFAULT 0;
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.KDOrderLoadDiff', N'U') AND name = N'CkdDiffQty')
        ALTER TABLE [dbo].[KDOrderLoadDiff] ADD [CkdDiffQty] DECIMAL(18, 4) NOT NULL DEFAULT 0;
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.KDOrderLoadDiff', N'U') AND name = N'CkdFinish')
        ALTER TABLE [dbo].[KDOrderLoadDiff] ADD [CkdFinish] NVARCHAR(10) NOT NULL DEFAULT '';
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.KDOrderLoadDiff', N'U') AND name = N'CreateDate')
        ALTER TABLE [dbo].[KDOrderLoadDiff] ADD [CreateDate] DATETIME NOT NULL DEFAULT GETDATE();
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.KDOrderLoadDiff', N'U') AND name = N'ModifyDate')
        ALTER TABLE [dbo].[KDOrderLoadDiff] ADD [ModifyDate] DATETIME NOT NULL DEFAULT GETDATE();
    IF NOT EXISTS (SELECT * FROM dbo.syscolumns WHERE id = OBJECT_ID(N'dbo.KDOrderLoadDiff', N'U') AND name = N'IsCancel')
        ALTER TABLE [dbo].[KDOrderLoadDiff] ADD [IsCancel] BIT NOT NULL DEFAULT 0;
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE name = N'KDOrderLoadDiff_PK' AND schema_id = SCHEMA_ID(N'dbo'))
BEGIN
    CREATE SEQUENCE [dbo].[KDOrderLoadDiff_PK]
        AS BIGINT
        START WITH 1
        INCREMENT BY 1
        NO CYCLE;
END
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties
    WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.KDOrderLoadDiff') AND minor_id = 0
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'配载差异',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'KDOrderLoadDiff';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.KDOrderLoadDiff') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.KDOrderLoadDiff'), N'KDOrderLoadDiffId', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'配载差异', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'KDOrderLoadDiff', @level2type = N'COLUMN', @level2name = N'KDOrderLoadDiffId';
GO
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.KDOrderLoadDiff') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.KDOrderLoadDiff'), N'KDOrderInfoId', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'散件订单', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'KDOrderLoadDiff', @level2type = N'COLUMN', @level2name = N'KDOrderInfoId';
GO
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.KDOrderLoadDiff') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.KDOrderLoadDiff'), N'OrderName', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'订单号', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'KDOrderLoadDiff', @level2type = N'COLUMN', @level2name = N'OrderName';
GO
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.KDOrderLoadDiff') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.KDOrderLoadDiff'), N'CkdContainer', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'货柜', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'KDOrderLoadDiff', @level2type = N'COLUMN', @level2name = N'CkdContainer';
GO
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.KDOrderLoadDiff') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.KDOrderLoadDiff'), N'CkdLineQty', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'本行配载', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'KDOrderLoadDiff', @level2type = N'COLUMN', @level2name = N'CkdLineQty';
GO
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.KDOrderLoadDiff') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.KDOrderLoadDiff'), N'CkdPackQty', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'包装数', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'KDOrderLoadDiff', @level2type = N'COLUMN', @level2name = N'CkdPackQty';
GO
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.KDOrderLoadDiff') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.KDOrderLoadDiff'), N'CkdLoadedQty', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'配载数', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'KDOrderLoadDiff', @level2type = N'COLUMN', @level2name = N'CkdLoadedQty';
GO
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.KDOrderLoadDiff') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.KDOrderLoadDiff'), N'CkdDiffQty', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'差异', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'KDOrderLoadDiff', @level2type = N'COLUMN', @level2name = N'CkdDiffQty';
GO
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.KDOrderLoadDiff') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.KDOrderLoadDiff'), N'CkdFinish', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'完成状态', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'KDOrderLoadDiff', @level2type = N'COLUMN', @level2name = N'CkdFinish';
GO
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.KDOrderLoadDiff') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.KDOrderLoadDiff'), N'CreateDate', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'创建时间', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'KDOrderLoadDiff', @level2type = N'COLUMN', @level2name = N'CreateDate';
GO
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.KDOrderLoadDiff') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.KDOrderLoadDiff'), N'ModifyDate', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'修改时间', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'KDOrderLoadDiff', @level2type = N'COLUMN', @level2name = N'ModifyDate';
GO
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.KDOrderLoadDiff') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.KDOrderLoadDiff'), N'IsCancel', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'作废', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'KDOrderLoadDiff', @level2type = N'COLUMN', @level2name = N'IsCancel';
GO
