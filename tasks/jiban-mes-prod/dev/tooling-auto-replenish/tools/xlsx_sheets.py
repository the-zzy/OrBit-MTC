"""列出 Excel 全部 sheet 的名称与表头（前几行非空单元格），用于确认表结构口径。

用法：
    .venv/Scripts/python.exe -I tasks/jiban-mes-prod/dev/tooling-auto-replenish/tools/xlsx_sheets.py <xlsx> [前几行]
"""
from __future__ import annotations

import re
import sys
import zipfile
import xml.etree.ElementTree as ET

try:
    sys.stdout.reconfigure(encoding="utf-8")
except Exception:
    pass

NS = "{http://schemas.openxmlformats.org/spreadsheetml/2006/main}"
RNS = "{http://schemas.openxmlformats.org/package/2006/relationships}"


def colof(ref: str) -> int:
    m = re.match(r"([A-Z]+)", ref)
    n = 0
    for ch in m.group(1):
        n = n * 26 + ord(ch) - 64
    return n


def colname(n: int) -> str:
    s = ""
    while n:
        n, r = divmod(n - 1, 26)
        s = chr(65 + r) + s
    return s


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
    path = sys.argv[1]
    head = int(sys.argv[2]) if len(sys.argv) > 2 else 6
    z = zipfile.ZipFile(path)
    sst = load_sst(z)

    wb = ET.fromstring(z.read("xl/workbook.xml"))
    rels = ET.fromstring(z.read("xl/_rels/workbook.xml.rels"))
    relmap = {r.get("Id"): r.get("Target") for r in rels}

    sheets = []
    for sh in wb.iter(NS + "sheet"):
        rid = sh.get("{http://schemas.openxmlformats.org/officeDocument/2006/relationships}id")
        target = relmap.get(rid, "")
        if not target.startswith("xl/"):
            target = "xl/" + target.lstrip("/")
        sheets.append((sh.get("name"), target))

    print(f"file: {path}")
    print(f"sheets: {len(sheets)}")
    for name, target in sheets:
        print(f"\n===== [{name}] {target} =====")
        try:
            f = z.open(target)
        except KeyError:
            print("  (无法读取)")
            continue
        printed = 0
        for ev, el in ET.iterparse(f, events=("end",)):
            if el.tag != NS + "row":
                continue
            rn = int(el.get("r"))
            if rn > head:
                el.clear()
                break
            cells = []
            for c in el.findall(NS + "c"):
                val = cellval(c, sst)
                if val not in (None, ""):
                    cells.append(f"{colname(colof(c.get('r')))}={val}")
            if cells:
                print(f"  r{rn}: " + " | ".join(cells)[:400])
                printed += 1
            el.clear()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
