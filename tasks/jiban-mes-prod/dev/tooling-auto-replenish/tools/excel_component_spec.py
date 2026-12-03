"""统计 Excel 正表的「组件规格描述」(D列) 与品号(E列) 的对应关系。

用来判断：一个品号挂一个组合够不够（会不会落到不同组）。

用法：
    .venv/Scripts/python.exe -I tasks/jiban-mes-prod/dev/tooling-auto-replenish/tools/excel_component_spec.py
"""
from __future__ import annotations

import re
import sys
import zipfile
import xml.etree.ElementTree as ET
from collections import Counter, defaultdict
from pathlib import Path

try:
    sys.stdout.reconfigure(encoding="utf-8")
except Exception:
    pass

NS = "{http://schemas.openxmlformats.org/spreadsheetml/2006/main}"
ROOT = Path(__file__).resolve().parents[5]
XLSX = ROOT / "tasks/jiban-mes-prod/dev/tooling-auto-replenish/DIP-2车间生产计划表2026-11-09.xlsx"


def colof(ref: str) -> int:
    m = re.match(r"([A-Z]+)", ref)
    n = 0
    for ch in m.group(1):
        n = n * 26 + ord(ch) - 64
    return n


def load_sst(z):
    try:
        root = ET.fromstring(z.read("xl/sharedStrings.xml"))
    except KeyError:
        return []
    return ["".join(t.text or "" for t in si.iter(NS + "t")) for si in root]


def cellval(c, sst):
    t = c.get("t")
    v = c.find(NS + "v")
    if t == "s" and v is not None:
        return sst[int(v.text)]
    if t == "inlineStr":
        isn = c.find(NS + "is")
        return "".join(x.text or "" for x in isn.iter(NS + "t")) if isn is not None else ""
    return v.text if v is not None else ""


def main() -> int:
    z = zipfile.ZipFile(XLSX)
    sst = load_sst(z)
    prd_to_spec: dict[str, set[str]] = defaultdict(set)
    spec_to_prd: dict[str, set[str]] = defaultdict(set)
    model_to_spec: dict[str, set[str]] = defaultdict(set)

    with z.open("xl/worksheets/sheet1.xml") as f:
        for ev, el in ET.iterparse(f, events=("end",)):
            if el.tag != NS + "row":
                continue
            rn = int(el.get("r"))
            if rn >= 6:
                vals: dict[int, str] = {}
                for c in el.findall(NS + "c"):
                    v = cellval(c, sst).strip()
                    if v:
                        vals[colof(c.get("r"))] = v
                prd = vals.get(5, "")
                spec = vals.get(4, "")
                model = vals.get(10, "")
                if prd:
                    prd_to_spec[prd].add(spec)
                    spec_to_prd[spec].add(prd)
                    if model:
                        model_to_spec[model].add(spec)
            el.clear()

    multi = {p: s for p, s in prd_to_spec.items() if len(s) > 1}
    print(f"品号数(去重)          : {len(prd_to_spec)}")
    print(f"组件规格描述种类      : {len(spec_to_prd)}")
    print(f"同一品号对应多种描述  : {len(multi)}")
    print(f"机型(去重)数          : {len(model_to_spec)}")
    multi_model = {m: s for m, s in model_to_spec.items() if len(s) > 1}
    print(f"同一机型对应多种描述  : {len(multi_model)}")

    print("\n组件规格描述 → 品号数（按品号数倒序，前 25）:")
    for spec, prds in sorted(spec_to_prd.items(), key=lambda kv: -len(kv[1]))[:25]:
        print(f"  [{len(prds):3d}] {spec[:110]}")

    if multi:
        print("\n一个品号出现多种描述（样例）:")
        for p, s in list(multi.items())[:10]:
            print(f"  {p}: {sorted(s)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
