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
                       database=cat.get('DB', ''), login_timeout=10, timeout=120, as_dict=True)
cur = conn.cursor()

rows = list(csv.DictReader(open(CSV, encoding='utf-8-sig')))
by_wo = defaultdict(list)
for r in rows:
    by_wo[r['workorder']].append(r)

wo_list = sorted({r['workorder'] for r in rows if r['workorder'].isdigit()})
mons = [w.zfill(12) for w in wo_list]

mo = {}
B = 400
for i in range(0, len(mons), B):
    chunk = mons[i:i + B]
    cur.execute('SELECT MOId, MOName, ProductId FROM dbo.MO WHERE MOName IN (%s)'
                % ','.join(['%s'] * len(chunk)), chunk)
    for r in cur.fetchall():
        mo[r['MOName']] = r

sched = defaultdict(list)
mo_ids = [r['MOId'] for r in mo.values()]
B = 400
for i in range(0, len(mo_ids), B):
    chunk = mo_ids[i:i + B]
    q = ('SELECT i.MOId, i.MOScheduleDate, i.WorkcenterName, i.MOScheduleQty, i.MOScheduleName, i.Side '
         'FROM dbo.MOScheduleItem i WHERE i.MOId IN (%s) AND i.MOScheduleDate >= %s AND i.MOScheduleDate <= %s'
         % (','.join(['%s'] * len(chunk)), '%s', '%s'))
    cur.execute(q, chunk + ['2026-11-01', '2026-12-20'])
    for r in cur.fetchall():
        sched[r['MOId']].append(r)

shown = 0
for w in wo_list:
    m = mo.get(w.zfill(12))
    if not m:
        continue
    s = sched.get(m['MOId'], [])
    if not s:
        continue
    print('=' * 100)
    print('workorder %s (MES %s) prd=%s' % (w, m['MOName'], m['ProductId']))
    print('  EXCEL (date, line, qty, status, batch):')
    for r in sorted(by_wo[w], key=lambda x: x['date']):
        print('    ', r['date'], r['line'], r['qty'], r['status'], r['batch_qty'])
    print('  MES schedule (date, line, qty, batch, side):')
    for r in sorted(s, key=lambda x: str(x['MOScheduleDate'])):
        print('    ', r['MOScheduleDate'], r['WorkcenterName'], r['MOScheduleQty'], r['MOScheduleName'], r['Side'])
    shown += 1
    if shown >= 6:
        break

# aggregate view: per excel date, excel qty vs MES qty for the same workorders
ex_by_date = defaultdict(float)
for r in rows:
    try:
        ex_by_date[r['date']] += float(r['qty'])
    except ValueError:
        pass
mes_by_date = defaultdict(float)
mes_by_date_line = defaultdict(float)
for moid, s in sched.items():
    for r in s:
        d = str(r['MOScheduleDate'])[:10]
        mes_by_date[d] += float(r['MOScheduleQty'] or 0)
        mes_by_date_line[(d, (r['WorkcenterName'] or '').strip())] += float(r['MOScheduleQty'] or 0)

print('\n' + '=' * 100)
print('%-12s %14s %14s %14s' % ('date', 'excel_qty', 'mes_qty(excel wos)', 'mes_qty(all wos in win)'))
for d in sorted(ex_by_date):
    print('%-12s %14.0f %14.0f' % (d, ex_by_date[d], mes_by_date.get(d, 0)))

conn.close()
