--**==================================================------
--**注意：执行脚本后会修改表结构，请确认执行
--**==================================================------
--**==================================================------
--
-- 需求：老化柜负载维保统计（ACLWB / AgingCabinetLoadMaintStats）
-- 库：基板 MES（OrBitXIZC）
--
-- 用途：老化柜负载的维修/报废/更换流水，报表按它统计次数与明细。
--
-- 表类型：日志表（只追加，按 CreateDate 审计）
--       → BIGINT IDENTITY 主键，不建 {表名}_PK 序列，不登记 SysObject 元对象
--
-- 依赖（本功能不建，属老化柜功能）：
--   dbo.AssetDetail    资产明细（AssetDetailId / AssetNum / Descriptionx / TypeName）
--   dbo.AgingCabinetLoad 老化柜负载（LoadCode / LoadSeq / AssetDetailId）
--   dbo.PersonInfo     人员（PersonNumber / PersonName）
--
-- 幂等：表不存在则建，已存在则按列补，注释缺哪列补哪列。
--

-----=====================[AgingCabinetLoadMaintLog](创建表、修改表)==================================---
IF NOT EXISTS (SELECT * FROM dbo.sysobjects WHERE [name] = N'AgingCabinetLoadMaintLog' AND xtype = N'U')
BEGIN
    CREATE TABLE [dbo].[AgingCabinetLoadMaintLog]
    (
        [AgingCabinetLoadMaintLogId] BIGINT NOT NULL IDENTITY(1, 1) CONSTRAINT [PK_AgingCabinetLoadMaintLog] PRIMARY KEY,
        [AssetDetailId] CHAR(12) NOT NULL DEFAULT '',
        [LoadCode] NVARCHAR(80) NOT NULL DEFAULT '',
        [OpType] NVARCHAR(20) NOT NULL DEFAULT '',
        [ScrapReason] NVARCHAR(500) NOT NULL DEFAULT '',
        [Operator] NVARCHAR(30) NOT NULL DEFAULT '',
        [OrBitUserId] CHAR(12) NOT NULL DEFAULT '',
        [CreateDate] DATETIME NOT NULL DEFAULT GETDATE()
    );
END
ELSE
BEGIN
    IF NOT EXISTS (
        SELECT * FROM dbo.syscolumns
        WHERE id = OBJECT_ID(N'dbo.AgingCabinetLoadMaintLog', N'U') AND name = N'AssetDetailId'
    )
    BEGIN
        ALTER TABLE [dbo].[AgingCabinetLoadMaintLog] ADD [AssetDetailId] CHAR(12) NOT NULL DEFAULT '';
    END

    IF NOT EXISTS (
        SELECT * FROM dbo.syscolumns
        WHERE id = OBJECT_ID(N'dbo.AgingCabinetLoadMaintLog', N'U') AND name = N'LoadCode'
    )
    BEGIN
        ALTER TABLE [dbo].[AgingCabinetLoadMaintLog] ADD [LoadCode] NVARCHAR(80) NOT NULL DEFAULT '';
    END

    IF NOT EXISTS (
        SELECT * FROM dbo.syscolumns
        WHERE id = OBJECT_ID(N'dbo.AgingCabinetLoadMaintLog', N'U') AND name = N'OpType'
    )
    BEGIN
        ALTER TABLE [dbo].[AgingCabinetLoadMaintLog] ADD [OpType] NVARCHAR(20) NOT NULL DEFAULT '';
    END

    IF NOT EXISTS (
        SELECT * FROM dbo.syscolumns
        WHERE id = OBJECT_ID(N'dbo.AgingCabinetLoadMaintLog', N'U') AND name = N'ScrapReason'
    )
    BEGIN
        ALTER TABLE [dbo].[AgingCabinetLoadMaintLog] ADD [ScrapReason] NVARCHAR(500) NOT NULL DEFAULT '';
    END

    IF NOT EXISTS (
        SELECT * FROM dbo.syscolumns
        WHERE id = OBJECT_ID(N'dbo.AgingCabinetLoadMaintLog', N'U') AND name = N'Operator'
    )
    BEGIN
        ALTER TABLE [dbo].[AgingCabinetLoadMaintLog] ADD [Operator] NVARCHAR(30) NOT NULL DEFAULT '';
    END

    IF NOT EXISTS (
        SELECT * FROM dbo.syscolumns
        WHERE id = OBJECT_ID(N'dbo.AgingCabinetLoadMaintLog', N'U') AND name = N'OrBitUserId'
    )
    BEGIN
        ALTER TABLE [dbo].[AgingCabinetLoadMaintLog] ADD [OrBitUserId] CHAR(12) NOT NULL DEFAULT '';
    END

    IF NOT EXISTS (
        SELECT * FROM dbo.syscolumns
        WHERE id = OBJECT_ID(N'dbo.AgingCabinetLoadMaintLog', N'U') AND name = N'CreateDate'
    )
    BEGIN
        ALTER TABLE [dbo].[AgingCabinetLoadMaintLog] ADD [CreateDate] DATETIME NOT NULL DEFAULT GETDATE();
    END
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.AgingCabinetLoadMaintLog')
      AND minor_id = 0
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'老化柜负载维保流水（维修/报废/更换）',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'AgingCabinetLoadMaintLog';
END
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.AgingCabinetLoadMaintLog')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.AgingCabinetLoadMaintLog'), N'AgingCabinetLoadMaintLogId', 'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'主键（自增）',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'AgingCabinetLoadMaintLog',
        @level2type = N'COLUMN', @level2name = N'AgingCabinetLoadMaintLogId';
END
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.AgingCabinetLoadMaintLog')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.AgingCabinetLoadMaintLog'), N'AssetDetailId', 'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'老化柜资产明细Id',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'AgingCabinetLoadMaintLog',
        @level2type = N'COLUMN', @level2name = N'AssetDetailId';
END
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.AgingCabinetLoadMaintLog')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.AgingCabinetLoadMaintLog'), N'LoadCode', 'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'负载编码',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'AgingCabinetLoadMaintLog',
        @level2type = N'COLUMN', @level2name = N'LoadCode';
END
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.AgingCabinetLoadMaintLog')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.AgingCabinetLoadMaintLog'), N'OpType', 'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'操作类型（维修/报废/更换）',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'AgingCabinetLoadMaintLog',
        @level2type = N'COLUMN', @level2name = N'OpType';
END
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.AgingCabinetLoadMaintLog')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.AgingCabinetLoadMaintLog'), N'ScrapReason', 'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'报废原因',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'AgingCabinetLoadMaintLog',
        @level2type = N'COLUMN', @level2name = N'ScrapReason';
END
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.AgingCabinetLoadMaintLog')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.AgingCabinetLoadMaintLog'), N'Operator', 'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'操作员工号',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'AgingCabinetLoadMaintLog',
        @level2type = N'COLUMN', @level2name = N'Operator';
END
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.AgingCabinetLoadMaintLog')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.AgingCabinetLoadMaintLog'), N'OrBitUserId', 'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'OrBit 用户Id',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'AgingCabinetLoadMaintLog',
        @level2type = N'COLUMN', @level2name = N'OrBitUserId';
END
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.AgingCabinetLoadMaintLog')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.AgingCabinetLoadMaintLog'), N'CreateDate', 'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'记录创建时间',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'AgingCabinetLoadMaintLog',
        @level2type = N'COLUMN', @level2name = N'CreateDate';
END
GO

/* 查询索引：按资产明细 + 时间过滤（报表按 CreateDate 区间 + AssetDetailId 关联） */
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_AgingCabinetLoadMaintLog_AssetDetailId_CreateDate'
                                    AND object_id = OBJECT_ID(N'dbo.AgingCabinetLoadMaintLog'))
BEGIN
    CREATE INDEX [IX_AgingCabinetLoadMaintLog_AssetDetailId_CreateDate]
        ON [dbo].[AgingCabinetLoadMaintLog] ([AssetDetailId], [CreateDate]);
END
GO
