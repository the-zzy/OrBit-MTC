-- =====================================================================
-- 需求 2 · 02b：TPDD 温湿度插件台账新增 5 台总装 PLCM 设备（纯数据）
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 本文件只写业务数据，两件事：
--   1) dbo.UserCode 增加 1 项供应商设备类型 'PLCM 温湿度'（父节点 URC1000003T0）
--   2) dbo.TemperatureDevice 增加 5 行台账（Platform='PLC'）
--
-- 前置：必须先发布 sql/02a-THPlatform_ViewList.sql（平台下拉加 'PLC'）。
--   理由：dbo.TemperatureDevice.Platform 是必填下拉，下拉里没有 'PLC' 时，
--   插件界面打开这 5 台时 Platform 显示为空，用户随手一存就会被写回默认的
--   '1weilian'，本批数据被改掉。
--
-- 幂等：重复执行不产生重复行、不改动既有 6 行。
--   - 码表按（父节点 + 名称）NOT EXISTS；
--   - 台账按 SN NOT EXISTS（SN 是唯一聚簇主键）。
--
-- 取号：UserCodeId / SysPKId 均由 dbo.SysGetObjectPKId 取号，
--   与库内既有 6 行台账、既有 4 项型号同一规则；取号失败即中止，不写空键。
--
-- 列按库内既有 6 行写全（dbo.TemperatureDevice 共 13 列，全部给出）。
--
-- 发布前基线（2026-12-08 只读核对）：台账 6 行、无 Platform='PLC' 行；
--   这 5 个 SN 在台账里不存在；父节点 URC1000003T0 下现有 4 项
--   （TH4xW / HD-9W / WT308W / TH40W-EX）。故本批不改动既有任何一行。
--
-- 楼层/槽位（沿用 SQL-REVIEW.md，本批不改）：
--   Z301「TV总装 三楼1线」→ 3 楼 1 号；Z411「TV总装 四楼11线」→ 4 楼 1 号；
--   Z408「TV总线 四楼8线」→ 4 楼 2 号；Z508「TV总装 五楼8线」→ 5 楼 1 号；
--   Z507「TV总装 五楼7线」→ 5 楼 2 号。
--   既有 3/4/5 楼各只有 1 行仓库设备且 LocationNo=3，本批占 1/2 号槽，不重复。
--
-- 回滚：sql/02b-tpdd-insert-plc-devices-rollback.sql
--   （按 5 个固定 SN + Platform='PLC' 精确删除，码表按类型名 + 父节点删除）
-- =====================================================================
SET NOCOUNT ON;

DECLARE @ParentId   CHAR(12)       = 'URC1000003T0';
DECLARE @TypeName   NVARCHAR(200)  = N'PLCM 温湿度';
DECLARE @UserCodeId CHAR(12)       = '';
DECLARE @SysPKId    CHAR(12)       = '';
DECLARE @Rc         INT            = 0;

-- ---------------------------------------------------------------------
-- 0) 父节点复核：[UCOD:Supplier Device Type] 必须恰有 1 行且值为 URC1000003T0
--    插件保存过程 dbo.TemperatureDeviceSaveData 按该参数的父节点校验
--    SupplierDeviceType；参数漂移会把型号挂到别的父节点下，
--    台账行的 SupplierDeviceType 也就对不上插件下拉。此处不符即中止。
-- ---------------------------------------------------------------------
IF (SELECT COUNT(*) FROM dbo.SysParameter
    WHERE ParameterName = N'[UCOD:Supplier Device Type]') <> 1
   OR (SELECT TOP 1 RTRIM(ParameterValue) FROM dbo.SysParameter
       WHERE ParameterName = N'[UCOD:Supplier Device Type]') <> @ParentId
BEGIN
    RAISERROR(N'父节点参数校验失败：dbo.SysParameter 的 [UCOD:Supplier Device Type] 必须恰有 1 行且值为 %s，脚本中止', 16, 1, @ParentId);
    RETURN;
END;

-- ---------------------------------------------------------------------
-- 1) 码表：供应商设备类型新增 'PLCM 温湿度'
--    dbo.TemperatureDeviceSaveData 校验 SupplierDeviceType 必须在该父节点下，
--    所以型号项必须先于台账行写入。
-- ---------------------------------------------------------------------
IF NOT EXISTS (
    SELECT 1 FROM dbo.UserCode
    WHERE  ParentUserCodeId = @ParentId
      AND  RTRIM(UserCodeName) = @TypeName)
BEGIN
    SET @Rc = 0;
    SET @UserCodeId = '';

    EXEC @Rc = dbo.SysGetObjectPKId @ObjectId = '', @ObjectName = N'UserCode',
                                @PKID = @UserCodeId OUTPUT;

    IF @Rc <> 0 OR LTRIM(RTRIM(ISNULL(@UserCodeId, ''))) = ''
    BEGIN
        RAISERROR(N'取号失败：SysGetObjectPKId 返回 %d，UserCodeId=%s，脚本中止（不写入空键）', 16, 1, @Rc, @UserCodeId);
        RETURN;
    END;

    INSERT INTO dbo.UserCode
        (UserCodeId, UserCodeName, UserCodeDescription, Protected, ParentUserCodeId, CreateDate, Divisionid, CreateUserId)
    VALUES
        (@UserCodeId, @TypeName, N'总装自有 PLCM 温湿度设备', 0, @ParentId, GETDATE(), '', '');
END;

-- ---------------------------------------------------------------------
-- 2) 台账：新增 5 台 PLCM 设备
-- ---------------------------------------------------------------------

-- 3007667 → Z301「TV总装 三楼1线」→ 3 楼 1 号
IF NOT EXISTS (SELECT 1 FROM dbo.TemperatureDevice WHERE RTRIM(SN) = '3007667')
BEGIN
    SET @Rc = 0;
    SET @SysPKId = '';

    EXEC @Rc = dbo.SysGetObjectPKId @ObjectId = '', @ObjectName = N'TemperatureDevice',
                                @PKID = @SysPKId OUTPUT;

    IF @Rc <> 0 OR LTRIM(RTRIM(ISNULL(@SysPKId, ''))) = ''
    BEGIN
        RAISERROR(N'取号失败：SysGetObjectPKId 返回 %d，SysPKId=%s（SN=3007667），脚本中止（不写入空键）', 16, 1, @Rc, @SysPKId);
        RETURN;
    END;

    INSERT INTO dbo.TemperatureDevice
        (SN, DeviceName, Floor, Location, Platform, IsActivity, CreateDate, ModifyDate,
         IsCancel, DeviceShortName, LocationNo, SupplierDeviceType, SysPKId)
    VALUES
        ('3007667', N'三1线 温湿度 PLCM', 3, N'TV总装 三楼1线 Z301', 'PLC', 1, GETDATE(), GETDATE(),
         0, N'三1线 温湿度 PLCM', 1, N'PLCM 温湿度', @SysPKId);
END;

-- SZ4F1M → Z411「TV总装 四楼11线」→ 4 楼 1 号
IF NOT EXISTS (SELECT 1 FROM dbo.TemperatureDevice WHERE RTRIM(SN) = 'SZ4F1M')
BEGIN
    SET @Rc = 0;
    SET @SysPKId = '';

    EXEC @Rc = dbo.SysGetObjectPKId @ObjectId = '', @ObjectName = N'TemperatureDevice',
                                @PKID = @SysPKId OUTPUT;

    IF @Rc <> 0 OR LTRIM(RTRIM(ISNULL(@SysPKId, ''))) = ''
    BEGIN
        RAISERROR(N'取号失败：SysGetObjectPKId 返回 %d，SysPKId=%s（SN=SZ4F1M），脚本中止（不写入空键）', 16, 1, @Rc, @SysPKId);
        RETURN;
    END;

    INSERT INTO dbo.TemperatureDevice
        (SN, DeviceName, Floor, Location, Platform, IsActivity, CreateDate, ModifyDate,
         IsCancel, DeviceShortName, LocationNo, SupplierDeviceType, SysPKId)
    VALUES
        ('SZ4F1M', N'四11线 温湿度 PLCM', 4, N'TV总装 四楼11线 Z411', 'PLC', 1, GETDATE(), GETDATE(),
         0, N'四11线 温湿度 PLCM', 1, N'PLCM 温湿度', @SysPKId);
END;

-- SZ4F8-1M → Z408「TV总线 四楼8线」→ 4 楼 2 号
IF NOT EXISTS (SELECT 1 FROM dbo.TemperatureDevice WHERE RTRIM(SN) = 'SZ4F8-1M')
BEGIN
    SET @Rc = 0;
    SET @SysPKId = '';

    EXEC @Rc = dbo.SysGetObjectPKId @ObjectId = '', @ObjectName = N'TemperatureDevice',
                                @PKID = @SysPKId OUTPUT;

    IF @Rc <> 0 OR LTRIM(RTRIM(ISNULL(@SysPKId, ''))) = ''
    BEGIN
        RAISERROR(N'取号失败：SysGetObjectPKId 返回 %d，SysPKId=%s（SN=SZ4F8-1M），脚本中止（不写入空键）', 16, 1, @Rc, @SysPKId);
        RETURN;
    END;

    INSERT INTO dbo.TemperatureDevice
        (SN, DeviceName, Floor, Location, Platform, IsActivity, CreateDate, ModifyDate,
         IsCancel, DeviceShortName, LocationNo, SupplierDeviceType, SysPKId)
    VALUES
        ('SZ4F8-1M', N'四8线 温湿度 PLCM', 4, N'TV总线 四楼8线 Z408', 'PLC', 1, GETDATE(), GETDATE(),
         0, N'四8线 温湿度 PLCM', 2, N'PLCM 温湿度', @SysPKId);
END;

-- SZ5F1M → Z508「TV总装 五楼8线」→ 5 楼 1 号
IF NOT EXISTS (SELECT 1 FROM dbo.TemperatureDevice WHERE RTRIM(SN) = 'SZ5F1M')
BEGIN
    SET @Rc = 0;
    SET @SysPKId = '';

    EXEC @Rc = dbo.SysGetObjectPKId @ObjectId = '', @ObjectName = N'TemperatureDevice',
                                @PKID = @SysPKId OUTPUT;

    IF @Rc <> 0 OR LTRIM(RTRIM(ISNULL(@SysPKId, ''))) = ''
    BEGIN
        RAISERROR(N'取号失败：SysGetObjectPKId 返回 %d，SysPKId=%s（SN=SZ5F1M），脚本中止（不写入空键）', 16, 1, @Rc, @SysPKId);
        RETURN;
    END;

    INSERT INTO dbo.TemperatureDevice
        (SN, DeviceName, Floor, Location, Platform, IsActivity, CreateDate, ModifyDate,
         IsCancel, DeviceShortName, LocationNo, SupplierDeviceType, SysPKId)
    VALUES
        ('SZ5F1M', N'五8线 温湿度 PLCM', 5, N'TV总装 五楼8线 Z508', 'PLC', 1, GETDATE(), GETDATE(),
         0, N'五8线 温湿度 PLCM', 1, N'PLCM 温湿度', @SysPKId);
END;

-- SZ5F7M → Z507「TV总装 五楼7线」→ 5 楼 2 号
IF NOT EXISTS (SELECT 1 FROM dbo.TemperatureDevice WHERE RTRIM(SN) = 'SZ5F7M')
BEGIN
    SET @Rc = 0;
    SET @SysPKId = '';

    EXEC @Rc = dbo.SysGetObjectPKId @ObjectId = '', @ObjectName = N'TemperatureDevice',
                                @PKID = @SysPKId OUTPUT;

    IF @Rc <> 0 OR LTRIM(RTRIM(ISNULL(@SysPKId, ''))) = ''
    BEGIN
        RAISERROR(N'取号失败：SysGetObjectPKId 返回 %d，SysPKId=%s（SN=SZ5F7M），脚本中止（不写入空键）', 16, 1, @Rc, @SysPKId);
        RETURN;
    END;

    INSERT INTO dbo.TemperatureDevice
        (SN, DeviceName, Floor, Location, Platform, IsActivity, CreateDate, ModifyDate,
         IsCancel, DeviceShortName, LocationNo, SupplierDeviceType, SysPKId)
    VALUES
        ('SZ5F7M', N'五7线 温湿度 PLCM', 5, N'TV总装 五楼7线 Z507', 'PLC', 1, GETDATE(), GETDATE(),
         0, N'五7线 温湿度 PLCM', 2, N'PLCM 温湿度', @SysPKId);
END;

-- ---------------------------------------------------------------------
-- 3) 核对输出：这 5 行的最终台账内容 + 两个计数 + 本次生成的码表主键
--    NewUserCodeId = 本次插入的 dbo.UserCode.UserCodeId（取号结果）。
--    回滚脚本按这个主键精确删除码表项 —— dbo.UserCode 没有 (父节点,名称) 唯一约束，
--    只按名称删在存在同名项时会误删，所以必须用主键。
--    UserCodeInsertedThisRun = 1 表示本次确实插入了这一行；
--    = 0 表示码表项发布前已存在（幂等跳过），此时 NewUserCodeId 为空，
--    回滚脚本应留空 @NewUserCodeId（那一行不是本批插的，不该由本批回滚删）。
-- ---------------------------------------------------------------------
SELECT  t.SN,
        t.SysPKId,
        t.DeviceName,
        t.Floor,
        t.Location,
        t.LocationNo,
        t.Platform,
        t.IsActivity,
        t.IsCancel,
        t.SupplierDeviceType,
        c.TargetDeviceRows,
        c.TargetDeviceTypeRows,
        @UserCodeId AS NewUserCodeId,
        CASE WHEN LTRIM(RTRIM(ISNULL(@UserCodeId, ''))) = '' THEN 0 ELSE 1 END AS UserCodeInsertedThisRun
FROM    dbo.TemperatureDevice t
CROSS JOIN
        (SELECT (SELECT COUNT(*) FROM dbo.TemperatureDevice
                 WHERE  RTRIM(SN) IN ('3007667', 'SZ4F1M', 'SZ4F8-1M', 'SZ5F1M', 'SZ5F7M'))  AS TargetDeviceRows,
                (SELECT COUNT(*) FROM dbo.UserCode
                 WHERE  ParentUserCodeId = @ParentId AND RTRIM(UserCodeName) = @TypeName)     AS TargetDeviceTypeRows
        ) c
WHERE   RTRIM(t.SN) IN ('3007667', 'SZ4F1M', 'SZ4F8-1M', 'SZ5F1M', 'SZ5F7M')
ORDER BY t.Floor, t.LocationNo, t.SN;
GO
