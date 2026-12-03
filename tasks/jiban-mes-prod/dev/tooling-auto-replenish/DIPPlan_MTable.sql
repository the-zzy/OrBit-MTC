--**==================================================------
--**注意：执行脚本后会修改表结构，请确认执行
--**==================================================------
-- 需求5：套模、工装数量自动补充及申请
-- 表：DIP 生产计划（PMC「DIP-2车间生产计划表」Excel 导入落库）
-- 目标库：基板 MES 正式 jiban-mes-prod
--**==================================================------
--
-----=====================[DIPPlan](创建表、修改表)==================================---
IF NOT EXISTS (SELECT * FROM dbo.sysobjects WHERE [name] = N'DIPPlan' AND xtype = N'U')
BEGIN
    CREATE TABLE [dbo].[DIPPlan]
    (
    [DIPPlanId] CHAR(12) NOT NULL CONSTRAINT [PK_DIPPlan] PRIMARY KEY,
    [PlanDate] DATE NOT NULL CONSTRAINT [DF_DIPPlan_PlanDate] DEFAULT (CONVERT(date, GETDATE())),
    [WorkcenterId] CHAR(12) NOT NULL DEFAULT '',
    [WorkcenterName] NVARCHAR(50) NOT NULL DEFAULT '',
    [MOName] NVARCHAR(50) NOT NULL DEFAULT '',
    [ProductId] CHAR(12) NOT NULL DEFAULT '',
    [ModelName] NVARCHAR(50) NOT NULL DEFAULT '',
    [PlanQty] DECIMAL(18,4) NOT NULL DEFAULT 0,
    [PlanSource] VARCHAR(50) NOT NULL DEFAULT '',
    [BatchNo] VARCHAR(50) NOT NULL DEFAULT '',
    [CreateUserId] CHAR(12) NOT NULL DEFAULT '',
    [CreateDate] DATETIME NOT NULL DEFAULT GETDATE(),
    [ModifyUserId] CHAR(12) NOT NULL DEFAULT '',
    [ModifyDate] DATETIME NOT NULL DEFAULT GETDATE(),
    [IsCancel] BIT NOT NULL DEFAULT 0
    );
END
ELSE
BEGIN
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.DIPPlan') AND name = N'PlanDate')
        ALTER TABLE [dbo].[DIPPlan] ADD [PlanDate] DATE NOT NULL CONSTRAINT [DF_DIPPlan_PlanDate] DEFAULT (CONVERT(date, GETDATE()));
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.DIPPlan') AND name = N'WorkcenterId')
        ALTER TABLE [dbo].[DIPPlan] ADD [WorkcenterId] CHAR(12) NOT NULL CONSTRAINT [DF_DIPPlan_WorkcenterId] DEFAULT '';
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.DIPPlan') AND name = N'WorkcenterName')
        ALTER TABLE [dbo].[DIPPlan] ADD [WorkcenterName] NVARCHAR(50) NOT NULL CONSTRAINT [DF_DIPPlan_WorkcenterName] DEFAULT '';
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.DIPPlan') AND name = N'MOName')
        ALTER TABLE [dbo].[DIPPlan] ADD [MOName] NVARCHAR(50) NOT NULL CONSTRAINT [DF_DIPPlan_MOName] DEFAULT '';
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.DIPPlan') AND name = N'ProductId')
        ALTER TABLE [dbo].[DIPPlan] ADD [ProductId] CHAR(12) NOT NULL CONSTRAINT [DF_DIPPlan_ProductId] DEFAULT '';
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.DIPPlan') AND name = N'ModelName')
        ALTER TABLE [dbo].[DIPPlan] ADD [ModelName] NVARCHAR(50) NOT NULL CONSTRAINT [DF_DIPPlan_ModelName] DEFAULT '';
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.DIPPlan') AND name = N'PlanQty')
        ALTER TABLE [dbo].[DIPPlan] ADD [PlanQty] DECIMAL(18,4) NOT NULL CONSTRAINT [DF_DIPPlan_PlanQty] DEFAULT 0;
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.DIPPlan') AND name = N'PlanSource')
        ALTER TABLE [dbo].[DIPPlan] ADD [PlanSource] VARCHAR(50) NOT NULL CONSTRAINT [DF_DIPPlan_PlanSource] DEFAULT '';
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.DIPPlan') AND name = N'BatchNo')
        ALTER TABLE [dbo].[DIPPlan] ADD [BatchNo] VARCHAR(50) NOT NULL CONSTRAINT [DF_DIPPlan_BatchNo] DEFAULT '';
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.DIPPlan') AND name = N'CreateUserId')
        ALTER TABLE [dbo].[DIPPlan] ADD [CreateUserId] CHAR(12) NOT NULL CONSTRAINT [DF_DIPPlan_CreateUserId] DEFAULT '';
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.DIPPlan') AND name = N'CreateDate')
        ALTER TABLE [dbo].[DIPPlan] ADD [CreateDate] DATETIME NOT NULL CONSTRAINT [DF_DIPPlan_CreateDate] DEFAULT GETDATE();
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.DIPPlan') AND name = N'ModifyUserId')
        ALTER TABLE [dbo].[DIPPlan] ADD [ModifyUserId] CHAR(12) NOT NULL CONSTRAINT [DF_DIPPlan_ModifyUserId] DEFAULT '';
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.DIPPlan') AND name = N'ModifyDate')
        ALTER TABLE [dbo].[DIPPlan] ADD [ModifyDate] DATETIME NOT NULL CONSTRAINT [DF_DIPPlan_ModifyDate] DEFAULT GETDATE();
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.DIPPlan') AND name = N'IsCancel')
        ALTER TABLE [dbo].[DIPPlan] ADD [IsCancel] BIT NOT NULL CONSTRAINT [DF_DIPPlan_IsCancel] DEFAULT 0;
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE name = N'DIPPlan_PK' AND schema_id = SCHEMA_ID(N'dbo'))
BEGIN
    CREATE SEQUENCE [dbo].[DIPPlan_PK]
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
      AND major_id = OBJECT_ID(N'dbo.DIPPlan')
      AND minor_id = 0
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'DIP生产计划：由PMC「DIP-2车间生产计划表」Excel 导入落库',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'DIPPlan';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.DIPPlan') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.DIPPlan'), N'DIPPlanId', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'DIP计划主键', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'DIPPlan', @level2type = N'COLUMN', @level2name = N'DIPPlanId';
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.DIPPlan') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.DIPPlan'), N'PlanDate', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'计划日期', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'DIPPlan', @level2type = N'COLUMN', @level2name = N'PlanDate';
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.DIPPlan') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.DIPPlan'), N'WorkcenterId', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'线体，关联 Workcenter.WorkcenterId', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'DIPPlan', @level2type = N'COLUMN', @level2name = N'WorkcenterId';
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.DIPPlan') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.DIPPlan'), N'WorkcenterName', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'线别文本（Excel F列原值）', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'DIPPlan', @level2type = N'COLUMN', @level2name = N'WorkcenterName';
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.DIPPlan') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.DIPPlan'), N'MOName', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'工单号（Excel G列）', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'DIPPlan', @level2type = N'COLUMN', @level2name = N'MOName';
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.DIPPlan') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.DIPPlan'), N'ProductId', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'品号，关联 Product.ProductId（Excel E列）', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'DIPPlan', @level2type = N'COLUMN', @level2name = N'ProductId';
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.DIPPlan') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.DIPPlan'), N'ModelName', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'机型（Excel J列）', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'DIPPlan', @level2type = N'COLUMN', @level2name = N'ModelName';
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.DIPPlan') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.DIPPlan'), N'PlanQty', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'计划数量', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'DIPPlan', @level2type = N'COLUMN', @level2name = N'PlanQty';
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.DIPPlan') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.DIPPlan'), N'PlanSource', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'来源标识，如 PMC-Excel', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'DIPPlan', @level2type = N'COLUMN', @level2name = N'PlanSource';
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.DIPPlan') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.DIPPlan'), N'BatchNo', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'导入批次（Excel制表日期），同批次重复导入幂等覆盖', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'DIPPlan', @level2type = N'COLUMN', @level2name = N'BatchNo';
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.DIPPlan') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.DIPPlan'), N'CreateUserId', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'创建人', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'DIPPlan', @level2type = N'COLUMN', @level2name = N'CreateUserId';
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.DIPPlan') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.DIPPlan'), N'CreateDate', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'创建时间', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'DIPPlan', @level2type = N'COLUMN', @level2name = N'CreateDate';
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.DIPPlan') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.DIPPlan'), N'ModifyUserId', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'修改人', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'DIPPlan', @level2type = N'COLUMN', @level2name = N'ModifyUserId';
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.DIPPlan') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.DIPPlan'), N'ModifyDate', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'修改时间', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'DIPPlan', @level2type = N'COLUMN', @level2name = N'ModifyDate';
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE name = N'MS_Description' AND major_id = OBJECT_ID(N'dbo.DIPPlan') AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.DIPPlan'), N'IsCancel', 'ColumnId'))
    EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'是否作废', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'TABLE', @level1name = N'DIPPlan', @level2type = N'COLUMN', @level2name = N'IsCancel';
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_DIPPlan_PlanDate_WorkcenterId' AND object_id = OBJECT_ID(N'dbo.DIPPlan'))
    CREATE INDEX [IX_DIPPlan_PlanDate_WorkcenterId] ON [dbo].[DIPPlan] ([PlanDate], [WorkcenterId]);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_DIPPlan_ProductId' AND object_id = OBJECT_ID(N'dbo.DIPPlan'))
    CREATE INDEX [IX_DIPPlan_ProductId] ON [dbo].[DIPPlan] ([ProductId]);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_DIPPlan_BatchNo' AND object_id = OBJECT_ID(N'dbo.DIPPlan'))
    CREATE INDEX [IX_DIPPlan_BatchNo] ON [dbo].[DIPPlan] ([BatchNo]);
GO
