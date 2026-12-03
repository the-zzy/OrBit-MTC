--**==================================================------
--**注意：执行脚本后会修改表结构，请确认执行
--**==================================================------
--**==================================================------
--
-- 需求3：SN 批量查询 MES 并自动回填 Excel —— SN 清单暂存表
-- 库：总装 MES（OrBitXIZC）
--
-- 用途：客户端「批量查询」时把 Excel 里的 SN 分批送到服务端，
--       先落这张暂存表，再由 SnBatchQueryDoMethod 一次性取走查询。
--       这样客户端每次只传几十个 SN，绕开客户端参数长度上限
--       （实测一次超过约 200 条会被截断）。
--
-- 表类型：日志表（只追加、由服务端按批次令牌清理）
--       → BIGINT IDENTITY 主键，不建 {表名}_PK 序列，不登记 SysObject 元对象
--
-- 列设计：
--   SnBatchQuery_SnStageId  自增主键
--   SnBatchRunToken         批次令牌（一次查询一个，12 位）
--   SnBatchSN               单个 SN
--   SnBatchSeq              该 SN 在本次查询里的序号（保持 Excel 行序）
--   CreateDate              落库时间（残留清理用）
--

-----=====================[SnBatchQuery_SnStage](创建表、修改表)==================================---
IF NOT EXISTS (SELECT * FROM dbo.sysobjects WHERE [name] = N'SnBatchQuery_SnStage' AND xtype = N'U')
BEGIN
    CREATE TABLE [dbo].[SnBatchQuery_SnStage]
    (
        [SnBatchQuery_SnStageId] BIGINT NOT NULL IDENTITY(1, 1) CONSTRAINT [PK_SnBatchQuery_SnStage] PRIMARY KEY,
        [SnBatchRunToken] CHAR(12) NOT NULL DEFAULT '',
        [SnBatchSN] NVARCHAR(100) NOT NULL DEFAULT '',
        [SnBatchSeq] INT NOT NULL DEFAULT 0,
        [CreateDate] DATETIME NOT NULL DEFAULT GETDATE()
    );
END
ELSE
BEGIN
    IF NOT EXISTS (
        SELECT * FROM dbo.syscolumns
        WHERE id = OBJECT_ID(N'dbo.SnBatchQuery_SnStage', N'U') AND name = N'SnBatchRunToken'
    )
    BEGIN
        ALTER TABLE [dbo].[SnBatchQuery_SnStage] ADD [SnBatchRunToken] CHAR(12) NOT NULL DEFAULT '';
    END

    IF NOT EXISTS (
        SELECT * FROM dbo.syscolumns
        WHERE id = OBJECT_ID(N'dbo.SnBatchQuery_SnStage', N'U') AND name = N'SnBatchSN'
    )
    BEGIN
        ALTER TABLE [dbo].[SnBatchQuery_SnStage] ADD [SnBatchSN] NVARCHAR(100) NOT NULL DEFAULT '';
    END

    IF NOT EXISTS (
        SELECT * FROM dbo.syscolumns
        WHERE id = OBJECT_ID(N'dbo.SnBatchQuery_SnStage', N'U') AND name = N'SnBatchSeq'
    )
    BEGIN
        ALTER TABLE [dbo].[SnBatchQuery_SnStage] ADD [SnBatchSeq] INT NOT NULL DEFAULT 0;
    END

    IF NOT EXISTS (
        SELECT * FROM dbo.syscolumns
        WHERE id = OBJECT_ID(N'dbo.SnBatchQuery_SnStage', N'U') AND name = N'CreateDate'
    )
    BEGIN
        ALTER TABLE [dbo].[SnBatchQuery_SnStage] ADD [CreateDate] DATETIME NOT NULL DEFAULT GETDATE();
    END
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SnBatchQuery_SnStage')
      AND minor_id = 0
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'SN批量查询暂存表：客户端分批送来的 SN 清单，查询完按批次令牌清空',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SnBatchQuery_SnStage';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SnBatchQuery_SnStage')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SnBatchQuery_SnStage'), N'SnBatchQuery_SnStageId', 'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'自增主键',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SnBatchQuery_SnStage',
        @level2type = N'COLUMN', @level2name = N'SnBatchQuery_SnStageId';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SnBatchQuery_SnStage')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SnBatchQuery_SnStage'), N'SnBatchRunToken', 'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'批次令牌：一次查询一个，查询完按此令牌清空本批',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SnBatchQuery_SnStage',
        @level2type = N'COLUMN', @level2name = N'SnBatchRunToken';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SnBatchQuery_SnStage')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SnBatchQuery_SnStage'), N'SnBatchSN', 'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'待查询的 SN',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SnBatchQuery_SnStage',
        @level2type = N'COLUMN', @level2name = N'SnBatchSN';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SnBatchQuery_SnStage')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SnBatchQuery_SnStage'), N'SnBatchSeq', 'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'SN 在本次查询中的序号，保持 Excel 行序',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SnBatchQuery_SnStage',
        @level2type = N'COLUMN', @level2name = N'SnBatchSeq';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.SnBatchQuery_SnStage')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.SnBatchQuery_SnStage'), N'CreateDate', 'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'落库时间，残留数据按此清理',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'SnBatchQuery_SnStage',
        @level2type = N'COLUMN', @level2name = N'CreateDate';
END
GO

/* 查询索引：按批次令牌取 SN / 按令牌清空 */
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_SnBatchQuery_SnStage_Token'
                                    AND object_id = OBJECT_ID(N'dbo.SnBatchQuery_SnStage'))
BEGIN
    CREATE INDEX [IX_SnBatchQuery_SnStage_Token]
        ON [dbo].[SnBatchQuery_SnStage] ([SnBatchRunToken], [SnBatchSN]);
END
GO
