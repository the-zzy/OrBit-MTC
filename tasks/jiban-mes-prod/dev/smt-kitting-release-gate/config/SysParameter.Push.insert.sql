-- =============================================
-- Description:	SMT 套料检查 —— 按班推送配置项（SysParameter）
-- Remark:		**只插入不更新**：客户填好的群 Key / @工号不会被重新部署覆盖。
--				SMTKittingPushEnabled 默认 0（关闭），客户给到群 Key 后再改成 1。
-- =============================================

DECLARE @Seq1 BIGINT = (SELECT COUNT(*) + 1 FROM dbo.SysParameter);
DECLARE @Id1 CHAR(12) = '';

WHILE 1 = 1
BEGIN
    SET @Id1 = 'SKT' + RIGHT('000000000' + CAST(@Seq1 AS VARCHAR(20)), 9);
    IF NOT EXISTS (SELECT 1 FROM dbo.SysParameter WHERE ParameterId = @Id1)
        BREAK;
    SET @Seq1 = @Seq1 + 1;
END;

IF NOT EXISTS (SELECT 1 FROM dbo.SysParameter WHERE ParameterName = 'SMTKittingPushEnabled')
BEGIN
    INSERT INTO dbo.SysParameter (ParameterId, ParameterName, ParameterDescription, ParameterValue, Protected, CreateDate)
    VALUES (@Id1, 'SMTKittingPushEnabled', N'SMT套料检查按班推送开关（0=关闭 1=启用）', '0', 0, GETDATE());
END
GO

DECLARE @Seq2 BIGINT = (SELECT COUNT(*) + 1 FROM dbo.SysParameter);
DECLARE @Id2 CHAR(12) = '';

WHILE 1 = 1
BEGIN
    SET @Id2 = 'SKT' + RIGHT('000000000' + CAST(@Seq2 AS VARCHAR(20)), 9);
    IF NOT EXISTS (SELECT 1 FROM dbo.SysParameter WHERE ParameterId = @Id2)
        BREAK;
    SET @Seq2 = @Seq2 + 1;
END;

IF NOT EXISTS (SELECT 1 FROM dbo.SysParameter WHERE ParameterName = 'SMTKittingPushWXKey')
BEGIN
    INSERT INTO dbo.SysParameter (ParameterId, ParameterName, ParameterDescription, ParameterValue, Protected, CreateDate)
    VALUES (@Id2, 'SMTKittingPushWXKey', N'SMT套料检查按班推送 企业微信群机器人Key（待客户给）', '', 0, GETDATE());
END
GO

DECLARE @Seq3 BIGINT = (SELECT COUNT(*) + 1 FROM dbo.SysParameter);
DECLARE @Id3 CHAR(12) = '';

WHILE 1 = 1
BEGIN
    SET @Id3 = 'SKT' + RIGHT('000000000' + CAST(@Seq3 AS VARCHAR(20)), 9);
    IF NOT EXISTS (SELECT 1 FROM dbo.SysParameter WHERE ParameterId = @Id3)
        BREAK;
    SET @Seq3 = @Seq3 + 1;
END;

IF NOT EXISTS (SELECT 1 FROM dbo.SysParameter WHERE ParameterName = 'SMTKittingPushWorkCodes')
BEGIN
    INSERT INTO dbo.SysParameter (ParameterId, ParameterName, ParameterDescription, ParameterValue, Protected, CreateDate)
    VALUES (@Id3, 'SMTKittingPushWorkCodes', N'SMT套料检查按班推送 需要@的工号（逗号分隔）', '', 0, GETDATE());
END
GO

SELECT ParameterName, ParameterValue, ParameterDescription FROM dbo.SysParameter WHERE ParameterName LIKE 'SMTKittingPush%';
GO
