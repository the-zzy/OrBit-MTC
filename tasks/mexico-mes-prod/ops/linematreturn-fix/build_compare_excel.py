"""解析改前/改后两份核对输出，生成对比 Excel。"""

from __future__ import annotations

import sys
from pathlib import Path

from openpyxl import Workbook
from openpyxl.styles import Alignment, Font, PatternFill
from openpyxl.utils import get_column_letter

try:
    sys.stdout.reconfigure(encoding="utf-8")
except Exception:
    pass

BASE = Path(__file__).resolve().parent
BEFORE = BASE / "_before.txt"
AFTER = BASE / "_after.txt"
OUT = BASE / "墨西哥退料不良统计_改前改后对比_20261203.xlsx"

NG_TYPES = ["来料不良", "来料破屏", "制程不良", "制程破屏"]


def parse(path: Path):
    lines = path.read_text(encoding="utf-8", errors="replace").splitlines()
    header = None
    rows = []
    for line in lines:
        if line.startswith("楼层|线体|尺寸|类型|"):
            header = line.split("|")
            continue
        if header is None:
            continue
        if not line or line.startswith("--|") or line.startswith("ReturnMessage"):
            if line.startswith("ReturnMessage"):
                break
            continue
        parts = line.split("|")
        if len(parts) != len(header):
            continue
        rows.append(parts)
    return header, rows


def num(v):
    if v is None or v in ("", "NULL"):
        return 0.0
    try:
        return float(v)
    except ValueError:
        return 0.0


def write_matrix(ws, header, rows):
    ws.append(header)
    for r in rows:
        ws.append([num(v) if i >= 4 else v for i, v in enumerate(r)])
    for c in range(1, len(header) + 1):
        cell = ws.cell(row=1, column=c)
        cell.fill = PatternFill("solid", fgColor="1F4E78")
        cell.font = Font(color="FFFFFF", bold=True)
        cell.alignment = Alignment(horizontal="center")
    ws.freeze_panes = "E2"
    ws.auto_filter.ref = f"A1:{get_column_letter(len(header))}{ws.max_row}"
    ws.column_dimensions["A"].width = 10
    ws.column_dimensions["B"].width = 10
    ws.column_dimensions["C"].width = 8
    ws.column_dimensions["D"].width = 14
    for i in range(5, len(header) + 1):
        ws.column_dimensions[get_column_letter(i)].width = 13


def monthly_totals(header, rows):
    months = header[4:]
    in_qty = {m: 0.0 for m in months}
    ng_qty = {m: {t: 0.0 for t in NG_TYPES} for m in months}
    for r in rows:
        kind = r[3]
        for idx, m in enumerate(months):
            v = num(r[4 + idx])
            if kind == "投入":
                in_qty[m] += v
            elif kind in NG_TYPES:
                ng_qty[m][kind] += v
    return months, in_qty, ng_qty


def main() -> int:
    hb, rb = parse(BEFORE)
    ha, ra = parse(AFTER)

    wb = Workbook()
    ws1 = wb.active
    ws1.title = "改前(按楼层工厂)"
    write_matrix(ws1, hb, rb)
    ws2 = wb.create_sheet("改后(按M线体)")
    write_matrix(ws2, ha, ra)

    ws3 = wb.create_sheet("月度汇总对比")
    months, in_b, ng_b = monthly_totals(hb, rb)
    _, in_a, ng_a = monthly_totals(ha, ra)
    head = ["月份", "口径", "投入", "来料不良", "来料破屏", "制程不良", "制程破屏", "不良合计",
            "不良率%"]
    ws3.append(head)
    for m in months:
        for tag, inq, ng in (("改前", in_b, ng_b), ("改后", in_a, ng_a)):
            total_ng = sum(ng[m].values())
            rate = round(total_ng * 100.0 / inq[m], 4) if inq[m] else 0
            ws3.append([m, tag, inq[m], ng[m]["来料不良"], ng[m]["来料破屏"],
                        ng[m]["制程不良"], ng[m]["制程破屏"], total_ng, rate])
    for c in range(1, len(head) + 1):
        cell = ws3.cell(row=1, column=c)
        cell.fill = PatternFill("solid", fgColor="1F4E78")
        cell.font = Font(color="FFFFFF", bold=True)
    for i, w in enumerate([10, 8, 10, 10, 10, 10, 10, 10, 10], start=1):
        ws3.column_dimensions[get_column_letter(i)].width = w

    wb.save(OUT)
    print("改前行数", len(rb), "改后行数", len(ra))
    for m in months:
        print(m, "改前 投入", int(in_b[m]), "不良", int(sum(ng_b[m].values())),
              "| 改后 投入", int(in_a[m]), "不良", int(sum(ng_a[m].values())))
    print(OUT)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
