"""Accuracy of MES-sourced DIP plan vs the PMC Excel plan (DIP-2 workshop).

Dedup rule: one row per workorder (latest schedule row wins), because MES holds
many overlapping SMT batches and the global "latest batch" does not cover the
DIP lines at all.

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

ex_rows = []
for r in csv.DictReader(open(CSV, encoding='utf-8-sig')):
    try:
        q = float(r['qty'])
    except ValueError:
        continue
    ex_rows.append((r['date'], r['line'].strip(), r['prdname'].strip(), r['workorder'].strip(), q))

EXCEL_LINES = sorted({l for d, l, p, w, q in ex_rows if l.startswith('D')})
DATES = sorted({d for d, l, p, w, q in ex_rows})
EXCEL_WOS = {w.zfill(12) for d, l, p, w, q in ex_rows if w.isdigit()}
print('excel: rows=%d  workorders=%d  D-lines=%d  dates=%s..%s'
      % (len(ex_rows), len(EXCEL_WOS), len(EXCEL_LINES), DATES[0], DATES[-1]))

# --- MES: DIP lines only, one row per workorder (latest wins) ---
cur.execute('SELECT i.MOScheduleName, i.MOScheduleDate, i.WorkcenterName, i.MOScheduleQty, '
            'm.MOName, p.prdname AS prd FROM dbo.MOScheduleItem i '
            'JOIN dbo.MO m ON m.MOId = i.MOId LEFT JOIN dbo.Product p ON p.ProductId = m.ProductId '
            'WHERE i.MOScheduleDate >= %s AND i.MOScheduleDate <= %s',
            (DATES[0], DATES[-1]))
raw = [r for r in cur.fetchall() if (r['WorkcenterName'] or '').strip() in EXCEL_LINES]

best = {}
for r in raw:
    mo = (r['MOName'] or '').strip()
    if mo not in EXCEL_WOS:
        continue
    key = (str(r['MOScheduleDate'])[:10], (r['WorkcenterName'] or '').strip())
    prev = best.get(mo)
    cand = (str(r['MOScheduleDate']), r['MOScheduleName'], key, float(r['MOScheduleQty'] or 0),
            (r['prd'] or '').strip())
    if prev is None or (cand[0], cand[1]) > (prev[0], prev[1]):
        best[mo] = cand
print('MES rows on excel D-lines: %d ; excel workorders found in MES: %d / %d'
      % (len(raw), len(best), len(EXCEL_WOS)))

mes_wo = {mo: v for mo, v in best.items()}
ex_wo_total = defaultdict(float)
ex_wo_rows = defaultdict(int)
for d, l, p, w, q in ex_rows:
    if w.isdigit():
        ex_wo_total[w.zfill(12)] += q
        ex_wo_rows[w.zfill(12)] += 1

print('\n' + '=' * 92)
print('L1  工单级：Excel 工单总量 vs MES 该工单排产总量')
hit = [w for w in EXCEL_WOS if w in mes_wo]
print('  命中率：%d / %d = %.1f%%' % (len(hit), len(EXCEL_WOS), len(hit) / len(EXCEL_WOS) * 100))
exact = sum(1 for w in hit if abs(ex_wo_total[w] - mes_wo[w][3]) < 0.01)
w10 = sum(1 for w in hit if abs(ex_wo_total[w] - mes_wo[w][3]) <= 0.1 * max(ex_wo_total[w], 1))
w20 = sum(1 for w in hit if abs(ex_wo_total[w] - mes_wo[w][3]) <= 0.2 * max(ex_wo_total[w], 1))
rel = sorted(abs(ex_wo_total[w] - mes_wo[w][3]) / max(ex_wo_total[w], 1) for w in hit)
exq = sum(ex_wo_total[w] for w in hit)
msq = sum(mes_wo[w][3] for w in hit)
print('  数量：完全相等=%d(%.1f%%)  ±10%%=%d(%.1f%%)  ±20%%=%d(%.1f%%)  相对误差中位数=%.1f%%'
      % (exact, exact / len(hit) * 100, w10, w10 / len(hit) * 100, w20, w20 / len(hit) * 100,
         rel[len(rel) // 2] * 100))
print('  总量：excel=%.0f  mes=%.0f  比值=%.3f' % (exq, msq, msq / exq))
ex_line_of = {}
for d, l, p, ww, q in ex_rows:
    if ww.isdigit():
        ex_line_of.setdefault(ww.zfill(12), set()).add(l)
mes_lines_of = defaultdict(set)
for mo, v in mes_wo.items():
    mes_lines_of[mo].add(v[2][1])
line_hit = sum(1 for w in hit if mes_lines_of[w] & ex_line_of.get(w, set()))
print('  线体命中（MES 排产线体与 Excel 线体有交集）：%d / %d = %.1f%%'
      % (line_hit, len(hit), line_hit / len(hit) * 100))
print('  MES 该工单排产线体数：均 %.1f；Excel 线体数：均 %.1f'
      % (sum(len(mes_lines_of[w]) for w in hit) / len(hit),
         sum(len(ex_line_of.get(w, ())) for w in hit) / len(hit)))
print('  机型(prdname)一致：%d / %d = %.1f%%'
      % (sum(1 for w in hit if mes_wo[w][4] and mes_wo[w][4] == next(
          (p for d, l, p, ww, q in ex_rows if ww.zfill(12) == w), '')), len(hit),
         sum(1 for w in hit if mes_wo[w][4] and mes_wo[w][4] == next(
             (p for d, l, p, ww, q in ex_rows if ww.zfill(12) == w), '')) / len(hit) * 100))

print('\n' + '=' * 92)
print('L2  (日期+线体) 级：Excel 每日每线总量 vs MES 每日每线总量')


def cmp_cells(ex_map, mes_map, title, window=None):
    ex = {k: v for k, v in ex_map.items() if window is None or window[0] <= k[0] <= window[1]}
    ms = {k: v for k, v in mes_map.items() if window is None or window[0] <= k[0] <= window[1]}
    inter = set(ex) & set(ms)
    exq = sum(ex.values())
    msq = sum(ms.values())
    c10 = sum(1 for k in inter if abs(ex[k] - ms[k]) <= 0.1 * max(ex[k], 1))
    c20 = sum(1 for k in inter if abs(ex[k] - ms[k]) <= 0.2 * max(ex[k], 1))
    ceq = sum(1 for k in inter if abs(ex[k] - ms[k]) < 0.01)
    print('\n--- %s ---' % title)
    print('  excel=%d mes=%d 交集=%d  精确率=%.1f%% 召回率=%.1f%%'
          % (len(ex), len(ms), len(inter),
             len(inter) / len(ms) * 100 if ms else 0, len(inter) / len(ex) * 100 if ex else 0))
    print('  数量：完全相等=%d(%.1f%%) ±10%%=%d(%.1f%%) ±20%%=%d(%.1f%%)  总量 excel=%.0f mes=%.0f 比值=%.3f'
          % (ceq, ceq / len(inter) * 100 if inter else 0,
             c10, c10 / len(inter) * 100 if inter else 0,
             c20, c20 / len(inter) * 100 if inter else 0, exq, msq, msq / exq if exq else 0))
    return inter


ex_ld = defaultdict(float)
for d, l, p, w, q in ex_rows:
    if l in EXCEL_LINES:
        ex_ld[(d, l)] += q
mes_ld = defaultdict(float)
mes_cell = defaultdict(float)
for mo, v in mes_wo.items():
    d, ln = v[2]
    mes_ld[(d, ln)] += v[3]
    mes_cell[(d, ln, v[4])] += v[3]
ex_cell = defaultdict(float)
for d, l, p, w, q in ex_rows:
    if l in EXCEL_LINES:
        ex_cell[(d, l, p)] += q

cmp_cells(ex_ld, mes_ld, 'L2 全窗口 %s..%s' % (DATES[0], DATES[-1]))
cmp_cells(ex_cell, mes_cell, 'L3 (日期+线体+机型) 全窗口')
cmp_cells(ex_ld, mes_ld, 'L2 未来窗口 2026-11-22..2026-11-26（MES 覆盖到的最后一天）',
          ('2026-11-22', '2026-11-26'))

ex_m = defaultdict(float)
for d, l, p, w, q in ex_rows:
    if l in EXCEL_LINES:
        ex_m[p] += q
mes_m = defaultdict(float)
for mo, v in mes_wo.items():
    mes_m[v[4]] += v[3]
inter_m = set(ex_m) & set(mes_m)
relm = sorted(abs(ex_m[p] - mes_m[p]) / max(ex_m[p], 1) for p in inter_m)
c10m = sum(1 for p in inter_m if abs(ex_m[p] - mes_m[p]) <= 0.1 * max(ex_m[p], 1))
ceq_m = sum(1 for p in inter_m if abs(ex_m[p] - mes_m[p]) < 0.01)
print('\n' + '=' * 92)
print('L4  机型级（跨日期汇总；MES 只统计 Excel 命中的工单）')
print('  excel 机型=%d  mes 机型=%d  交集=%d  召回=%.1f%%  精确=%.1f%%'
      % (len(ex_m), len(mes_m), len(inter_m),
         len(inter_m) / len(ex_m) * 100 if ex_m else 0,
         len(inter_m) / len(mes_m) * 100 if mes_m else 0))
print('  数量：完全相等=%d(%.1f%%)  ±10%%=%d(%.1f%%)  相对误差中位数=%.1f%%'
      % (ceq_m, ceq_m / len(inter_m) * 100 if inter_m else 0,
         c10m, c10m / len(inter_m) * 100 if inter_m else 0,
         relm[len(relm) // 2] * 100 if relm else 0))
print('  总量：excel=%.0f mes=%.0f 比值=%.3f'
      % (sum(ex_m.values()), sum(mes_m.values()),
         sum(mes_m.values()) / sum(ex_m.values()) if ex_m else 0))

print('\n  逐日总量（Excel vs MES，按工单去取最新后）：')
ex_day = defaultdict(float)
for d, l, p, w, q in ex_rows:
    if l in EXCEL_LINES:
        ex_day[d] += q
mes_day = defaultdict(float)
for mo, v in mes_wo.items():
    mes_day[v[2][0]] += v[3]
for d in sorted(ex_day):
    if d < '2026-11-16':
        continue
    print('    %s  excel=%9.0f  mes=%9.0f  ratio=%s' % (
        d, ex_day[d], mes_day.get(d, 0),
        ('%.2f' % (mes_day[d] / ex_day[d])) if ex_day[d] else '-'))

conn.close()
