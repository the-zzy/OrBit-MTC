"""生成第二批（取数过程 + 采集入口）发布文件。

运行：.venv/Scripts/python.exe -I -X utf8 build-batch2.py

产出（tasks/zongzhuang-mes-prod/dev/th-3d-kanban-plcm/sql/ 下）：
  03a-APIBP_PLCEnvPull.sql              新建过程：PLC 温湿度 → 插件温湿度明细表
  03b-Interface_PLC_ValueSetAndGet.sql  修改核心采集过程：注入调用 03a 的新增段
  03b-Interface_PLC_ValueSetAndGet-restore.sql  回滚：把核心过程原样 ALTER 回去
"""
import re
import pathlib

base = pathlib.Path(__file__).resolve().parent
out = base / 'sql'
prod_def_path = base.parents[3] / 'var' / 'prod-interface-def.txt'

# ---------- 03a ----------
src = (out / '02-APIBP_PLCEnvPull.sql').read_text(encoding='utf-8')

old_hdr = """    @I_DeviceList   VARCHAR(500)  = '',     -- 本次处理的设备号，逗号分隔；空 = 台账里全部启用的 PLC 设备
    @I_ReturnMessage NVARCHAR(MAX) = N'' OUTPUT"""
new_hdr = """    @I_DeviceList   VARCHAR(500)  = '',     -- 本次处理的设备号，逗号分隔；空 = 台账里全部启用的 PLC 设备
    @I_StateLookbackHours INT      = 24,    -- 告警状态链回看小时数（实时模式用）
    @I_ReturnMessage NVARCHAR(MAX) = N'' OUTPUT"""
assert old_hdr in src
src = src.replace(old_hdr, new_hdr)

old_t = """        DECLARE @TLo DECIMAL(6,1) = 18, @THi DECIMAL(6,1) = 28;
        DECLARE @HLo DECIMAL(6,1) = 40, @HHi DECIMAL(6,1) = 70;
        DECLARE @sep INT = 0;

        SET @sep = CHARINDEX(N'-', @StdT);
        IF @sep > 1
        BEGIN
            SET @TLo = ISNULL(TRY_CONVERT(DECIMAL(6,1), LEFT(@StdT, @sep - 1)), 18);
            SET @THi = ISNULL(TRY_CONVERT(DECIMAL(6,1), REPLACE(SUBSTRING(@StdT, @sep + 1, 20), N'℃', N'')), 28);
        END;

        SET @sep = CHARINDEX(N'-', @StdH);
        IF @sep > 1
        BEGIN
            SET @HLo = ISNULL(TRY_CONVERT(DECIMAL(6,1), LEFT(@StdH, @sep - 1)), 40);
            SET @HHi = ISNULL(TRY_CONVERT(DECIMAL(6,1), REPLACE(SUBSTRING(@StdH, @sep + 1, 20), N'%', N'')), 70);
        END;
"""
new_t = """        DECLARE @TLo DECIMAL(6,1) = 18, @THi DECIMAL(6,1) = 28;
        DECLARE @HLo DECIMAL(6,1) = 40, @HHi DECIMAL(6,1) = 70;
        DECLARE @sep INT = 0;
        DECLARE @TLoRaw DECIMAL(6,1) = NULL, @THiRaw DECIMAL(6,1) = NULL;
        DECLARE @HLoRaw DECIMAL(6,1) = NULL, @HHiRaw DECIMAL(6,1) = NULL;

        -- 参数存在但解析不出来时必须报错，不再静默回落成默认阈值：
        -- 静默回落会把「阈值配置写错」伪装成「阈值正常」，现场看不出来。
        SET @sep = CHARINDEX(N'-', @StdT);
        IF @sep > 1
        BEGIN
            SET @TLoRaw = TRY_CONVERT(DECIMAL(6,1), LEFT(@StdT, @sep - 1));
            SET @THiRaw = TRY_CONVERT(DECIMAL(6,1), REPLACE(SUBSTRING(@StdT, @sep + 1, 20), N'℃', N''));
        END;

        IF @sep > 1 AND (@TLoRaw IS NULL OR @THiRaw IS NULL)
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:阈值参数 [TH Monitor PLC StdTemperature] 格式非法：' + @StdT
                                 + N'，应为「下限-上限」（如 18-28 或 18-28℃）';
            RETURN -1;
        END;
        IF @TLoRaw IS NOT NULL AND @THiRaw IS NOT NULL
        BEGIN
            SET @TLo = @TLoRaw;
            SET @THi = @THiRaw;
        END;

        SET @sep = CHARINDEX(N'-', @StdH);
        IF @sep > 1
        BEGIN
            SET @HLoRaw = TRY_CONVERT(DECIMAL(6,1), LEFT(@StdH, @sep - 1));
            SET @HHiRaw = TRY_CONVERT(DECIMAL(6,1), REPLACE(SUBSTRING(@StdH, @sep + 1, 20), N'%', N''));
        END;

        IF @sep > 1 AND (@HLoRaw IS NULL OR @HHiRaw IS NULL)
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:阈值参数 [TH Monitor PLC StdHumidity] 格式非法：' + @StdH
                                 + N'，应为「下限-上限」（如 40-70 或 40-70%）';
            RETURN -1;
        END;
        IF @HLoRaw IS NOT NULL AND @HHiRaw IS NOT NULL
        BEGIN
            SET @HLo = @HLoRaw;
            SET @HHi = @HHiRaw;
        END;
"""
assert old_t in src
src = src.replace(old_t, new_t)

old_win = """        DECLARE @EndTime   DATETIME = ISNULL(@I_EndTime, GETDATE());
        DECLARE @BeginTime DATETIME = DATEADD(DAY, -ISNULL(@I_LookbackDays, 0), @EndTime);"""
new_win = """        DECLARE @EndTime    DATETIME = ISNULL(@I_EndTime, GETDATE());
        DECLARE @BeginTime  DATETIME = DATEADD(DAY, -ISNULL(@I_LookbackDays, 0), @EndTime);
        -- 告警状态链回看窗口：历史模式用 @BeginTime（天级）；
        -- 实时模式用 @StateBegin（小时级，默认 24 小时）——
        -- 实时调用不该每次都把整个 7 天窗口全扫一遍。
        DECLARE @StateBegin DATETIME = CASE WHEN ISNULL(@I_HistoryMode, 0) = 1
                                             THEN @BeginTime
                                             ELSE DATEADD(HOUR, -ISNULL(@I_StateLookbackHours, 24), @EndTime) END;"""
assert old_win in src
src = src.replace(old_win, new_win)

old_state_where = """            WHERE  d.RecordDate >= @BeginTime AND d.RecordDate <= @EndTime"""
new_state_where = """            WHERE  d.RecordDate >= @StateBegin AND d.RecordDate <= @EndTime"""
assert old_state_where in src
src = src.replace(old_state_where, new_state_where)

old_ne = """          AND NOT EXISTS (
              SELECT 1 FROM dbo.TemperatureDeviceData d WITH (NOLOCK)
              WHERE RTRIM(d.sn) = RTRIM(u.SN) AND d.RecordDate = u.RecordDate);"""
new_ne = """          AND NOT EXISTS (
              SELECT 1 FROM dbo.TemperatureDeviceData d WITH (UPDLOCK, HOLDLOCK)
              WHERE RTRIM(d.sn) = RTRIM(u.SN) AND d.RecordDate = u.RecordDate);"""
assert old_ne in src
src = src.replace(old_ne, new_ne)

old_nw = """        WHERE NOT EXISTS (
            SELECT 1 FROM dbo.TemperatureDeviceDataWarn d WITH (NOLOCK)
            WHERE RTRIM(d.SN) = RTRIM(w.sn) AND d.WrId = w.WrId AND d.RecordDate = w.RecordDate);"""
new_nw = """        WHERE NOT EXISTS (
            SELECT 1 FROM dbo.TemperatureDeviceDataWarn d WITH (UPDLOCK, HOLDLOCK)
            WHERE RTRIM(d.SN) = RTRIM(w.sn) AND d.WrId = w.WrId AND d.RecordDate = w.RecordDate);"""
assert src.count(old_nw) == 2
src = src.replace(old_nw, new_nw)

old_msg = """                             + N'；窗口 ' + CONVERT(NVARCHAR(19), @BeginTime, 120) + N' ~ ' + CONVERT(NVARCHAR(19), @EndTime, 120)"""
new_msg = """                             + N'；窗口 ' + CONVERT(NVARCHAR(19), @BeginTime, 120) + N' ~ ' + CONVERT(NVARCHAR(19), @EndTime, 120)
                             + N'；状态链回看 ' + CONVERT(NVARCHAR(19), @StateBegin, 120)"""
assert old_msg in src
src = src.replace(old_msg, new_msg)

(out / '03a-APIBP_PLCEnvPull.sql').write_text(src, encoding='utf-8')

# ---------- 03b / 回滚 ----------
prod = prod_def_path.read_text(encoding='utf-8')
draft = (out / '02-Interface_PLC_ValueSetAndGet.sql').read_text(encoding='utf-8')
lines = draft.splitlines()
i0 = next(i for i, l in enumerate(lines) if '-- <<PLCM-PLUGIN-INSERT-BEGIN>>' in l)
i1 = next(i for i, l in enumerate(lines) if '-- <<PLCM-PLUGIN-INSERT-END>>' in l)
block = '\n'.join(lines[i0:i1 + 1])
anchor = "\t\t\tUPDATE dbo.EquipmentValue SET ReadValue=b.ReadValue ,EquipmentType=b.EquipmentType,UpdateTime=GETDATE()"
assert anchor in prod, 'anchor not found in prod definition'
newdef = prod.replace(anchor, block + "\n" + anchor, 1)
assert '<<PLCM-PLUGIN-INSERT-BEGIN>>' in newdef
newdef = newdef.replace('CREATE PROCEDURE [dbo].[Interface_PLC_ValueSetAndGet]',
                        'ALTER PROCEDURE [dbo].[Interface_PLC_ValueSetAndGet]', 1)
(out / '03b-Interface_PLC_ValueSetAndGet.sql').write_text(newdef, encoding='utf-8')

restore = prod.replace('CREATE PROCEDURE [dbo].[Interface_PLC_ValueSetAndGet]',
                        'ALTER PROCEDURE [dbo].[Interface_PLC_ValueSetAndGet]', 1)
(out / '03b-Interface_PLC_ValueSetAndGet-restore.sql').write_text(restore, encoding='utf-8')

for f in ['03a-APIBP_PLCEnvPull.sql', '03b-Interface_PLC_ValueSetAndGet.sql',
          '03b-Interface_PLC_ValueSetAndGet-restore.sql']:
    t = (out / f).read_text(encoding='utf-8')
    gos = [l for l in t.splitlines() if l.strip().upper() == 'GO']
    print(f, '| GO lines:', len(gos), '| bytes:', len(t.encode('utf-8')))
