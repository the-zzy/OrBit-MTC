import zipfile, re, sys, csv, datetime, xml.etree.ElementTree as ET

try:
    sys.stdout.reconfigure(encoding='utf-8')
except Exception:
    pass

NS = '{http://schemas.openxmlformats.org/spreadsheetml/2006/main}'
path, out_csv = sys.argv[1], sys.argv[2]

z = zipfile.ZipFile(path)
root = ET.fromstring(z.read('xl/sharedStrings.xml'))
sst = [''.join(t.text or '' for t in si.iter(NS + 't')) for si in root]


def cv(c):
    t = c.get('t')
    v = c.find(NS + 'v')
    if t == 's' and v is not None:
        return sst[int(v.text)]
    if t == 'inlineStr':
        isn = c.find(NS + 'is')
        return ''.join(x.text or '' for x in isn.iter(NS + 't')) if isn is not None else ''
    return v.text if v is not None else ''


def colof(ref):
    m = re.match(r'([A-Z]+)', ref)
    s = m.group(1)
    n = 0
    for ch in s:
        n = n * 26 + ord(ch) - 64
    return n


def colname(n):
    s = ''
    while n:
        n, r = divmod(n - 1, 26)
        s = chr(65 + r) + s
    return s


def serial_to_date(v):
    try:
        return (datetime.date(1899, 12, 30) + datetime.timedelta(days=int(float(v)))).isoformat()
    except Exception:
        return None


rows = {}
with z.open('xl/worksheets/sheet1.xml') as f:
    for ev, el in ET.iterparse(f, events=('end',)):
        if el.tag == NS + 'row':
            rn = int(el.get('r'))
            d = {}
            for c in el.findall(NS + 'c'):
                val = cv(c)
                if val not in (None, ''):
                    d[colof(c.get('r'))] = val
            rows[rn] = d
            el.clear()

# 日期列：从第3行取 Z(26) 起的序列号
date_cols = {}
for n, v in rows.get(3, {}).items():
    if n >= 26:
        d = serial_to_date(v)
        if d:
            date_cols[n] = d
print('date cols:', len(date_cols), 'first', date_cols.get(26), 'last', date_cols.get(max(date_cols)))

hdr = {1: 'factory', 2: 'region', 4: 'spec', 5: 'prdname', 6: 'line', 7: 'workorder',
       8: 'order_no', 9: 'std_qty', 10: 'model', 11: 'assy_date_k', 12: 'assy_date_l',
       13: 'status', 14: 'finish_date', 15: 'batch_qty', 16: 'unplugged', 17: 'plugged',
       18: 'instock', 19: 'not_instock', 21: 'shortage', 22: 'delivery', 23: 'rework',
       24: 'demand', 25: 'smt_time'}

out = []
for rn in sorted(rows):
    if rn < 6:
        continue
    d = rows[rn]
    if not d.get(5):  # 无品号则跳过
        continue
    base = {name: d.get(col, '') for col, name in hdr.items()}
    for c, dt in date_cols.items():
        q = d.get(c, '')
        if q not in (None, ''):
            out.append(dict(base, date=dt, qty=q, excel_col=colname(c), excel_row=rn))

with open(out_csv, 'w', newline='', encoding='utf-8-sig') as f:
    w = csv.DictWriter(f, fieldnames=['excel_row', 'excel_col', 'date', 'qty', 'prdname', 'line',
                                      'workorder', 'model', 'region', 'factory', 'status', 'std_qty',
                                      'batch_qty', 'plugged', 'not_instock', 'shortage', 'demand'],
                       extrasaction='ignore')
    w.writeheader()
    for r in out:
        w.writerow(r)

print('plan rows (date x workorder):', len(out))
print('distinct workorders:', len({r['workorder'] for r in out}))
print('distinct prdname:', len({r['prdname'] for r in out}))
print('distinct lines:', len({r['line'] for r in out}))
print('date range:', min(r['date'] for r in out), '->', max(r['date'] for r in out))
print('sample:')
for r in out[:8]:
    print('  ', r['date'], r['line'], r['prdname'], r['workorder'], r['model'], r['qty'], r['status'])
