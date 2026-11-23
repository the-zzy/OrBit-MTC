import csv, sys
from pathlib import Path
from collections import defaultdict

import pymssql

try:
    sys.stdout.reconfigure(encoding='utf-8')
except Exception:
    pass

HERE = Path(__file__).resolve().parent
ROOT = HERE
for _p in range(6):
    if (ROOT / 'db' / 'catalog').exists():
        break
    ROOT = ROOT.parent
CSV = ROOT / 'var' / 'plan_excel.csv'
CSV.parent.mkdir(parents=True, exist_ok=True)
XLSX = sorted(HERE.parent.glob('*.xlsx'))[0]
if not CSV.exists():
    import subprocess
    import sys as _sys
    subprocess.run([_sys.executable, '-I', str(HERE / 'xlsx_dump.py'), str(XLSX), str(CSV)], check=True)


def read_env(path):
    vals = {}
    for line in path.read_text(encoding='utf-8').splitlines():
        line = line.strip()
        if not line or line.startswith('#') or '=' not in line:
            continue
        k, v = line.split('=', 1)
        vals[k.strip()] = v.strip().strip('\'"')
    return vals


SOURCE = 'jiban-mes-prod'
cat = read_env(ROOT / 'db' / 'catalog' / SOURCE)
sec = read_env(ROOT / 'secrets' / f'{SOURCE}.env')
conn = pymssql.connect(server=sec.get('DB_HOST') or cat.get('HOST', ''),
                       port=int(sec.get('DB_PORT') or 1433),
                       user=sec.get('DB_USER', ''), password=sec.get('DB_PASSWORD', ''),
                       database=cat.get('DB', ''), login_timeout=10, timeout=180, as_dict=True)
cur = conn.cursor()

rows = list(csv.DictReader(open(CSV, encoding='utf-8-sig')))
ex_prd = defaultdict(float)
ex_day = defaultdict(float)
ex_rows = 0
for r in rows:
    try:
        q = float(r['qty'])
    except ValueError:
        continue
    ex_prd[r['prdname'].strip()] += q
    ex_day[r['date']] += q
    ex_rows += 1

cur.execute('SELECT i.MOScheduleName, i.MOScheduleDate, i.WorkcenterName, i.MOScheduleQty, '
            'm.MOName, p.prdname AS prd FROM dbo.MOScheduleItem i '
            'JOIN dbo.MO m ON m.MOId = i.MOId LEFT JOIN dbo.Product p ON p.ProductId = m.ProductId '
            'WHERE i.MOScheduleDate >= %s AND i.MOScheduleDate < %s', ('2026-11-01', '2026-12-01'))
allrows = cur.fetchall()

batch = defaultdict(list)
for r in allrows:
    batch[r['MOScheduleName']].append(r)
print('[A] MES schedule batches covering 2026-11 (rows):')
for b, rs in sorted(batch.items(), key=lambda kv: min(str(x['MOScheduleDate'])[:10] for x in kv[1])):
    ds = sorted({str(x['MOScheduleDate'])[:10] for x in rs})
    print('   %-22s rows=%4d  dates %s .. %s' % (b, len(rs), ds[0], ds[-1]))

wo_batch = defaultdict(set)
for r in allrows:
    wo_batch[(r['MOName'] or '').strip()].add(r['MOScheduleName'])
dup = sum(1 for v in wo_batch.values() if len(v) > 1)
print('\n[B] workorders appearing in more than one batch: %d / %d' % (dup, len(wo_batch)))

mes_prd = defaultdict(float)
for r in allrows:
    if r['prd']:
        mes_prd[r['prd'].strip()] += float(r['MOScheduleQty'] or 0)
common = set(ex_prd) & set(mes_prd)
print('[C] models: excel=%d mes=%d common=%d' % (len(ex_prd), len(mes_prd), len(common)))
top = sorted(common, key=lambda p: -(ex_prd[p] + mes_prd[p]))[:10]
print('    top common models (excel / mes qty):')
for p in top:
    print('      %-16s excel=%9.0f  mes=%9.0f' % (p, ex_prd[p], mes_prd[p]))

print('\n[D] forward coverage (daily totals, excel vs MES):')
mes_day = defaultdict(float)
for r in allrows:
    mes_day[str(r['MOScheduleDate'])[:10]] += float(r['MOScheduleQty'] or 0)
for d in sorted(ex_day):
    if d < '2026-11-20':
        continue
    print('   %s  excel=%9.0f  mes=%9.0f' % (d, ex_day[d], mes_day.get(d, 0)))

print('\n[E] MES schedule max date in table:')
cur.execute('SELECT MAX(MOScheduleDate) AS mx, MIN(MOScheduleDate) AS mn FROM dbo.MOScheduleItem')
r = cur.fetchone()
print('   ', r['mn'], '..', r['mx'])
conn.close()
