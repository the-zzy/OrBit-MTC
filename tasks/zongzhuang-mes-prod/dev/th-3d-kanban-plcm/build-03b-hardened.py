"""重建 03b：取**正式库当前定义**（含已发布的第一版新增段），
切掉旧新增段，换成加固后的版本（sql/03b-insert-block.sql）。

加固点：设备号列表先与台账求交集再拼串，
避免 #EpValue 设备很多时列表被 NVARCHAR(1000) 截断（截断会让 PLC 设备被静默丢掉）。

运行：.venv/Scripts/python.exe -I -X utf8 build-03b-hardened.py
"""
import difflib
import pathlib
import sys

base = pathlib.Path(__file__).resolve().parent
out = base / 'sql'
ROOT = base.parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from secret_env import load_env  # noqa: E402
import pymssql  # noqa: E402

cat = {}
for line in (ROOT / 'db' / 'catalog' / 'zongzhuang-mes-prod').read_text(encoding='utf-8').splitlines():
    line = line.strip()
    if '=' in line and not line.startswith('#'):
        k, v = line.split('=', 1)
        cat[k.strip()] = v.strip().strip("'\"")
cfg = load_env('zongzhuang-mes-prod')
conn = pymssql.connect(server=cfg.get('DB_HOST') or cat['HOST'],
                       port=int(cfg.get('DB_PORT') or 1433),
                       user=cfg.get('DB_USER', ''),
                       password=cfg.get('DB_PASSWORD', ''),
                       database=cat['DB'], as_dict=True, login_timeout=10, timeout=60)
cur = conn.cursor()
cur.execute("SELECT OBJECT_DEFINITION(OBJECT_ID('dbo.Interface_PLC_ValueSetAndGet')) AS d")
cur_def = cur.fetchone()['d']
conn.close()

baseline = (ROOT / 'var' / 'prod-interface-def.txt').read_text(encoding='utf-8')
block = (out / '03b-insert-block.sql').read_text(encoding='utf-8')


def strip_block(text):
    ls = text.splitlines()
    i0 = next(i for i, l in enumerate(ls) if '<<PLCM-PLUGIN-INSERT-BEGIN>>' in l)
    i1 = next(i for i, l in enumerate(ls) if '<<PLCM-PLUGIN-INSERT-END>>' in l)
    return '\n'.join(ls[:i0] + ls[i1 + 1:])


def code_only(t):
    r = []
    for l in t.replace('\r\n', '\n').split('\n'):
        s = l.strip()
        if not s or s.startswith('--'):
            continue
        r.append(' '.join(s.split()))
    return r


# 正式库当前定义切掉新增段后，必须与发布前基线一致
cur_stripped = strip_block(cur_def)
a, b = code_only(baseline), code_only(cur_stripped)
if a != b:
    print('!! 正式库当前定义切掉新增段后与基线不一致，差异：')
    for l in list(difflib.unified_diff(a, b, lineterm='', n=0))[:40]:
        print(l)
    sys.exit(1)
print('正式库当前定义切掉新增段后 == 发布前基线（逐行一致）')

anchor = "\t\t\tUPDATE dbo.EquipmentValue SET ReadValue=b.ReadValue ,EquipmentType=b.EquipmentType,UpdateTime=GETDATE()"
assert anchor in cur_stripped
newdef = cur_stripped.replace(anchor, block + anchor, 1)
assert newdef.count('<<PLCM-PLUGIN-INSERT-BEGIN>>') == 1
assert newdef.count('<<PLCM-PLUGIN-INSERT-END>>') == 1
newdef = newdef.replace('CREATE PROCEDURE [dbo].[Interface_PLC_ValueSetAndGet]',
                        'ALTER PROCEDURE [dbo].[Interface_PLC_ValueSetAndGet]', 1)
(out / '03b-Interface_PLC_ValueSetAndGet.sql').write_text(newdef, encoding='utf-8')
print('03b bytes:', len(newdef.encode('utf-8')), '| GO lines:',
      sum(1 for l in newdef.splitlines() if l.strip().upper() == 'GO'))
