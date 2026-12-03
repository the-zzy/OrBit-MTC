-- ============================================================
-- 【已作废 —— 不要执行】
-- 2026-12-03 用户口径改了：组合数量挂在「工具类别组」上（ToolGroupItem.NeedQty），
-- 产品只挂一个类别组（Product.ToolGroupid），不再需要品号级需求表。
-- 改动清单见同目录 change-plan.md。本文件仅作历史记录保留。
-- ============================================================
--**==================================================------
--**注意：执行脚本后会修改表结构，请确认执行
--**==================================================------
-- 需求5：套模、工装数量自动补充及申请
-- 表：机型工装需求（品号下每种工装需要多少套，人工维护）
-- 目标库：基板 MES 正式 jiban-mes-prod
--**==================================================------
--
-----=====================[ProductToolingRequirement](创建表、修改表)==================================---
IF NOT EXISTS (SELECT * FROM dbo.sysobjects WHERE [name] = N'ProductToolingRequirement' AND xtype = N'U')
BEGIN
    CREATE TABLE [dbo].[ProductToolingRequirement]
    (
    [ProductToolingRequirementId] CHAR(12) NOT NULL CONSTRAINT [PK_ProductToolingRequirement] PRIMARY KEY,
    [ProductId] CHAR(12) NOT NULL DEFAULT '',
    [ModelName] NVARCHAR(50) NOT NULL DEFAULT '',
    [ToolTypeId] CHAR(12) NOT NULL DEFAULT '',
    [ToolGroupId] VARCHAR(12) NOT NULL DEFAULT '',
    [NeedQty] INT NOT NULL DEFAULT 1,
    [SafetyQty] INT NOT NULL DEFAULT 0,
    [Remark] NVARCHAR(200) NOT NULL DEFAULT '',
    [CreateUserId] CHAR(12) NOT NULL DEFAULT '',
    [CreateDate] DATETIME NOT NULL DEFAULT GETDATE(),
    [ModifyUserId] CHAR(12) NOT NULL DEFAULT '',
    [ModifyDate] DATETIME NOT NULL DEFAULT GETDATE(),
    [IsCancel] BIT NOT NULL DEFAULT 0
    );
END
ELSE
BEGIN
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.ProductToolingRequirement') AND name = N'ProductId')
        ALTER TABLE [dbo].[ProductToolingRequirement] ADD [ProductId] CHAR(12) NOT NULL CONSTRAINT [DF_ProductToolingRequirement_ProductId] DEFAULT '';
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.ProductToolingRequirement') AND name = N'ModelName')
        ALTER TABLE [dbo].[ProductToolingRequirement] ADD [ModelName] NVARCHAR(50) NOT NULL CONSTRAINT [DF_ProductToolingRequirement_ModelName] DEFAULT '';
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.ProductToolingRequirement') AND name = N'ToolTypeId')
        ALTER TABLE [dbo].[ProductToolingRequirement] ADD [ToolTypeId] CHAR(12) NOT NULL CONSTRAINT [DF_ProductToolingRequirement_ToolTypeId] DEFAULT '';
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.ProductToolingRequirement') AND name = N'ToolGroupId')
        ALTER TABLE [dbo].[ProductToolingRequirement] ADD [ToolGroupId] VARCHAR(12) NOT NULL CONSTRAINT [DF_ProductToolingRequirement_ToolGroupId] DEFAULT '';
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.ProductToolingRequirement') AND name = N'NeedQty')
        ALTER TABLE [dbo].[ProductToolingRequirement] ADD [NeedQty] INT NOT NULL CONSTRAINT [DF_ProductToolingRequirement_NeedQty] DEFAULT 1;
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.ProductToolingRequirement') AND name = N'SafetyQty')
        ALTER TABLE [dbo].[ProductToolingRequirement] ADD [SafetyQty] INT NOT NULL CONSTRAINT [DF_ProductToolingRequirement_SafetyQty] DEFAULT 0;
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.ProductToolingRequirement') AND name = N'Remark')
        ALTER TABLE [dbo].[ProductToolingRequirement] ADD [Remark] NVARCHAR(200) NOT NULL CONSTRAINT [DF_ProductToolingRequirement_Remark] DEFAULT '';
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.ProductToolingRequirement') AND name = N'CreateUserId')
        ALTER TABLE [dbo].[ProductToolingRequirement] ADD [CreateUserId] CHAR(12) NOT NULL CONSTRAINT [DF_ProductToolingRequirement_CreateUserId] DEFAULT '';
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.ProductToolingRequirement') AND name = N'CreateDate')
        ALTER TABLE [dbo].[ProductToolingRequirement] ADD [CreateDate] DATETIME NOT NULL CONSTRAINT [DF_ProductToolingRequirement_CreateDate] DEFAULT GETDATE();
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.ProductToolingRequirement') AND name = N'ModifyUserId')
        ALTER TABLE [dbo].[ProductToolingRequirement] ADD [ModifyUserId] CHAR(12) NOT NULL CONSTRAINT [DF_ProductToolingRequirement_ModifyUserId] DEFAULT '';
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.ProductToolingRequirement') AND name = N'ModifyDate')
        ALTER TABLE [dbo].[ProductToolingRequirement] ADD [ModifyDate] DATETIME NOT NULL CONSTRAINT [DF_ProductToolingRequirement_ModifyDate] DEFAULT GETDATE();
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.ProductToolingRequirement') AND name = N'IsCancel')
        ALTER TABLE [dbo].[ProductToolingRequirement] ADD [IsCancel] BIT NOT NULL CONSTRAINT [DF_ProductToolingRequirement_IsCancel] DEFAULT 0;
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE name = N'ProductToolingRequirement_PK' AND schema_id = SCHEMA_ID(N'dbo'))
BEGIN
    CREATE SEQUENCE [dbo].[ProductToolingRequirement_PK]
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
      AND major_id = OBJECT_ID(N'dbo.ProductToolingRequirement')
      AND minor_id = 0
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'机型工装需求：维护某个品号下每种工装需要多少套',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'ProductToolingRequirement';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.ProductToolingRequirement') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.ProductToolingRequirement'), N'ProductToolingRequirementId', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'机型工装需求主键', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'ProductToolingRequirement', @level2type = N'COLUMN', @level2name = N'ProductToolingRequirementId';
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.ProductToolingRequirement') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.ProductToolingRequirement'), N'ProductId', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'品号，关联 Product.ProductId', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'ProductToolingRequirement', @level2type = N'COLUMN', @level2name = N'ProductId';
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.ProductToolingRequirement') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.ProductToolingRequirement'), N'ModelName', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'机型/品号文本', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'ProductToolingRequirement', @level2type = N'COLUMN', @level2name = N'ModelName';
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.ProductToolingRequirement') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.ProductToolingRequirement'), N'ToolTypeId', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'工具类型，关联 ToolManage.ToolTypeId', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'ProductToolingRequirement', @level2type = N'COLUMN', @level2name = N'ToolTypeId';
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.ProductToolingRequirement') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.ProductToolingRequirement'), N'ToolGroupId', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'工具类别（方案组），关联 ToolGroup.ToolGroupId', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'ProductToolingRequirement', @level2type = N'COLUMN', @level2name = N'ToolGroupId';
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.ProductToolingRequirement') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.ProductToolingRequirement'), N'NeedQty', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'需求套数（该品号该类工装需要几套）', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'ProductToolingRequirement', @level2type = N'COLUMN', @level2name = N'NeedQty';
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.ProductToolingRequirement') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.ProductToolingRequirement'), N'SafetyQty', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'安全库存（一期默认0，不启用）', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'ProductToolingRequirement', @level2type = N'COLUMN', @level2name = N'SafetyQty';
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.ProductToolingRequirement') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.ProductToolingRequirement'), N'Remark', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'备注', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'ProductToolingRequirement', @level2type = N'COLUMN', @level2name = N'Remark';
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.ProductToolingRequirement') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.ProductToolingRequirement'), N'CreateUserId', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'创建人', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'ProductToolingRequirement', @level2type = N'COLUMN', @level2name = N'CreateUserId';
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.ProductToolingRequirement') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.ProductToolingRequirement'), N'CreateDate', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'创建时间', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'ProductToolingRequirement', @level2type = N'COLUMN', @level2name = N'CreateDate';
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.ProductToolingRequirement') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.ProductToolingRequirement'), N'ModifyUserId', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'修改人', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'ProductToolingRequirement', @level2type = N'COLUMN', @level2name = N'ModifyUserId';
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.ProductToolingRequirement') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.ProductToolingRequirement'), N'ModifyDate', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'修改时间', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'ProductToolingRequirement', @level2type = N'COLUMN', @level2name = N'ModifyDate';
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.ProductToolingRequirement') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.ProductToolingRequirement'), N'IsCancel', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'是否作废', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'ProductToolingRequirement', @level2type = N'COLUMN', @level2name = N'IsCancel';
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_ProductToolingRequirement_Product' AND object_id = OBJECT_ID(N'dbo.ProductToolingRequirement'))
    CREATE INDEX [IX_ProductToolingRequirement_Product] ON [dbo].[ProductToolingRequirement] ([ProductId], [ToolTypeId]);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_ProductToolingRequirement_ToolType' AND object_id = OBJECT_ID(N'dbo.ProductToolingRequirement'))
    CREATE INDEX [IX_ProductToolingRequirement_ToolType] ON [dbo].[ProductToolingRequirement] ([ToolTypeId]);
GO
