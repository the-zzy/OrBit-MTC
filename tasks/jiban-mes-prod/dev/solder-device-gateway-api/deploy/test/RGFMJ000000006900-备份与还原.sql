-- ============================================================
-- RGFMJ000000006900 重置前备份（2026-12-11）
-- 下面两条是重置前正式库的真实人工记录，原样抄录，可据此还原
-- 还原时在 jiban-mes-prod 执行本文件即可（带 IF NOT EXISTS 守卫，可重复执行）
-- ============================================================
SET NOCOUNT ON;

-- 备份 1：入冰箱（12-10 16:16:43，扫码人 2128180 阳小林，登录账号 SUR1000003KQ）
IF NOT EXISTS (SELECT 1 FROM dbo.AccessoryInRefrigerator WHERE AccessoryInRefrigeratorId = N'AIFT00008EZK')
    INSERT INTO dbo.AccessoryInRefrigerator
        (AccessoryInRefrigeratorId, AccessoryBarcodeScan, ProductId, ScanOperator, ResourceId, UserId, IsOut, IsCancel, CreateDate)
    VALUES
        (N'AIFT00008EZK', N'RGFMJ000000006900', N'PRD100005E77', N'2128180', N'', N'SUR1000003KQ', 1, 0, '2026-12-10 16:16:43.203');

-- 备份 2：出冰箱（2026-12-11 15:16:30，扫码人 2128180 阳小林，登录账号 SUR1000003KQ，ResourceId RES1000002M2）
IF NOT EXISTS (SELECT 1 FROM dbo.AccessoryOutRefrigerator WHERE AccessoryOutRefrigeratorId = N'AORT00008QGK')
    INSERT INTO dbo.AccessoryOutRefrigerator
        (AccessoryOutRefrigeratorId, AccessoryBarcodeScan, ProductId, ScanOperator, ResourceId, UserId, IsUsed, IsCancel, CreateDate)
    VALUES
        (N'AORT00008QGK', N'RGFMJ000000006900', N'PRD100005E77', N'2128180', N'RES1000002M2', N'SUR1000003KQ', 0, 0, '2026-12-11 15:16:30.450');

PRINT N'还原完成：RGFMJ000000006900 的入冰箱 / 出冰箱记录已恢复';
