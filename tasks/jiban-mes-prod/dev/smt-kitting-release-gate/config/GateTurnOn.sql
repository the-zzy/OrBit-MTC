-- =============================================
-- Description:	SMT 套料门禁 —— 切换成「真拦截」（2026-12-03 客户决定）
-- Remark:		去掉影子模式，正式拦截。人工撤销（移动事务 SMTKittingCancel）能一键放行，
--				现场有兜底手段，不需要再观察。
--				幂等：可重复跑（就是改两个参数的值）。
--			 关回影子模式：把下面两行的值对调（Enabled=0 / ShadowMode=1）再跑一次。
-- =============================================

UPDATE dbo.SysParameter SET ParameterValue = '1' WHERE ParameterName = 'SMTKittingGateEnabled';
UPDATE dbo.SysParameter SET ParameterValue = '0' WHERE ParameterName = 'SMTKittingGateShadowMode';

SELECT ParameterName, ParameterValue
FROM   dbo.SysParameter WITH (NOLOCK)
WHERE  ParameterName IN ('SMTKittingGateEnabled', 'SMTKittingGateShadowMode',
                         'SMTKittingGateResetTimes', 'SMTKittingGateAccessCode')
ORDER BY ParameterName;
GO
