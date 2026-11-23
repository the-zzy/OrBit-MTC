"""Which MES table actually matches the DIP plan numbers in the PMC Excel?

Compares Excel (date,line) totals against:
  A) Workcenter_Plan  (line-day plan, no workorder)
  B) MOScheduleItem    (SMT schedule rows for DIP lines)
and reports coverage + agreement.

Read-only against jiban-mes-prod.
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

ex = defaultdict(float)
for r in csv.DictReader(open(CSV, encoding='utf-8-sig')):
    try:
        q = float(r['qty'])
    except ValueError:
        continue
    l = r['line'].strip()
    if l.startswith('D'):
        ex[(r['date'], l)] += q
EXCEL_LINES = sorted({l for d, l in ex})
DATES = sorted({d for d, l in ex})
print('excel D-line cells: %d, dates %s..%s' % (len(ex), DATES[0], DATES[-1]))

# A) Workcenter_Plan for DIP lines
cur.execute("SELECT wc.WorkcenterName, CONVERT(VARCHAR(10), wp.PlanDate, 23) AS d, wp.PlanQnty "
            'FROM dbo.Workcenter_Plan wp JOIN dbo.Workcenter wc ON wc.WorkcenterId = wp.WorkcenterId '
            "WHERE wc.DivisionId = %s AND wp.PlanDate >= %s AND wp.PlanDate <= %s",
            ('DIV1000000WF', DATES[0], DATES[-1]))
wc = {}
for r in cur.fetchall():
    wc[(r['d'], (r['WorkcenterName'] or '').strip())] = float(r['PlanQnty'] or 0)

# B) MOScheduleItem for DIP lines, one row per workorder (latest wins)
cur.execute('SELECT i.MOScheduleDate, i.WorkcenterName, i.MOScheduleQty, i.MOScheduleName, '
            "m.MOName FROM dbo.MOScheduleItem i JOIN dbo.MO m ON m.MOId = i.MOId "
            "WHERE i.MOScheduleDate >= %s AND i.MOScheduleDate <= %s",
            (DATES[0], DATES[-1]))
best = {}
for r in cur.fetchall():
    mo = (r['MOName'] or '').strip()
    ln = (r['WorkcenterName'] or '').strip()
    if ln not in EXCEL_LINES:
        continue
    cand = (str(r['MOScheduleDate'])[:10], r['MOScheduleName'], float(r['MOScheduleQty'] or 0))
    if mo not in best or (cand[0], cand[1]) > (best[mo][0], best[mo][1]):
        best[mo] = cand
sched = defaultdict(float)
for mo, v in best.items():
    sched[(v[0], [k[1] for k in []] or None)] = 0  # placeholder
# rebuild with line kept
cur.execute('SELECT i.MOScheduleDate, i.WorkcenterName, i.MOScheduleQty, i.MOScheduleName, '
            "m.MOName FROM dbo.MOScheduleItem i JOIN dbo.MO m ON m.MOId = i.MOId "
            "WHERE i.MOScheduleDate >= %s AND i.MOScheduleDate <= %s",
            (DATES[0], DATES[-1]))
best2 = {}
for r in cur.fetchall():
    mo = (r['MOName'] or '').strip()
    ln = (r['WorkcenterName'] or '').strip()
    if ln not in EXCEL_LINES:
        continue
    cand = (str(r['MOScheduleDate'])[:10], r['MOScheduleName'], float(r['MOScheduleQty'] or 0), ln)
    if mo not in best2 or (cand[0], cand[1]) > (best2[mo][0], best2[mo][1]):
        best2[mo] = cand
sched = defaultdict(float)
for mo, v in best2.items():
    sched[(v[0], v[3])] += v[2]


def report(mes, title):
    print('\n' + '=' * 88)
    print(title)
    inter = set(ex) & set(mes)
    exq = sum(ex[k] for k in inter)
    msq = sum(mes[k] for k in inter)
    c10 = sum(1 for k in inter if abs(ex[k] - mes[k]) <= 0.1 * max(ex[k], 1))
    c05 = sum(1 for k in inter if abs(ex[k] - mes[k]) <= 0.05 * max(ex[k], 1))
    ceq = sum(1 for k in inter if abs(ex[k] - mes[k]) < 0.01)
    print('  excel cells=%d  mes cells=%d  交集=%d' % (len(ex), len(mes), len(inter)))
    print('  覆盖：excel 有而 MES 无 = %d；MES 有而 excel 无 = %d' % (len(set(ex) - set(mes)), len(set(mes) - set(ex))))
    print('  数量(交集)：完全相等=%d(%.1f%%)  ±5%%=%d(%.1f%%)  ±10%%=%d(%.1f%%)'
          % (ceq, ceq / len(inter) * 100 if inter else 0,
             c05, c05 / len(inter) * 100 if inter else 0,
             c10, c10 / len(inter) * 100 if inter else 0))
    print('  总量(交集)：excel=%.0f  mes=%.0f  比值=%.3f' % (exq, msq, msq / exq if exq else 0))
    print('  逐日：')
    exd = defaultdict(float)
    for (d, l), v in ex.items():
        exd[d] += v
    msd = defaultdict(float)
    for (d, l), v in mes.items():
        msd[d] += v
    for d in sorted(exd):
        e = exd[d]
        m = msd.get(d, 0)
        print('    %s  excel=%9.0f  mes=%9.0f  ratio=%6.2f  %s'
              % (d, e, m, (m / e if e else 0), 'OK' if e and abs(m - e) <= 0.1 * e else ''))


report(wc, 'A) Workcenter_Plan（DIP 线体日计划，无机型）')
report(sched, 'B) MOScheduleItem 按工单去重（SMT 排产口径）')

print('\n' + '=' * 88)
print('C) Workcenter_Plan 的机型来源：同 (日期,线体) 下 MOScheduleItem 的工单/机型')
cur.execute('SELECT wc.WorkcenterName, CONVERT(VARCHAR(10), wp.PlanDate, 23) AS d, wp.PlanQnty, '
            'i.MOScheduleQty, p.prdname FROM dbo.Workcenter_Plan wp '
            'JOIN dbo.Workcenter wc ON wc.WorkcenterId = wp.WorkcenterId '
            'LEFT JOIN dbo.MOScheduleItem i ON i.WorkcenterName = wc.WorkcenterName '
            'AND CONVERT(VARCHAR(10), i.MOScheduleDate, 23) = CONVERT(VARCHAR(10), wp.PlanDate, 23) '
            'LEFT JOIN dbo.MO m ON m.MOId = i.MOId '
            'LEFT JOIN dbo.Product p ON p.ProductId = m.ProductId '
            "WHERE wc.DivisionId = %s AND wp.PlanDate >= %s AND wp.PlanDate <= %s "
            "AND wc.WorkcenterName IN ('D01','D12','D24')",
            ('DIV1000000WF', DATES[0], DATES[-1]))
agg = defaultdict(lambda: [0.0, 0.0, set()])
for r in cur.fetchall():
    k = (r['d'], (r['WorkcenterName'] or '').strip())
    agg[k][0] = float(r['PlanQnty'] or 0)
    agg[k][1] += float(r['MOScheduleQty'] or 0)
    if r['prdname']:
        agg[k][2].add(r['prdname'].strip())
for k in sorted(agg)[:18]:
    print('   %s  wcplan=%.0f  sched_sum=%.0f  models=%d %s'
          % (k, agg[k][0], agg[k][1], len(agg[k][2]), ','.join(sorted(agg[k][2])[:4])))

conn.close()
