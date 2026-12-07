-- =====================================================================
-- 需求 2：在 TPDD 温湿度插件（dbo.TemperatureDevice 台账）新增 5 台总装 PLCM 设备
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
-- 作用：台账新增 5 行，Platform = 'PLC'，SN = PLC 设备号。
--       插件拉取过程 dbo.APIBP_PLCEnvPull 按 Platform='PLC' 取数，
--       看板 dbo.WebAPI_THKanbanFlash 按 TemperatureDevice(Floor+LocationNo) 挂点、
--       按 TemperatureDeviceData 取最新一条，因此新增台账后看板即可查到该设备。
-- 影响：dbo.TemperatureDevice 新增 5 行（现有 6 行 → 11 行）。
-- 幂等与冲突处理（2026-12-07 审查后改）：
--   - 同 SN 已存在且配置（Platform/Floor/LocationNo）一致 → 跳过，不重复新增；
--   - 同 SN 已存在但配置不一致 → 直接报错中止，不覆盖既有行（原先是静默跳过）；
--   - 目标 (Floor, LocationNo) 已被其它启用设备占用 → 报错中止（同层槽位必须互异）；
--   - 脚本内不开事务，事务由执行器统一管理。
-- 前置顺序（先做前两步，再跑本文件）：
--   1) sql/02-THPlatform_ViewList.sql      —— 台账「数据来源平台」下拉新增 'PLC'
--   2) sql/02-UserCode-plc-device-type.sql —— 供应商设备类型新增 'PLCM 温湿度'
--   3) 本文件                              —— 台账新增 5 台设备
--   不做 1) 的话，插件界面下拉里选不到 'PLC'；不做 2) 的话，型号下拉选不到 'PLCM 温湿度'。
-- ⚠ LocationNo = 楼宇图槽位，必须现场确认后修改下面 @DevMap。
--   楼层按 dbo.Workcenter.WorkcenterDescription 推导：
--     Z301「TV总装 三楼1线」→ 3 楼；Z411「TV总装 四楼11线」→ 4 楼；
--     Z408「TV总线 四楼8线」→ 4 楼；Z508「TV总装 五楼8线」→ 5 楼；
--     Z507「TV总装 五楼7线」→ 5 楼。
--   看板每层槽位数：3/4/5 楼各 4 个（见 WebAPI_THKanbanFlash 的 n 定义）。
-- 回滚：02-tpdd-register-plc-devices-rollback.sql
-- =====================================================================
SET NOCOUNT ON;
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

DECLARE @DevMap TABLE (
    SN                 CHAR(12)       NOT NULL PRIMARY KEY,
    Floor              INT            NOT NULL,
    Location           NVARCHAR(400)  NOT NULL,
    LocationNo         INT            NULL,
    DeviceName         NVARCHAR(400)  NOT NULL,
    SupplierDeviceType NVARCHAR(200)  NULL
);

INSERT INTO @DevMap (SN, Floor, Location, LocationNo, DeviceName, SupplierDeviceType)
VALUES
    ('3007667',  3, N'TV总装 三楼1线 Z301',  1, N'三1线 温湿度 PLCM', N'PLCM 温湿度'),
    ('SZ4F1M',   4, N'TV总装 四楼11线 Z411', 1, N'四11线 温湿度 PLCM', N'PLCM 温湿度'),
    ('SZ4F8-1M', 4, N'TV总线 四楼8线 Z408',  2, N'四8线 温湿度 PLCM',  N'PLCM 温湿度'),
    ('SZ5F1M',   5, N'TV总装 五楼8线 Z508',  1, N'五8线 温湿度 PLCM',  N'PLCM 温湿度'),
    ('SZ5F7M',   5, N'TV总装 五楼7线 Z507',  2, N'五7线 温湿度 PLCM',  N'PLCM 温湿度');

-- 事务说明（2026-12-07 审查后改）：脚本内不再开事务。CATCH 里没有保存点的 ROLLBACK
-- 会把调用方整个事务回滚，事务统一由执行器管理。

DECLARE @Conflict NVARCHAR(1000) = N'';
DECLARE @Inserted INT = 0;

-- 1) 同 SN 已存在但配置不一致 → 直接报错，不静默跳过
SELECT @Conflict = @Conflict
     + N'台账已存在但配置不一致：SN=' + t.SN
     + N' 现有(Platform=' + ISNULL(t.Platform, N'') + N', Floor=' + ISNULL(CAST(t.Floor AS NVARCHAR(10)), N'-')
     + N', LocationNo=' + ISNULL(CAST(t.LocationNo AS NVARCHAR(10)), N'-') + N')；'
FROM   dbo.TemperatureDevice t WITH (NOLOCK)
INNER JOIN @DevMap d ON RTRIM(d.SN) = RTRIM(t.SN)
WHERE  ISNULL(t.Platform, N'1weilian') <> N'PLC'
   OR  ISNULL(t.Floor, -999) <> d.Floor
   OR  ISNULL(t.LocationNo, -999) <> d.LocationNo;

IF ISNULL(@Conflict, N'') <> N''
BEGIN
    RAISERROR(N'台账新增中止：%s 请先人工核对后再执行（脚本不覆盖既有行）', 16, 1, @Conflict);
    RETURN;
END;

-- 2) 槽位冲突校验：既有启用台账里，同层同槽位已被别的设备占用 → 报错
SELECT @Conflict = @Conflict
     + N'槽位冲突：' + CAST(t.Floor AS NVARCHAR(10)) + N' 楼 ' + CAST(t.LocationNo AS NVARCHAR(10))
     + N' 号已被 ' + RTRIM(t.SN) + N' 占用；'
FROM   dbo.TemperatureDevice t WITH (NOLOCK)
INNER JOIN @DevMap d ON d.Floor = t.Floor AND d.LocationNo = t.LocationNo
WHERE  t.IsActivity = 1 AND ISNULL(t.IsCancel, 0) = 0
  AND  RTRIM(t.SN) <> RTRIM(d.SN);

IF ISNULL(@Conflict, N'') <> N''
BEGIN
    RAISERROR(N'台账新增中止：%s 同层槽位必须互不重复', 16, 1, @Conflict);
    RETURN;
END;

-- 3) 新增（按 SN 幂等；已存在且配置一致 → 跳过）
INSERT INTO dbo.TemperatureDevice
    (SN, DeviceName, Floor, Location, Platform, IsActivity, CreateDate, ModifyDate,
     IsCancel, DeviceShortName, LocationNo, SupplierDeviceType)
SELECT RTRIM(d.SN), d.DeviceName, d.Floor, d.Location, 'PLC', 1, GETDATE(), GETDATE(),
       0, d.DeviceName, d.LocationNo, d.SupplierDeviceType
FROM   @DevMap d
WHERE  NOT EXISTS (SELECT 1 FROM dbo.TemperatureDevice t WITH (NOLOCK) WHERE RTRIM(t.SN) = RTRIM(d.SN));

SET @Inserted = @@ROWCOUNT;

SELECT @Inserted AS InsertedRows;

-- 4) 复核：五台设备的最终台账行（新增 + 已存在的一并列出，逐项对照 @DevMap）
SELECT t.SN, t.DeviceName, t.Floor, t.Location, t.LocationNo, t.Platform,
       t.IsActivity, t.IsCancel, t.SupplierDeviceType, t.ModifyDate,
       CASE WHEN RTRIM(t.SN) IN (SELECT RTRIM(d.SN) FROM @DevMap d) THEN '本批设备' ELSE '其它来源' END AS BatchFlag
FROM   dbo.TemperatureDevice t WITH (NOLOCK)
WHERE  ISNULL(t.Platform, N'1weilian') = N'PLC'
ORDER BY t.Floor, t.LocationNo, t.SN;
GO
