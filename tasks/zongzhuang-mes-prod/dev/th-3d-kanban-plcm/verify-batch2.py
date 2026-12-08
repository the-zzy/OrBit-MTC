"""第二批发布前验证：
1) 正式库只读核对 TemperatureDeviceDataWarn 列名与索引（脚本里用到的列是否都存在）
2) 总装测试库 SET PARSEONLY 语法验证 03a / 03b（不建对象、不改数据）

运行：.venv/Scripts/python.exe -I -X utf8 verify-batch2.py
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / 'scripts'))
from secret_env import load_env  # noqa: E402
import pymssql  # noqa: E402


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
                           as_dict=True, login_timeout=10, timeout=120)


def split_batches(sql):
    return [b for b in re.split(r'(?im)^\s*GO\s*$', sql) if b.strip()]


base = Path(__file__).resolve().parent
files = ['sql/03a-APIBP_PLCEnvPull.sql',
         'sql/03b-Interface_PLC_ValueSetAndGet.sql',
         'sql/03b-Interface_PLC_ValueSetAndGet-restore.sql']

# ---------- 1. 正式库列名核对 ----------
conn = connect('zongzhuang-mes-prod')
cur = conn.cursor()
cur.execute("""SELECT c.name AS ColName FROM sys.columns c
               WHERE c.object_id = OBJECT_ID('dbo.TemperatureDeviceDataWarn')""")
have = {r['ColName'] for r in cur.fetchall()}
need = {'TemperatureDeviceDataWarnId', 'SN', 'DeviceName', 'WrId', 'WrData',
        'WarnContent', 'RecordDate', 'CreateDate'}
print('warn 列缺失:', sorted(need - have) or '无')

cur.execute("""SELECT c.name AS ColName FROM sys.columns c
               WHERE c.object_id = OBJECT_ID('dbo.TemperatureDeviceData')""")
have2 = {r['ColName'] for r in cur.fetchall()}
need2 = {'TemperatureDeviceDataID', 'sn', 'ClientId', 'deviceName', 'status', 'deviceTypes',
         'electricity', 'StdTemperature', 'temperature', 'StdHumidity', 'humidity',
         'formaldehyde', 'tvoc', 'pm25', 'pm10', 'pm100', 'carbonDioxide', 'ammonia',
         'light', 'pressure', 'ph', 'do1', 'do2', 'warning', 'di1', 'di2',
         'RecordDate', 'CreateTime'}
print('detail 列缺失:', sorted(need2 - have2) or '无')

cur.execute("""SELECT i.name AS IndexName, i.is_unique, c.name AS ColName
               FROM sys.indexes i
               JOIN sys.index_columns ic ON ic.object_id=i.object_id AND ic.index_id=i.index_id
               JOIN sys.columns c ON c.object_id=i.object_id AND c.column_id=ic.column_id
               WHERE i.object_id IN (OBJECT_ID('dbo.TemperatureDeviceData'),
                                     OBJECT_ID('dbo.TemperatureDeviceDataWarn'))
                 AND ic.key_ordinal > 0
               ORDER BY i.name, ic.key_ordinal""")
for r in cur.fetchall():
    print('  idx:', r['IndexName'], 'unique=', r['is_unique'], r['ColName'])
conn.close()

# ---------- 2. 测试库 PARSEONLY 语法验证 ----------
conn = connect('zongzhuang-mes-test')
cur = conn.cursor()
for f in files:
    sql = (base / f).read_text(encoding='utf-8-sig')
    batches = split_batches(sql)
    ok = True
    for i, b in enumerate(batches, 1):
        # PARSEONLY 必须单独开会话开关：不能与批次拼在一起，
        # 否则 ALTER PROCEDURE 不再是本批第一条语句，报 "Incorrect syntax near ';'"。
        cur.execute('SET PARSEONLY ON')
        try:
            cur.execute(b)
        except Exception as e:
            msg = str(e)
            if 'no resultset' in msg.lower() or 'Statement not executed' in msg:
                pass                      # 纯 DDL 批次没有结果集，属正常
            else:
                ok = False
                print(f'  {f} 批次{i} 语法错误: {msg}')
        finally:
            try:
                cur.execute('SET PARSEONLY OFF')
            except Exception:
                pass
        if not ok:
            break
    print(f'{f}: {"语法通过" if ok else "语法不通过"}（{len(batches)} 批次）')
conn.close()
