-- =============================================
-- Description: PCN 锁定镜像表加「上次群推送时间」列（需求2 防重用）
-- Remark: 通信正式 tongxin-mes-prod / dbo.PCNFirstArticle_Lock
--        该表由基板侧跨库写入（INSERT 显式列清单），新增可空列不影响基板写入。
--        幂等：已存在则跳过。
-- =============================================
IF COL_LENGTH('dbo.PCNFirstArticle_Lock', 'LastPushDate') IS NULL
BEGIN
    ALTER TABLE dbo.PCNFirstArticle_Lock
    ADD LastPushDate DATETIME NULL;

    IF NOT EXISTS (SELECT 1 FROM sys.extended_properties
                   WHERE major_id = OBJECT_ID('dbo.PCNFirstArticle_Lock')
                     AND minor_id = COLUMNPROPERTY(OBJECT_ID('dbo.PCNFirstArticle_Lock'), 'LastPushDate', 'ColumnId')
                     AND name = 'MS_Description')
        EXEC sp_addextendedproperty @name = N'MS_Description',
                                     @value = N'上次企业微信群推送时间（需求2：PCN锁定批号上线扫描群推送，防重复推送）',
                                     @level0type = N'SCHEMA', @level0name = N'dbo',
                                     @level1type = N'TABLE', @level1name = N'PCNFirstArticle_Lock',
                                     @level2type = N'COLUMN', @level2name = N'LastPushDate';
END
GO
