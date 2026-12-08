"""在总装测试库验证「每轮采集 → 明细表自增一行」。

步骤：
1. 部署 03a（新建 dbo.APIBP_PLCEnvPull）到测试库
2. 插一条测试台账行：SZ4F1M，Platform='PLC'（测试库该设备有 D12/D14 点位）
3. 第 1 轮：调 APIBP_PLCEnvPull 实时模式 → 期望明细表新增 1 行
4. 把点位 UpdateTime 改成新值（模拟一次新的采集上传）→ 第 2 轮调 → 期望再新增 1 行
5. 清理：删测试台账行 + 测试明细行

运行：.venv/Scripts/python.exe -I -X utf8 verify-autoincrement.py
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / 'scripts'))
from secret_env import load_env  # noqa: E402
import pymssql  # noqa: E402

BASE = pathlib.Path(__file__).resolve().parent


def catalog(name):
    d = {}
    for line in (ROOT / 'db' / 'catalog' / name).read_text(encoding='utf-8').splitlines():
        line = line.strip()
        if '=' in line and not line.startswith('#'):
            k, v = line.split('=', 1)
            d[k.strip()] = v.strip().strip("'\"")
    return d


def connect(env_name):
    cfg = load_env(env_name)
    cat = catalog(env_name)
    return pymssql.connect(server=cfg.get('DB_HOST') or cat['HOST'],
                           port=int(cfg.get('DB_PORT') or 1433),
                           user=cfg.get('DB_USER', ''),
                           password=cfg.get('DB_PASSWORD', ''),
                           database=cat['DB'],
                           as_dict=True, login_timeout=10, timeout=180)


def split_batches(sql):
    return [b for b in re.split(r'(?im)^\s*GO\s*$', sql) if b.strip()]


conn = connect('zongzhuang-mes-test')
cur = conn.cursor()

# --- 1. 部署 03a 到测试库 ---
sql = (BASE / 'sql' / '03a-APIBP_PLCEnvPull.sql').read_text(encoding='utf-8-sig')
for i, b in enumerate(split_batches(sql), 1):
    cur.execute(b)
    print(f'部署 03a 批次{i} 完成')
conn.commit()

# --- 2. 测试台账行 ---
cur.execute("""IF NOT EXISTS (SELECT 1 FROM dbo.TemperatureDevice WHERE SN='SZ4F1M')
BEGIN
    DECLARE @pk CHAR(12)='';
    EXEC dbo.SysGetObjectPKId @ObjectId='', @ObjectName=N'TemperatureDevice', @PKID=@pk OUTPUT;
    INSERT INTO dbo.TemperatureDevice
        (SN, DeviceName, Floor, Location, Platform, IsActivity, CreateDate, ModifyDate,
         IsCancel, DeviceShortName, LocationNo, SupplierDeviceType, SysPKId)
    VALUES ('SZ4F1M', N'测试四11线 温湿度 PLCM', 4, N'测试 四楼11线 Z411', 'PLC', 1,
            GETDATE(), GETDATE(), 0, N'测试四11线 温湿度 PLCM', 1, N'PLCM 温湿度', @pk);
END""")
cur.execute("""SELECT COUNT(*) C FROM dbo.TemperatureDevice
               WHERE SN='SZ4F1M' AND Platform='PLC' AND IsActivity=1 AND IsCancel=0""")
print('测试台账行数:', cur.fetchone()['C'])
conn.commit()


def pull_round(tag):
    cur.execute("""
DECLARE @msg NVARCHAR(MAX)=N'';
DECLARE @rc INT;
DECLARE @et DATETIME = GETDATE();
EXEC @rc = dbo.APIBP_PLCEnvPull @I_EndTime=@et, @I_HistoryMode=0,
     @I_DeviceList=N'SZ4F1M', @I_ReturnMessage=@msg OUTPUT;
SELECT @rc AS Rc, @msg AS Msg;
""")
    while True:
        if cur.description:
            for r in cur.fetchall():
                print(f'  [{tag}] Rc={r["Rc"]} {r["Msg"]}')
        if not cur.nextset():
            break
    conn.commit()


def count():
    cur.execute("""SELECT COUNT(*) C, MAX(RecordDate) LastRec FROM dbo.TemperatureDeviceData
                   WHERE ClientId='PLC' AND RTRIM(sn)='SZ4F1M'""")
    return cur.fetchone()


# --- 3. 第 1 轮 ---
print('\n第 1 轮（点位 UpdateTime 为原值）:')
pull_round('round1')
print('  明细行:', count())

# --- 4. 模拟一次新的采集上传：点位 UpdateTime 前进 ---
cur.execute("""UPDATE i SET i.UpdateTime = DATEADD(MINUTE, 5, GETDATE())
FROM dbo.PLC_ReadAndWriteItem i
INNER JOIN dbo.PLC_ReadAndWrite m ON m.PLC_ReadAndWriteId=i.PLC_ReadAndWriteId
WHERE m.EquipmentNumber='SZ4F1M' AND i.AddressRW IN ('D12','D14')""")
conn.commit()
cur.execute("""SELECT MAX(i.UpdateTime) T FROM dbo.PLC_ReadAndWriteItem i
               INNER JOIN dbo.PLC_ReadAndWrite m ON m.PLC_ReadAndWriteId=i.PLC_ReadAndWriteId
               WHERE m.EquipmentNumber='SZ4F1M'""")
print('\n第 2 轮（模拟新采集，点位 UpdateTime 已前进到', cur.fetchone()['T'], '）:')
pull_round('round2')
print('  明细行:', count())

# 第 3 轮：不动点位，验证幂等（不应新增）
print('\n第 3 轮（点位不变，验证幂等）:')
pull_round('round3')
print('  明细行:', count())

# --- 5. 清理 ---
cur.execute("""DELETE FROM dbo.TemperatureDeviceData WHERE ClientId='PLC' AND RTRIM(sn)='SZ4F1M'""")
cur.execute("""DELETE FROM dbo.TemperatureDeviceDataWarn WHERE RTRIM(SN)='SZ4F1M'""")
cur.execute("""DELETE FROM dbo.TemperatureDevice WHERE SN='SZ4F1M' AND Platform='PLC'""")
conn.commit()
cur.execute("""SELECT (SELECT COUNT(*) FROM dbo.TemperatureDevice WHERE SN='SZ4F1M') 台账,
                      (SELECT COUNT(*) FROM dbo.TemperatureDeviceData WHERE ClientId='PLC') 明细""")
print('\n清理后:', cur.fetchone())
conn.close()
