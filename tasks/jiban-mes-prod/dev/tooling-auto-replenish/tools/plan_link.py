import csv, sys, datetime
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
ex_rows = []
for r in rows:
    try:
        ex_rows.append((r['date'], r['line'].strip(), r['workorder'], float(r['qty']), r['prdname']))
    except ValueError:
        pass

# MES: MOScheduleItem for Nov-Dec 2026, all lines
cur.execute('SELECT i.MOScheduleDate, i.WorkcenterName, i.MOScheduleQty, m.MOName, m.MOId, '
            'p.prdname AS prd FROM dbo.MOScheduleItem i '
            'JOIN dbo.MO m ON m.MOId = i.MOId LEFT JOIN dbo.Product p ON p.ProductId = m.ProductId '
            'WHERE i.MOScheduleDate >= %s AND i.MOScheduleDate < %s', ('2026-11-01', '2026-12-01'))
mes = defaultdict(list)
mes_by_wo = defaultdict(list)
for r in cur.fetchall():
    d = str(r['MOScheduleDate'])[:10]
    ln = (r['WorkcenterName'] or '').strip()
    mes[(d, ln)].append(r)
    mes_by_wo[(r['MOName'] or '').strip()].append((d, ln, float(r['MOScheduleQty'] or 0), r['prd']))

# Workcenter_Plan for the same window
cur.execute('SELECT wc.WorkcenterName, CONVERT(VARCHAR(10), wp.PlanDate, 23) AS d, wp.PlanQnty '
            'FROM dbo.Workcenter_Plan wp JOIN dbo.Workcenter wc ON wc.WorkcenterId = wp.WorkcenterId '
            'WHERE wp.PlanDate >= %s AND wp.PlanDate < %s', ('2026-11-01', '2026-12-01'))
wcp = {}
for r in cur.fetchall():
    wcp[(r['d'], (r['WorkcenterName'] or '').strip())] = float(r['PlanQnty'] or 0)

ex_by_dl = defaultdict(list)
for d, l, w, q, prd in ex_rows:
    ex_by_dl[(d, l)].append((w, q, prd))

# 1) excel (date,line) present in MES schedule?
keys = sorted(set(ex_by_dl) | set(mes))
in_mes = [k for k in keys if k in ex_by_dl and k in mes]
print('[1] excel (date,line) keys: %d ; also present in MES MOScheduleItem: %d ; also in Workcenter_Plan: %d'
      % (len(ex_by_dl), len(in_mes), len([k for k in ex_by_dl if k in wcp])))

# 2) for keys present in both, compare totals and workorder overlap
same_wo = 0
part_wo = 0
no_wo = 0
close_qty = 0
samples = []
for k in in_mes:
    exw = {w for w, q, p in ex_by_dl[k]}
    mesw = {(r['MOName'] or '').strip() for r in mes[k]}
    exq = sum(q for w, q, p in ex_by_dl[k])
    mesq = sum(float(r['MOScheduleQty'] or 0) for r in mes[k])
    wq = wcp.get(k, 0)
    inter = {w.zfill(12) for w in exw} & mesw
    if inter and len(inter) == len(exw):
        same_wo += 1
    elif inter:
        part_wo += 1
    else:
        no_wo += 1
    if wq and abs(exq - wq) / max(wq, 1) < 0.1:
        close_qty += 1
    if len(samples) < 10 and k[0] >= '2026-11-12':
        samples.append((k, len(exw), len(mesw), round(exq), round(mesq), round(wq)))
print('    workorder set identical: %d, partially: %d, disjoint: %d' % (same_wo, part_wo, no_wo))
print('    excel total within 10%% of Workcenter_Plan: %d / %d' % (close_qty, len(in_mes)))
print('    sample (date,line): excel_wos=%d mes_wos=%d excel_qty=%d mes_qty=%d wcplan_qty=%d')
for s in samples:
    print('      ', s)

# 3) excel workorder -> MES schedule rows: does MES carry the model for that workorder?
hit_model = 0
tot = 0
date_gap = []
for d, l, w, q, prd in ex_rows:
    if not w.isdigit():
        continue
    tot += 1
    s = mes_by_wo.get(w.zfill(12))
    if s:
        hit_model += 1
        for sd, sl, sq, sprd in s:
            date_gap.append((datetime.date.fromisoformat(d) - datetime.date.fromisoformat(sd)).days)
print('\n[2] excel rows whose workorder has MES schedule rows: %d / %d' % (hit_model, tot))
if date_gap:
    ds = sorted(date_gap)
    print('    date gap excel-minus-mes: min=%d p25=%d median=%d p75=%d max=%d'
          % (ds[0], ds[len(ds) // 4], ds[len(ds) // 2], ds[len(ds) * 3 // 4], ds[-1]))

conn.close()
