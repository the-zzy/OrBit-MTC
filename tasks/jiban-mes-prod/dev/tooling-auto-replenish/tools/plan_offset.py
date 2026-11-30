import csv, sys, datetime
from pathlib import Path
from collections import defaultdict, Counter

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
wo_list = sorted({r['workorder'] for r in rows if r['workorder'].isdigit()})
mons = [w.zfill(12) for w in wo_list]
B = 400

mo = {}
for i in range(0, len(mons), B):
    chunk = mons[i:i + B]
    cur.execute('SELECT MOId, MOName, ProductId FROM dbo.MO WHERE MOName IN (%s)'
                % ','.join(['%s'] * len(chunk)), chunk)
    for r in cur.fetchall():
        mo[r['MOName']] = r

mo_ids = [r['MOId'] for r in mo.values()]
sched = defaultdict(list)
for i in range(0, len(mo_ids), B):
    chunk = mo_ids[i:i + B]
    cur.execute('SELECT i.MOId, i.MOScheduleDate, i.WorkcenterName, i.MOScheduleQty '
                'FROM dbo.MOScheduleItem i WHERE i.MOId IN (%s) AND i.MOScheduleDate >= %s AND i.MOScheduleDate <= %s'
                % (','.join(['%s'] * len(chunk)), '%s', '%s'),
                chunk + ['2026-11-01', '2026-12-20'])
    for r in cur.fetchall():
        sched[r['MOId']].append(r)

# pair excel rows with MES rows on (workorder, line, qty)
excel_by_wo = defaultdict(list)
for r in rows:
    try:
        float(r['qty'])
    except ValueError:
        continue
    excel_by_wo[r['workorder']].append(r)

offsets = Counter()
same_line_qty = 0
line_mismatch = Counter()
qty_mismatch = 0
paired = 0
for w, xr in excel_by_wo.items():
    m = mo.get(w.zfill(12))
    if not m:
        continue
    srows = sched.get(m['MOId'], [])
    if not srows:
        continue
    for xr1 in xr:
        d = datetime.date.fromisoformat(xr1['date'])
        ln = xr1['line'].strip()
        q = float(xr1['qty'])
        cands = [s for s in srows if (s['WorkcenterName'] or '').strip() == ln]
        if not cands:
            line_mismatch['no_same_line'] += 1
            continue
        qc = [s for s in cands if abs(float(s['MOScheduleQty'] or 0) - q) < 0.01]
        if not qc:
            line_mismatch['line_ok_qty_diff'] += 1
            qty_mismatch += 1
            continue
        paired += 1
        off = (d - qc[0]['MOScheduleDate']).days
        offsets[off] += 1

print('excel rows paired to MES row by (workorder + line + qty):', paired)
print('offset excel_date - mes_date distribution (days):')
for k, v in sorted(offsets.items()):
    print('   %+4d days : %5d rows' % (k, v))
print('\nunpaired reasons:', dict(line_mismatch))

# MES-side qty per workorder total vs excel total
mes_total = {}
for moid, s in sched.items():
    mes_total[moid] = sum(float(r['MOScheduleQty'] or 0) for r in s)
ex_total = defaultdict(float)
for w, xr in excel_by_wo.items():
    for r in xr:
        try:
            ex_total[w] += float(r['qty'])
        except ValueError:
            pass
both = [(w, ex_total[w], mes_total[mo[w.zfill(12)]['MOId']])
        for w in ex_total if w in mo and mo[w.zfill(12)]['MOId'] in mes_total]
eq = sum(1 for _, e, m_ in both if abs(e - m_) < 0.01)
print('\nworkorders where excel daily total == MES schedule total: %d / %d' % (eq, len(both)))
for w, e, m_ in both[:12]:
    print('   ', w, 'excel=%.0f' % e, 'mes=%.0f' % m_)

conn.close()
