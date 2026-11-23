"""Reconcile the PMC plan Excel (DIP-2 workshop) against MES jiban-mes-prod.

Read-only. Prints an accuracy report.
"""
import csv
import sys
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
sys.path.insert(0, str(ROOT / "scripts"))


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
                       database=cat.get('DB', ''), login_timeout=10, timeout=120,
                       as_dict=True)
cur = conn.cursor()

excel_rows = list(csv.DictReader(open(CSV, encoding='utf-8-sig')))
print(f'excel plan rows: {len(excel_rows)}')
wos = sorted({r['workorder'] for r in excel_rows if r['workorder']})
lines = sorted({r['line'] for r in excel_rows if r['line']})
prds = sorted({r['prdname'] for r in excel_rows if r['prdname']})
dates = sorted({r['date'] for r in excel_rows})
print(f'excel: workorders={len(wos)} lines={len(lines)} prdname={len(prds)} dates={dates[0]}..{dates[-1]}')
print('excel lines:', ','.join(lines))


def mono(w):
    w = w.strip()
    return w.zfill(12) if w.isdigit() else w


mo_map = {}
B = 400
for i in range(0, len(wos), B):
    chunk = [mono(w) for w in wos[i:i + B]]
    q = ('SELECT m.MOName, m.MOId, m.ProductId, m.MOStatus, m.CreateDate, p.prdname '
         'FROM dbo.MO m LEFT JOIN dbo.Product p ON p.ProductId = m.ProductId '
         'WHERE m.MOName IN (%s)' % ','.join(['%s'] * len(chunk)))
    cur.execute(q, chunk)
    for r in cur.fetchall():
        mo_map[r['MOName']] = r
print(f'\n[1] MES MO hit: {len(mo_map)} / {len(wos)} excel workorders')

hit_mo = {mono(w) for w in wos if mono(w) in mo_map}
miss_mo = [w for w in wos if mono(w) not in mo_map]
print(f'    miss MO sample: {miss_mo[:10]}')

# prdname consistency
same_prd = diff_prd = 0
for w in wos:
    r = mo_map.get(mono(w))
    if not r:
        continue
    x_prd = next((x['prdname'] for x in excel_rows if x['workorder'] == w), None)
    if r['prdname'] and x_prd and r['prdname'].strip() == x_prd.strip():
        same_prd += 1
    else:
        diff_prd += 1
print(f'[2] prdname match: same={same_prd} diff={diff_prd}')

# MES schedule for those MOs
mo_ids = [r['MOId'] for r in mo_map.values()]
sched = defaultdict(list)
for i in range(0, len(mo_ids), B):
    chunk = mo_ids[i:i + B]
    q = ('SELECT i.MOId, i.MOScheduleDate, i.WorkcenterName, i.MOScheduleQty '
         'FROM dbo.MOScheduleItem i WHERE i.MOId IN (%s) '
         'AND i.MOScheduleDate >= %s AND i.MOScheduleDate <= %s'
         % (','.join(['%s'] * len(chunk)), '%s', '%s'))
    cur.execute(q, chunk + [dates[0], dates[-1]])
    for r in cur.fetchall():
        sched[r['MOId']].append(r)
n_with_sched = sum(1 for v in sched.values() if v)
print(f'[3] excel MOs with MES schedule in {dates[0]}..{dates[-1]}: {n_with_sched} / {len(mo_map)}')

# MES schedule rows for excel workorders -> exact match on (date, line, qty)
sched_index = {}
for moid, rows in sched.items():
    for r in rows:
        wname = (r['WorkcenterName'] or '').strip()
        sched_index[(r['MOScheduleDate'].isoformat(), wname, float(r['MOScheduleQty']))] = moid
exact = 0
date_line = 0
qty_only = 0
nomatch = []
for r in excel_rows:
    mo = mo_map.get(mono(r['workorder']))
    if not mo:
        nomatch.append(('no_mo', r))
        continue
    d, ln = r['date'], r['line'].strip()
    try:
        q = float(r['qty'])
    except ValueError:
        continue
    hit = None
    for s in sched.get(mo['MOId'], []):
        if s['MOScheduleDate'].isoformat() == d and (s['WorkcenterName'] or '').strip() == ln:
            hit = s
            break
    if hit:
        date_line += 1
        if abs(float(hit['MOScheduleQty']) - q) < 0.01:
            exact += 1
        else:
            qty_only += 1
            nomatch.append(('qty_diff', dict(r, mes=hit['MOScheduleQty'])))
    else:
        nomatch.append(('no_schedule_row', r))
print(f'[4] excel rows matched to a MES schedule row by (date+line): {date_line}/{len(excel_rows)}')
print(f'    of those, qty identical: {exact}, qty differs: {qty_only}')

# where do the MES schedule rows of these MOs live?
all_sched_rows = sum(len(v) for v in sched.values())
print(f'    MES schedule rows for excel MOs (any date/line): {all_sched_rows}')

# MES side: all schedule rows in window, how many belong to excel workorders
q = ('SELECT i.MOScheduleDate, i.WorkcenterName, i.MOScheduleQty, m.MOName, p.prdname '
     'FROM dbo.MOScheduleItem i JOIN dbo.MO m ON m.MOId = i.MOId '
     'LEFT JOIN dbo.Product p ON p.ProductId = m.ProductId '
     'WHERE i.MOScheduleDate >= %s AND i.MOScheduleDate <= %s')
cur.execute(q, (dates[0], dates[-1]))
ms = cur.fetchall()
print(f'\n[5] MES schedule rows in {dates[0]}..{dates[-1]}: {len(ms)}')
in_excel = sum(1 for r in ms if r['MOName'] in hit_mo)
print(f'    rows whose workorder is in the Excel plan: {in_excel} ({in_excel*100.0/len(ms):.1f}%)')
ml = defaultdict(int)
for r in ms:
    ml[(r['WorkcenterName'] or '').strip()] += 1
print(f'    MES lines in window: {len(ml)}')
overlap = [l for l in ml if l in lines]
print(f'    MES lines overlapping excel lines: {len(overlap)} / excel {len(lines)}')
print('    MES lines NOT in excel (sample):', [l for l in ml if l not in lines][:15])
print('    excel lines with no MES schedule:', [l for l in lines if l not in ml][:15])

# does MES schedule for excel lines carry excel models?
q2 = ('SELECT p.prdname, COUNT(*) c FROM dbo.MOScheduleItem i JOIN dbo.MO m ON m.MOId = i.MOId '
      'LEFT JOIN dbo.Product p ON p.ProductId = m.ProductId '
      'WHERE i.MOScheduleDate >= ? AND i.MOScheduleDate <= ? AND i.WorkcenterName IN ('
      + ','.join(['?'] * len(lines)) + ') GROUP BY p.prdname')
cur.execute(q2, [dates[0], dates[-1]] + lines)
msprd = {r['prdname']: r['c'] for r in cur.fetchall()}
inter = [p for p in prds if p in msprd]
print(f'\n[6] excel prdname({len(prds)}) found in MES schedule on the same lines: {len(inter)}')
print('    sample hit:', [(p, msprd[p]) for p in inter[:8]])

print('\n[7] mismatch samples:')
for kind, r in nomatch[:15]:
    if kind == 'qty_diff':
        print('   ', kind, r['date'], r['line'], r['prdname'], r['workorder'], 'excel=', r['qty'], 'mes=', r['mes'])
    else:
        print('   ', kind, r['date'], r['line'], r['prdname'], r['workorder'], r['qty'])

conn.close()
