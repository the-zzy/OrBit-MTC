"""SMTDailySchedule (DIP line-day plan) vs the PMC Excel, cell by cell."""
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
        ex[(r['date'], l, r['prdname'].strip())] += q

cur.execute("SELECT DISTINCT CONVERT(VARCHAR(10), s.PlanDate, 23) AS d, s.WorkcenterName AS ln, "
            's.ProductName AS prd, s.MOName AS mo, s.PlanQty AS q '
            'FROM dbo.SMTDailySchedule s JOIN dbo.Workcenter w ON w.WorkcenterId = s.WorkCenterid '
            "WHERE w.DivisionId = %s AND s.PlanDate >= %s AND s.PlanDate <= %s",
            ('DIV1000000WF', '2026-11-01', '2026-12-31'))
daily = defaultdict(float)
daily_mo = defaultdict(list)
for r in cur.fetchall():
    k = (r['d'], (r['ln'] or '').strip(), (r['prd'] or '').strip())
    daily[k] += float(r['q'] or 0)
    daily_mo[k].append((r['mo'], float(r['q'] or 0)))

inter = set(ex) & set(daily)
exq = sum(ex[k] for k in inter)
msq = sum(daily[k] for k in inter)
ceq = sum(1 for k in inter if abs(ex[k] - daily[k]) < 0.01)
c05 = sum(1 for k in inter if abs(ex[k] - daily[k]) <= 0.05 * max(ex[k], 1))
c10 = sum(1 for k in inter if abs(ex[k] - daily[k]) <= 0.1 * max(ex[k], 1))
print('SMTDailySchedule vs Excel  (date,line,model)')
print('  excel cells=%d  mes cells=%d  交集=%d' % (len(ex), len(daily), len(inter)))
print('  覆盖：excel有mes无=%d   mes有excel无=%d' % (len(set(ex) - set(daily)), len(set(daily) - set(ex))))
print('  数量：完全相等=%d(%.1f%%)  ±5%%=%d(%.1f%%)  ±10%%=%d(%.1f%%)'
      % (ceq, ceq / len(inter) * 100 if inter else 0,
         c05, c05 / len(inter) * 100 if inter else 0,
         c10, c10 / len(inter) * 100 if inter else 0))
print('  总量(交集)：excel=%.0f mes=%.0f 比值=%.3f' % (exq, msq, msq / exq if exq else 0))

print('\n  逐日 (D 线总量)：')
exd = defaultdict(float)
for (d, l, p), v in ex.items():
    exd[d] += v
msd = defaultdict(float)
for (d, l, p), v in daily.items():
    msd[d] += v
for d in sorted(set(exd) | set(msd)):
    e, m = exd.get(d, 0), msd.get(d, 0)
    if e == 0 and m == 0:
        continue
    print('    %s  excel=%9.0f  mes=%9.0f  ratio=%6.2f %s'
          % (d, e, m, (m / e if e else 0), 'OK' if e and abs(m - e) <= 0.05 * e else ''))

print('\n  样本对照：')
for k in sorted(inter)[:15]:
    print('    %s  excel=%9.0f  mes=%9.0f  mes工单=%s'
          % (k, ex[k], daily[k], ','.join(sorted({m for m, q in daily_mo[k]}))))

print('\n  MES 有、Excel 无的样本（可能是 Excel 漏的量）：')
for k in sorted(set(daily) - set(ex))[:12]:
    print('    %s  mes=%9.0f' % (k, daily[k]))

conn.close()
