"""看上传报文里某个 PLCM 设备的完整结构（plcConfigItems 内容）。

运行：.venv/Scripts/python.exe -I -X utf8 inspect-upload-json2.py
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


cfg = load_env('zongzhuang-mes-prod')
cat = catalog('zongzhuang-mes-prod')
conn = pymssql.connect(server=cfg.get('DB_HOST') or cat['HOST'],
                       port=int(cfg.get('DB_PORT') or 1433),
                       user=cfg.get('DB_USER', ''),
                       password=cfg.get('DB_PASSWORD', ''),
                       database=cat['DB'], as_dict=True, login_timeout=10, timeout=120)
cur = conn.cursor()
cur.execute("""SELECT TOP 1 CreateTime, JSONStr FROM dbo.T_Download_Log
               WHERE TypeId='2' AND CreateTime >= '2026-12-08 08:00:00'
               ORDER BY CreateTime DESC""")
row = cur.fetchone()
conn.close()

arr = json.loads(row['JSONStr'])
for item in arr:
    en = item.get('EquipmentNumber')
    if en in ('3007667', 'YN00000'):
        print(f'=== {en} 顶层键: {list(item.keys())}')
        for k, v in item.items():
            if k == 'plcConfigItems':
                print(f'   plcConfigItems: 类型={type(v).__name__} 长度={len(v) if hasattr(v,"__len__") else "?"}')
                if isinstance(v, str):
                    print('     内容(前 1200 字):', v[:1200])
                else:
                    print('     内容:', json.dumps(v, ensure_ascii=False)[:1200])
            else:
                print(f'   {k} = {v!r}')
        print()
