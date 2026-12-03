"""总装侧执行结果：解析 TV07 输出，与墨西哥直连结果逐行双向对比，生成 Excel。"""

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
TV = BASE / "_tv_result.txt"
MX = BASE / "_after.txt"
OUT = BASE / "总装执行_退料不良统计_20261203.xlsx"


def parse(path: Path):
    header = None
    rows = []
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        if line.startswith("楼层|线体|尺寸|类型|"):
            header = line.split("|")
            continue
        if header is None:
            continue
        if line.startswith("ReturnMessage"):
            break
        if not line or line.startswith("--|"):
            continue
        parts = line.split("|")
        if len(parts) != len(header):
            continue
        rows.append(tuple(parts))
    return header, rows


def write_sheet(ws, header, rows):
    ws.append(header)
    for r in rows:
        ws.append([None if v == "NULL" else v for v in r])
    for c in range(1, len(header) + 1):
        cell = ws.cell(row=1, column=c)
        cell.fill = PatternFill("solid", fgColor="1F4E78")
        cell.font = Font(color="FFFFFF", bold=True)
        cell.alignment = Alignment(horizontal="center")
    ws.freeze_panes = "E2"
    ws.auto_filter.ref = f"A1:{get_column_letter(len(header))}{ws.max_row}"
    for i in range(1, len(header) + 1):
        ws.column_dimensions[get_column_letter(i)].width = 14 if i > 4 else 9


def main() -> int:
    h_tv, r_tv = parse(TV)
    h_mx, r_mx = parse(MX)

    only_tv = sorted(set(r_tv) - set(r_mx))
    only_mx = sorted(set(r_mx) - set(r_tv))

    wb = Workbook()
    ws = wb.active
    ws.title = "总装执行结果"
    write_sheet(ws, h_tv, r_tv)

    ws2 = wb.create_sheet("与墨西哥直连核对")
    ws2.append(["项目", "值"])
    ws2.append(["总装行数", len(r_tv)])
    ws2.append(["墨西哥直连行数", len(r_mx)])
    ws2.append(["仅总装有(行)", len(only_tv)])
    ws2.append(["仅墨西哥有(行)", len(only_mx)])
    ws2.append(["结论", "一致(0 差异)" if not only_tv and not only_mx else "存在差异"])
    for row in only_tv[:50]:
        ws2.append(["仅总装", " | ".join(row)])
    for row in only_mx[:50]:
        ws2.append(["仅墨西哥", " | ".join(row)])
    ws2.column_dimensions["A"].width = 18
    ws2.column_dimensions["B"].width = 100

    wb.save(OUT)
    print(f"总装 {len(r_tv)} 行 / 墨西哥 {len(r_mx)} 行；仅总装 {len(only_tv)}，仅墨西哥 {len(only_mx)}")
    print(OUT)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
