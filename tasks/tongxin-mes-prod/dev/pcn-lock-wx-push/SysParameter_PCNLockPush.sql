-- =============================================
-- Description: 需求2 —— PCN 锁定批号群推送的参数配置
-- Remark: 通信正式 tongxin-mes-prod / dbo.SysParameter
--        幂等：按 ParameterName 判重，已存在则跳过。
-- =============================================

IF NOT EXISTS (SELECT 1 FROM dbo.SysParameter WHERE ParameterName = 'PCNLockPushEnabled')
    INSERT INTO dbo.SysParameter (ParameterName, ParameterDescription, ParameterValue, Protected, CreateDate)
    VALUES ('PCNLockPushEnabled', N'PCN锁定批号上线扫描群推送开关（1=启用）', '1', 0, GETDATE());

IF NOT EXISTS (SELECT 1 FROM dbo.SysParameter WHERE ParameterName = 'PCNLockPushWXKey')
    INSERT INTO dbo.SysParameter (ParameterName, ParameterDescription, ParameterValue, Protected, CreateDate)
    VALUES ('PCNLockPushWXKey', N'PCN锁定批号群推送的企业微信群机器人Key', '95f428fd-9be0-44ef-89be-738fa1888221', 0, GETDATE());

IF NOT EXISTS (SELECT 1 FROM dbo.SysParameter WHERE ParameterName = 'PCNLockPushWorkCodes')
    INSERT INTO dbo.SysParameter (ParameterName, ParameterDescription, ParameterValue, Protected, CreateDate)
    VALUES ('PCNLockPushWorkCodes', N'PCN锁定批号群推送的固定@工号列表（逗号分隔）；锁定人工号由基板 PCNFirstArticle.LockPersonNumber 自动带出', '1003214', 0, GETDATE());

IF NOT EXISTS (SELECT 1 FROM dbo.SysParameter WHERE ParameterName = 'PCNLockPushIntervalMin')
    INSERT INTO dbo.SysParameter (ParameterName, ParameterDescription, ParameterValue, Protected, CreateDate)
    VALUES ('PCNLockPushIntervalMin', N'PCN锁定批号群推送防重窗口（分钟）', '30', 0, GETDATE());
GO
