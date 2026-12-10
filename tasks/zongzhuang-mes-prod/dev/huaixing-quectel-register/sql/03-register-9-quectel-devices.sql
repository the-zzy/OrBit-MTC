-- =====================================================================
-- 需求10 · 03：登记 9 台怀兴（移远）新设备 + 3 台现有 TV 仓库槽位 3→4
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 口径（用户确认）：
--   · 都在总装；A1/A2/A3 在右、A4/A5/A6 在左；房间名去掉楼层（两个 A1 统一叫「仓库A1」）。
--   · 3/4/5 楼每层 6 格：pos 1/2/3 = 左翼，pos 4/5/6 = 右翼（看板过程同步扩格，见 04）。
--   · 7 楼 2 格：pos 1 = 左、pos 2 = 右。
--
-- 幂等：台账按 SN NOT EXISTS；槽位调整按 SN + 现有 LocationNo=3 才更新，重复执行结果一致。
-- 取号：SysPKId 由 dbo.SysGetObjectPKId 取号，取号失败即中止。
-- 不动码表（SupplierDeviceType='HD-9W' 已在父节点 URC1000003T0 下）。
--
-- 回滚：rollback/03-register-9-quectel-devices-rollback.sql
-- =====================================================================
SET NOCOUNT ON;

DECLARE @Rc      INT      = 0;
DECLARE @SysPKId CHAR(12) = '';

-- ---------------------------------------------------------------------
-- 2CC68283E5FD → 3 楼 5 号槽 · 仓库A1（客户原位置：1号楼3楼A1 · 资产号 MTC-C-1003）
-- ---------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM dbo.TemperatureDevice WHERE RTRIM(SN) = '2CC68283E5FD')
BEGIN
    SET @Rc = 0;
    SET @SysPKId = '';

    EXEC @Rc = dbo.SysGetObjectPKId @ObjectId = '', @ObjectName = N'TemperatureDevice',
                                @PKID = @SysPKId OUTPUT;

    IF @Rc <> 0 OR LTRIM(RTRIM(ISNULL(@SysPKId, ''))) = ''
    BEGIN
        RAISERROR(N'取号失败：SysGetObjectPKId 返回 %d（SN=2CC68283E5FD），脚本中止（不写入空键）', 16, 1, @Rc);
        RETURN;
    END;

    INSERT INTO dbo.TemperatureDevice
        (SN, DeviceName, Floor, Location, Platform, IsActivity, CreateDate, ModifyDate,
         IsCancel, DeviceShortName, LocationNo, SupplierDeviceType, SysPKId)
    VALUES
        ('2CC68283E5FD', N'HD-9W_E5FD', 3, N'仓库A1', 'quectel', 1, GETDATE(), GETDATE(),
         0, N'HD-9W_E5FD', 5, N'HD-9W', @SysPKId);
END;

-- ---------------------------------------------------------------------
-- 2CC68283E96F → 3 楼 6 号槽 · A2 上料组（客户原位置：1号楼3楼A2上料组 · 资产号 MTC-C-1006）
-- ---------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM dbo.TemperatureDevice WHERE RTRIM(SN) = '2CC68283E96F')
BEGIN
    SET @Rc = 0;
    SET @SysPKId = '';

    EXEC @Rc = dbo.SysGetObjectPKId @ObjectId = '', @ObjectName = N'TemperatureDevice',
                                @PKID = @SysPKId OUTPUT;

    IF @Rc <> 0 OR LTRIM(RTRIM(ISNULL(@SysPKId, ''))) = ''
    BEGIN
        RAISERROR(N'取号失败：SysGetObjectPKId 返回 %d（SN=2CC68283E96F），脚本中止（不写入空键）', 16, 1, @Rc);
        RETURN;
    END;

    INSERT INTO dbo.TemperatureDevice
        (SN, DeviceName, Floor, Location, Platform, IsActivity, CreateDate, ModifyDate,
         IsCancel, DeviceShortName, LocationNo, SupplierDeviceType, SysPKId)
    VALUES
        ('2CC68283E96F', N'HD-9W_E96F', 3, N'A2 上料组', 'quectel', 1, GETDATE(), GETDATE(),
         0, N'HD-9W_E96F', 6, N'HD-9W', @SysPKId);
END;

-- ---------------------------------------------------------------------
-- 2CC68283E73F → 4 楼 3 号槽 · A4 仓库办公区（客户原位置：1号楼4楼A4仓库办公区 · 资产号 MTC-C-1008）
-- ---------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM dbo.TemperatureDevice WHERE RTRIM(SN) = '2CC68283E73F')
BEGIN
    SET @Rc = 0;
    SET @SysPKId = '';

    EXEC @Rc = dbo.SysGetObjectPKId @ObjectId = '', @ObjectName = N'TemperatureDevice',
                                @PKID = @SysPKId OUTPUT;

    IF @Rc <> 0 OR LTRIM(RTRIM(ISNULL(@SysPKId, ''))) = ''
    BEGIN
        RAISERROR(N'取号失败：SysGetObjectPKId 返回 %d（SN=2CC68283E73F），脚本中止（不写入空键）', 16, 1, @Rc);
        RETURN;
    END;

    INSERT INTO dbo.TemperatureDevice
        (SN, DeviceName, Floor, Location, Platform, IsActivity, CreateDate, ModifyDate,
         IsCancel, DeviceShortName, LocationNo, SupplierDeviceType, SysPKId)
    VALUES
        ('2CC68283E73F', N'HD-9W_E73F', 4, N'A4 仓库办公区', 'quectel', 1, GETDATE(), GETDATE(),
         0, N'HD-9W_E73F', 3, N'HD-9W', @SysPKId);
END;

-- ---------------------------------------------------------------------
-- 2CC68283E5F9 → 4 楼 5 号槽 · 仓库A1（客户原位置：1号楼4楼A1 · 资产号 MTC-C-1002）
-- ---------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM dbo.TemperatureDevice WHERE RTRIM(SN) = '2CC68283E5F9')
BEGIN
    SET @Rc = 0;
    SET @SysPKId = '';

    EXEC @Rc = dbo.SysGetObjectPKId @ObjectId = '', @ObjectName = N'TemperatureDevice',
                                @PKID = @SysPKId OUTPUT;

    IF @Rc <> 0 OR LTRIM(RTRIM(ISNULL(@SysPKId, ''))) = ''
    BEGIN
        RAISERROR(N'取号失败：SysGetObjectPKId 返回 %d（SN=2CC68283E5F9），脚本中止（不写入空键）', 16, 1, @Rc);
        RETURN;
    END;

    INSERT INTO dbo.TemperatureDevice
        (SN, DeviceName, Floor, Location, Platform, IsActivity, CreateDate, ModifyDate,
         IsCancel, DeviceShortName, LocationNo, SupplierDeviceType, SysPKId)
    VALUES
        ('2CC68283E5F9', N'HD-9W_E5F9', 4, N'仓库A1', 'quectel', 1, GETDATE(), GETDATE(),
         0, N'HD-9W_E5F9', 5, N'HD-9W', @SysPKId);
END;

-- ---------------------------------------------------------------------
-- 2CC68283E9FF → 4 楼 6 号槽 · A2 上料组（客户原位置：1号楼4楼A2上料组 · 资产号 MTC-C-1005）
-- ---------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM dbo.TemperatureDevice WHERE RTRIM(SN) = '2CC68283E9FF')
BEGIN
    SET @Rc = 0;
    SET @SysPKId = '';

    EXEC @Rc = dbo.SysGetObjectPKId @ObjectId = '', @ObjectName = N'TemperatureDevice',
                                @PKID = @SysPKId OUTPUT;

    IF @Rc <> 0 OR LTRIM(RTRIM(ISNULL(@SysPKId, ''))) = ''
    BEGIN
        RAISERROR(N'取号失败：SysGetObjectPKId 返回 %d（SN=2CC68283E9FF），脚本中止（不写入空键）', 16, 1, @Rc);
        RETURN;
    END;

    INSERT INTO dbo.TemperatureDevice
        (SN, DeviceName, Floor, Location, Platform, IsActivity, CreateDate, ModifyDate,
         IsCancel, DeviceShortName, LocationNo, SupplierDeviceType, SysPKId)
    VALUES
        ('2CC68283E9FF', N'HD-9W_E9FF', 4, N'A2 上料组', 'quectel', 1, GETDATE(), GETDATE(),
         0, N'HD-9W_E9FF', 6, N'HD-9W', @SysPKId);
END;

-- ---------------------------------------------------------------------
-- 2CC68283E65C → 5 楼 3 号槽 · A4 仓库办公区（客户原位置：1号楼5楼A4仓库办公区 · 资产号 MTC-C-1007）
-- ---------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM dbo.TemperatureDevice WHERE RTRIM(SN) = '2CC68283E65C')
BEGIN
    SET @Rc = 0;
    SET @SysPKId = '';

    EXEC @Rc = dbo.SysGetObjectPKId @ObjectId = '', @ObjectName = N'TemperatureDevice',
                                @PKID = @SysPKId OUTPUT;

    IF @Rc <> 0 OR LTRIM(RTRIM(ISNULL(@SysPKId, ''))) = ''
    BEGIN
        RAISERROR(N'取号失败：SysGetObjectPKId 返回 %d（SN=2CC68283E65C），脚本中止（不写入空键）', 16, 1, @Rc);
        RETURN;
    END;

    INSERT INTO dbo.TemperatureDevice
        (SN, DeviceName, Floor, Location, Platform, IsActivity, CreateDate, ModifyDate,
         IsCancel, DeviceShortName, LocationNo, SupplierDeviceType, SysPKId)
    VALUES
        ('2CC68283E65C', N'HD-9W_E65C', 5, N'A4 仓库办公区', 'quectel', 1, GETDATE(), GETDATE(),
         0, N'HD-9W_E65C', 3, N'HD-9W', @SysPKId);
END;

-- ---------------------------------------------------------------------
-- 2CC68283EC9F → 5 楼 5 号槽 · A2 仓库办公区（客户原位置：1号楼5楼A2仓库办公区 · 资产号 MTC-C-1001）
-- ---------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM dbo.TemperatureDevice WHERE RTRIM(SN) = '2CC68283EC9F')
BEGIN
    SET @Rc = 0;
    SET @SysPKId = '';

    EXEC @Rc = dbo.SysGetObjectPKId @ObjectId = '', @ObjectName = N'TemperatureDevice',
                                @PKID = @SysPKId OUTPUT;

    IF @Rc <> 0 OR LTRIM(RTRIM(ISNULL(@SysPKId, ''))) = ''
    BEGIN
        RAISERROR(N'取号失败：SysGetObjectPKId 返回 %d（SN=2CC68283EC9F），脚本中止（不写入空键）', 16, 1, @Rc);
        RETURN;
    END;

    INSERT INTO dbo.TemperatureDevice
        (SN, DeviceName, Floor, Location, Platform, IsActivity, CreateDate, ModifyDate,
         IsCancel, DeviceShortName, LocationNo, SupplierDeviceType, SysPKId)
    VALUES
        ('2CC68283EC9F', N'HD-9W_EC9F', 5, N'A2 仓库办公区', 'quectel', 1, GETDATE(), GETDATE(),
         0, N'HD-9W_EC9F', 5, N'HD-9W', @SysPKId);
END;

-- ---------------------------------------------------------------------
-- 2CC68283E689 → 5 楼 6 号槽 · A2 上料组（客户原位置：1号楼5楼A2上料组 · 资产号 MTC-C-1004）
-- ---------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM dbo.TemperatureDevice WHERE RTRIM(SN) = '2CC68283E689')
BEGIN
    SET @Rc = 0;
    SET @SysPKId = '';

    EXEC @Rc = dbo.SysGetObjectPKId @ObjectId = '', @ObjectName = N'TemperatureDevice',
                                @PKID = @SysPKId OUTPUT;

    IF @Rc <> 0 OR LTRIM(RTRIM(ISNULL(@SysPKId, ''))) = ''
    BEGIN
        RAISERROR(N'取号失败：SysGetObjectPKId 返回 %d（SN=2CC68283E689），脚本中止（不写入空键）', 16, 1, @Rc);
        RETURN;
    END;

    INSERT INTO dbo.TemperatureDevice
        (SN, DeviceName, Floor, Location, Platform, IsActivity, CreateDate, ModifyDate,
         IsCancel, DeviceShortName, LocationNo, SupplierDeviceType, SysPKId)
    VALUES
        ('2CC68283E689', N'HD-9W_E689', 5, N'A2 上料组', 'quectel', 1, GETDATE(), GETDATE(),
         0, N'HD-9W_E689', 6, N'HD-9W', @SysPKId);
END;

-- ---------------------------------------------------------------------
-- 2CC68283E664 → 7 楼 2 号槽 · A3 恒温房（客户原位置：1号楼7楼A3恒温房 · 资产号 MTC-C-1009）
-- ---------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM dbo.TemperatureDevice WHERE RTRIM(SN) = '2CC68283E664')
BEGIN
    SET @Rc = 0;
    SET @SysPKId = '';

    EXEC @Rc = dbo.SysGetObjectPKId @ObjectId = '', @ObjectName = N'TemperatureDevice',
                                @PKID = @SysPKId OUTPUT;

    IF @Rc <> 0 OR LTRIM(RTRIM(ISNULL(@SysPKId, ''))) = ''
    BEGIN
        RAISERROR(N'取号失败：SysGetObjectPKId 返回 %d（SN=2CC68283E664），脚本中止（不写入空键）', 16, 1, @Rc);
        RETURN;
    END;

    INSERT INTO dbo.TemperatureDevice
        (SN, DeviceName, Floor, Location, Platform, IsActivity, CreateDate, ModifyDate,
         IsCancel, DeviceShortName, LocationNo, SupplierDeviceType, SysPKId)
    VALUES
        ('2CC68283E664', N'HD-9W_E664', 7, N'A3 恒温房', 'quectel', 1, GETDATE(), GETDATE(),
         0, N'HD-9W_E664', 2, N'HD-9W', @SysPKId);
END;

-- =====================================================================
-- 槽位调整：现有 TV 仓库 3 → 4（保持在右翼，给 A4 腾出左翼位置）
-- =====================================================================

UPDATE dbo.TemperatureDevice
SET    LocationNo = 4,
       ModifyDate = GETDATE()
WHERE  RTRIM(SN) = 'C002202076A0'
  AND  Floor = 3
  AND  ISNULL(LocationNo, 0) = 3;

UPDATE dbo.TemperatureDevice
SET    LocationNo = 4,
       ModifyDate = GETDATE()
WHERE  RTRIM(SN) = 'C0022020768F'
  AND  Floor = 4
  AND  ISNULL(LocationNo, 0) = 3;

UPDATE dbo.TemperatureDevice
SET    LocationNo = 4,
       ModifyDate = GETDATE()
WHERE  RTRIM(SN) = 'C00220207679'
  AND  Floor = 5
  AND  ISNULL(LocationNo, 0) = 3;

-- 核对：3/4/5/7 楼按楼层 + 槽位列出
SELECT Floor, LocationNo, RTRIM(SN) AS SN, DeviceName, Location, Platform
FROM   dbo.TemperatureDevice
WHERE  Floor IN (3, 4, 5, 7) AND IsCancel = 0
ORDER  BY Floor, LocationNo;
