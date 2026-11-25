-- =============================================
-- Description:	SMT 套料放行门禁 —— 配置项（SysParameter）
-- Remark:		可重复执行；已存在则更新值
-- 环境：基板 MES
-- =============================================

DECLARE @Seq BIGINT = (SELECT COUNT(*) + 1 FROM dbo.SysParameter);
DECLARE @Id CHAR(12) = '';

WHILE 1 = 1
BEGIN
    SET @Id = 'SKT' + RIGHT('000000000' + CAST(@Seq AS VARCHAR(20)), 9);
    IF NOT EXISTS (SELECT 1 FROM dbo.SysParameter WHERE ParameterId = @Id)
        BREAK;
    SET @Seq = @Seq + 1;
END;

IF NOT EXISTS (SELECT 1 FROM dbo.SysParameter WHERE ParameterName = 'SMTKittingGateEnabled')
BEGIN
    INSERT INTO dbo.SysParameter (ParameterId, ParameterName, ParameterDescription, ParameterValue, Protected, CreateDate)
    VALUES (@Id, 'SMTKittingGateEnabled', N'SMT套料放行门禁总开关（0=关闭 1=开启）', '1', 0, GETDATE());
END
ELSE
    UPDATE dbo.SysParameter SET ParameterValue = '1', ModifyDate = GETDATE() WHERE ParameterName = 'SMTKittingGateEnabled';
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

IF NOT EXISTS (SELECT 1 FROM dbo.SysParameter WHERE ParameterName = 'SMTKittingGateShadowMode')
BEGIN
    INSERT INTO dbo.SysParameter (ParameterId, ParameterName, ParameterDescription, ParameterValue, Protected, CreateDate)
    VALUES (@Id2, 'SMTKittingGateShadowMode', N'SMT套料门禁影子模式（1=只记录不拦截）', '1', 0, GETDATE());
END
ELSE
    UPDATE dbo.SysParameter SET ParameterValue = '1', ModifyDate = GETDATE() WHERE ParameterName = 'SMTKittingGateShadowMode';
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

IF NOT EXISTS (SELECT 1 FROM dbo.SysParameter WHERE ParameterName = 'SMTKittingGateResetTimes')
BEGIN
    INSERT INTO dbo.SysParameter (ParameterId, ParameterName, ParameterDescription, ParameterValue, Protected, CreateDate)
    VALUES (@Id3, 'SMTKittingGateResetTimes', N'SMT套料门禁班次重置时点（逗号分隔）', '07:30,18:30', 0, GETDATE());
END
ELSE
    UPDATE dbo.SysParameter SET ParameterValue = '07:30,18:30', ModifyDate = GETDATE() WHERE ParameterName = 'SMTKittingGateResetTimes';
GO

DECLARE @Seq4 BIGINT = (SELECT COUNT(*) + 1 FROM dbo.SysParameter);
DECLARE @Id4 CHAR(12) = '';
WHILE 1 = 1
BEGIN
    SET @Id4 = 'SKT' + RIGHT('000000000' + CAST(@Seq4 AS VARCHAR(20)), 9);
    IF NOT EXISTS (SELECT 1 FROM dbo.SysParameter WHERE ParameterId = @Id4)
        BREAK;
    SET @Seq4 = @Seq4 + 1;
END;

IF NOT EXISTS (SELECT 1 FROM dbo.SysParameter WHERE ParameterName = 'SMTKittingGateAccessCode')
BEGIN
    INSERT INTO dbo.SysParameter (ParameterId, ParameterName, ParameterDescription, ParameterValue, Protected, CreateDate)
    VALUES (@Id4, 'SMTKittingGateAccessCode', N'SMT套料门禁品质权限码', '', 0, GETDATE());
END
GO

SELECT ParameterName, ParameterValue FROM dbo.SysParameter WHERE ParameterName LIKE 'SMTKittingGate%';
GO
