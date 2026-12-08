"""解析采集上传报文（T_Download_Log 的 JSONStr），看各设备的读回结果。

看三件事：
1. 上传报文里有没有这 5 台 PLCM
2. 它们的 D12/D14 有没有回值，ReadOkOrNg 是不是 true
3. ReadMsg 报的什么错

运行：.venv/Scripts/python.exe -I -X utf8 inspect-upload-json.py
"""
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parents[4]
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


TARGET = {'3007667', 'SZ4F1M', 'SZ4F8-1M', 'SZ5F1M', 'SZ5F7M', 'YN00000'}

conn = connect('zongzhuang-mes-prod')
cur = conn.cursor()
cur.execute("""SELECT TOP 6 CreateTime, ItemName, JSONStr FROM dbo.T_Download_Log
               WHERE TypeId='2' AND CreateTime >= '2026-12-06'
               ORDER BY CreateTime DESC""")
rows = cur.fetchall()
conn.close()
print('最近上传批次:', [(str(r['CreateTime']), r['ItemName']) for r in rows])
print()

for r in rows:
    ts = r['CreateTime']
    print(f'=== 批次 {ts} ItemName={r["ItemName"]} JSONLen={len(r["JSONStr"])}')
    try:
        arr = json.loads(r['JSONStr'])
    except Exception as e:
        print('  JSON 解析失败:', e)
        continue
    devs = {}
    for item in arr:
        en = item.get('EquipmentNumber')
        devs.setdefault(en, []).append(item)
    print(f'  报文里设备数: {len(devs)}')
    hit = sorted(set(devs) & TARGET)
    print(f'  命中目标设备: {hit}')
    for en in hit:
        it = devs[en][0]
        print(f'  -- {en}  Ip={it.get("Ip")}  varType={it.get("varType")}  address={it.get("address")}')
        for ci in (it.get('plcConfigItems') or []):
            addr = ci.get('address')
            if addr in ('D12', 'D14', 'D2'):
                print(f'       {addr}: upValue={ci.get("upValue")!r} '
                      f'ReadOkOrNg={ci.get("ReadOkOrNg")!r} ReadMsg={ci.get("ReadMsg")!r}')
    print()
