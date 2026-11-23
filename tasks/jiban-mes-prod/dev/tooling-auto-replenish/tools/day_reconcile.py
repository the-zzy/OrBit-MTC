"""Excel vs MES for one DIP day, aligned by workorder so the two layouts can be read together.

Usage: .venv/Scripts/python.exe -I tools/day_reconcile.py 2026-11-09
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

DAY = sys.argv[1] if len(sys.argv) > 1 else '2026-11-09'
OUT = HERE.parent / ('reconcile-%s.md' % DAY)


def read_env(path):
    vals = {}
    for line in Path(path).read_text(encoding='utf-8').splitlines():
        line = line.strip()
        if not line or line.startswith('#') or '=' not in line:
            continue
        k, v = line.split('=', 1)
        vals[k.strip()] = v.strip().strip('\'"')
    return vals


cat = read_env(ROOT / 'db' / 'catalog' / 'jiban-mes-prod')
sec = read_env(ROOT / 'secrets' / 'jiban-mes-prod.env')
conn = pymssql.connect(server=sec.get('DB_HOST') or cat.get('HOST', ''),
                       port=int(sec.get('DB_PORT') or 1433),
                       user=sec.get('DB_USER', ''), password=sec.get('DB_PASSWORD', ''),
                       database=cat.get('DB', ''), login_timeout=10, timeout=180, as_dict=True)
cur = conn.cursor()

# Excel side
ex = defaultdict(float)
ex_prd = {}
ex_rows = 0
for r in csv.DictReader(open(CSV, encoding='utf-8-sig')):
    if r['date'] != DAY:
        continue
    l = r['line'].strip()
    try:
        q = float(r['qty'])
    except ValueError:
        continue
    ex_rows += 1
    if l.startswith('D'):
        ex[(r['workorder'].strip().zfill(12), l)] += q
        ex_prd[(r['workorder'].strip().zfill(12), l)] = r['prdname'].strip()

ex_line = defaultdict(float)
for (w, l), q in ex.items():
    ex_line[l] += q

# MES side: MOScheduleItem for DIP lines on that day
cur.execute('SELECT i.MOScheduleDate, i.WorkcenterName, i.MOScheduleQty, i.MOScheduleId, '
            'm.MOName, m.MOId, p.prdname AS prd '
            'FROM dbo.MOScheduleItem i JOIN dbo.MO m ON m.MOId = i.MOId '
            'LEFT JOIN dbo.Product p ON p.ProductId = m.ProductId '
            'WHERE CONVERT(VARCHAR(10), i.MOScheduleDate, 23) = %s AND i.WorkcenterName LIKE %s',
            (DAY, 'D%'))
mes = defaultdict(float)
mes_info = {}
for r in cur.fetchall():
    k = ((r['MOName'] or '').strip(), (r['WorkcenterName'] or '').strip())
    mes[k] += float(r['MOScheduleQty'] or 0)
    mes_info.setdefault(k, (r['MOId'], r['MOScheduleId'], (r['prd'] or '').strip()))

mes_line = defaultdict(float)
for (w, l), q in mes.items():
    mes_line[l] += q

lines = sorted(set(list(ex_line) + list(mes_line)))
workorders = sorted({k[0] for k in list(ex) + list(mes)})

rows_md = []
rows_md.append('# %s DIP 线：Excel 与 MES 逐工单对照\n' % DAY)
rows_md.append('Excel 数据来自 `DIP-2车间生产计划表2026-11-09.xlsx` 的 %s 列（Z 列 = 制表日）；' % DAY)
rows_md.append('MES 数据来自 `MOScheduleItem`（工单+线体+日期+数量）。工单号 Excel 补前导 0 到 12 位。\n')
rows_md.append('## 线体合计\n')
rows_md.append('| 线体 | Excel | MES | 差 |')
rows_md.append('|---|---:|---:|---:|')
for l in lines:
    e, m = ex_line.get(l, 0), mes_line.get(l, 0)
    rows_md.append('| %s | %.0f | %.0f | %+.0f |' % (l, e, m, m - e))
rows_md.append('| **合计** | **%.0f** | **%.0f** | **%+.0f** |'
               % (sum(ex_line.values()), sum(mes_line.values()),
                  sum(mes_line.values()) - sum(ex_line.values())))
rows_md.append('')

rows_md.append('## 逐工单\n')
rows_md.append('| 工单号 | 线体 | 机型 | Excel | MES | 差 | MES MOId | MES 排产单 |')
rows_md.append('|---|---|---|---:|---:|---:|---|---|')
hit = 0
for w in workorders:
    for l in sorted({k[1] for k in list(ex) + list(mes) if k[0] == w}):
        e, m = ex.get((w, l), 0), mes.get((w, l), 0)
        if e or m:
            hit += 1
            mo_id, sch, prd = mes_info.get((w, l), ('', '', ''))
            rows_md.append('| %s | %s | %s | %.0f | %.0f | %+.0f | %s | %s |'
                           % (w, l, ex_prd.get((w, l), prd), e, m, m - e, mo_id, sch))
rows_md.append('')

same = sum(1 for (w, l) in set(list(ex) + list(mes)) if abs(ex.get((w, l), 0) - mes.get((w, l), 0)) < 0.01)
both = len([k for k in set(list(ex) + list(mes)) if ex.get(k) or mes.get(k)])
rows_md.append('## 汇总\n')
rows_md.append('- Excel %s 的 D 线明细 %d 行，工单 %d 个，机型 %d 个'
               % (DAY, ex_rows, len({k[0] for k in ex}), len(set(ex_prd.values()))))
rows_md.append('- MES %s 的 D 线排产明细 %d 行' % (DAY, len(mes)))
rows_md.append('- 两边都有或单边有的 (工单,线体) 组合 %d 个，其中数量完全相等 %d 个 (%.1f%%)'
               % (both, same, same / both * 100 if both else 0))
rows_md.append('- Excel 有 MES 无：%d；MES 有 Excel 无：%d'
               % (len([k for k in ex if k not in mes]), len([k for k in mes if k not in ex])))

OUT.write_text('\n'.join(rows_md), encoding='utf-8')
print('written:', OUT)
print('lines:', ', '.join(lines))
print('excel D-line total: %.0f   MES D-line total: %.0f'
      % (sum(ex_line.values()), sum(mes_line.values())))
print('per-line excel:', {k: round(v) for k, v in sorted(ex_line.items())})
print('per-line mes  :', {k: round(v) for k, v in sorted(mes_line.items())})
print('workorder+line cells: %d, qty identical: %d' % (both, same))
print('\nfirst rows:')
for r in rows_md[rows_md.index('## 逐工单\n') + 3:][:12]:
    print(' ', r)
conn.close()
