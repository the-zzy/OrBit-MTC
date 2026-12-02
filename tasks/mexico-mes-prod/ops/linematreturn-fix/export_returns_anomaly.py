"""导出墨西哥退料异常清单：Sheet1 线体退料异常、Sheet2 按箱退料异常。

口径：
- 线体退料（LineMatReturn.RtnSource='WIP'）：导出全部历史明细中，线体为空或线体不在
  墨西哥楼层（WorkFloor.FactoryId <> 'FAC1000000U9'）的行。
- 按箱退料（RtnSource='BCTL'）：导出全部历史明细。该流程从不采集线体，
  WorkcenterName 恒为空，批号为 RT 虚拟批（若出现真实批号另行标记）。
"""

from __future__ import annotations

import sys
from pathlib import Path

import pymssql
from openpyxl import Workbook
from openpyxl.styles import Alignment, Font, PatternFill
from openpyxl.utils import get_column_letter

try:
    sys.stdout.reconfigure(encoding="utf-8")
except Exception:
    pass

ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / "scripts"))
from secret_env import load_env  # noqa: E402

OUT = Path(__file__).resolve().parent / "退料异常清单_线体退料_按箱退料_20261202.xlsx"

SQL_WIP = """
SELECT m.LineMatReturnId, m.BoxSN, m.ReturnType, mo.MOName, l.ProductName,
       l.LotSN, l.LotQty, l.NGType, l.NGDesc, l.MatSize,
       ISNULL(l.WorkcenterName, '') AS RtnLine,
       ISNULL(f.WorkFloorName, '') AS FloorName,
       ISNULL(fa.FactoryName, '')  AS FloorFactoryName,
       ISNULL(NULLIF(l.Operator, ''), ISNULL(l.QCChecker, '')) AS Operator,
       ISNULL(su.UserName, '')     AS CreateUserName,
       l.CreateDate
FROM dbo.LineMatReturnLot l WITH (NOLOCK)
INNER JOIN dbo.LineMatReturn m WITH (NOLOCK) ON m.LineMatReturnId = l.LineMatReturnId
LEFT  JOIN dbo.MO mo WITH (NOLOCK) ON mo.MOId = l.MOId
LEFT  JOIN dbo.Workcenter w WITH (NOLOCK) ON w.WorkcenterName = l.WorkcenterName
LEFT  JOIN dbo.WorkFloor f WITH (NOLOCK) ON f.WorkFloorId = w.WorkFloorId
LEFT  JOIN dbo.Factory fa WITH (NOLOCK) ON fa.FactoryId = f.FactoryId
LEFT  JOIN dbo.SysUser su WITH (NOLOCK) ON su.UserId = l.CreateUserId
WHERE m.RtnSource = 'WIP' AND l.IsCancel = 0
  AND ( ISNULL(l.WorkcenterName, '') = ''
        OR f.WorkFloorId IS NULL
        OR f.FactoryId <> 'FAC1000000U9'
        OR f.FactoryId IS NULL )
ORDER BY l.CreateDate, l.LineMatReturnLotId
"""

SQL_BCTL = """
SELECT m.LineMatReturnId, m.BoxSN, m.ReturnType, mo.MOName, l.ProductName,
       l.LotSN, l.LotQty, l.NGType, l.NGDesc, l.MatSize,
       ISNULL(l.WorkcenterName, '') AS RtnLine,
       ISNULL(f.WorkFloorName, '')  AS FloorName,
       ISNULL(NULLIF(l.Operator, ''), ISNULL(l.QCChecker, '')) AS Operator,
       ISNULL(su.UserName, '')      AS CreateUserName,
       l.CreateDate
FROM dbo.LineMatReturnLot l WITH (NOLOCK)
INNER JOIN dbo.LineMatReturn m WITH (NOLOCK) ON m.LineMatReturnId = l.LineMatReturnId
LEFT  JOIN dbo.MO mo WITH (NOLOCK) ON mo.MOId = l.MOId
LEFT  JOIN dbo.Workcenter w WITH (NOLOCK) ON w.WorkcenterName = l.WorkcenterName
LEFT  JOIN dbo.WorkFloor f WITH (NOLOCK) ON f.WorkFloorId = w.WorkFloorId
LEFT  JOIN dbo.SysUser su WITH (NOLOCK) ON su.UserId = l.CreateUserId
WHERE m.RtnSource = 'BCTL' AND l.IsCancel = 0
ORDER BY l.CreateDate, l.LineMatReturnLotId
"""

HEADER_FILL = PatternFill("solid", fgColor="1F4E78")
HEADER_FONT = Font(color="FFFFFF", bold=True)


def write_sheet(ws, headers, rows):
    ws.append(headers)
    for c in range(1, len(headers) + 1):
        cell = ws.cell(row=1, column=c)
        cell.fill = HEADER_FILL
        cell.font = HEADER_FONT
        cell.alignment = Alignment(horizontal="center", vertical="center")
    for r in rows:
        ws.append(r)
    ws.freeze_panes = "A2"
    ws.auto_filter.ref = f"A1:{get_column_letter(len(headers))}{max(ws.max_row, 1)}"
    widths = [16, 20, 10, 14, 18, 22, 10, 12, 20, 8, 14, 12, 14, 12, 14, 20]
    for i, w in enumerate(widths[: len(headers)], start=1):
        ws.column_dimensions[get_column_letter(i)].width = w
    for row in ws.iter_rows(min_row=2, max_row=ws.max_row):
        for cell in row:
            cell.alignment = Alignment(vertical="center")


def main() -> int:
    cfg = load_env("mexico-mes-prod")
    conn = pymssql.connect(
        server=cfg["DB_HOST"],
        port=cfg.get("DB_PORT", "1433"),
        user=cfg["DB_USER"],
        password=cfg["DB_PASSWORD"],
        database="TV",
        charset="UTF-8",
        tds_version="7.3",
        login_timeout=20,
        timeout=180,
    )
    cur = conn.cursor()

    cur.execute(SQL_WIP)
    wip = cur.fetchall()
    cur.execute(SQL_BCTL)
    bctl = cur.fetchall()
    conn.close()

    wb = Workbook()

    ws1 = wb.active
    ws1.title = "线体退料异常"
    h1 = ["退料单号", "箱号", "退货类型", "工单号", "物料", "批号", "数量", "不良类型",
          "不良描述", "尺寸", "退料所填线体", "线体所属楼层", "楼层工厂", "操作员", "创建人", "退料日期"]
    r1 = []
    for row in wip:
        (ret_id, box, rtype, mo, product, lot, qty, ngtype, ngdesc, size,
         line, floor, factory_name, operator, user, dt) = row
        r1.append([ret_id, box, rtype, mo, product, lot, float(qty or 0), ngtype, ngdesc, size,
                   line, floor if floor else "(线体不存在或未挂楼层)",
                   factory_name if factory_name else "", operator, user, dt])
    write_sheet(ws1, h1, r1)

    ws2 = wb.create_sheet("按箱退料异常")
    h2 = ["退料单号", "箱号", "退货类型", "工单号", "物料", "批号", "批号性质", "数量",
          "不良类型", "不良描述", "尺寸", "线体字段", "楼层", "操作员", "创建人", "退料日期"]
    r2 = []
    for row in bctl:
        (ret_id, box, rtype, mo, product, lot, qty, ngtype, ngdesc, size,
         line, floor, operator, user, dt) = row
        kind = "RT虚拟批" if str(lot or "").startswith("RT") else "真实批号（异常）"
        r2.append([ret_id, box, rtype, mo, product, lot, kind, float(qty or 0), ngtype, ngdesc, size,
                   line if line else "(流程未采集)", floor if floor else "", operator, user, dt])
    write_sheet(ws2, h2, r2)

    OUT.parent.mkdir(parents=True, exist_ok=True)
    wb.save(OUT)
    print(f"线体退料异常 {len(r1)} 行；按箱退料异常 {len(r2)} 行")
    print(OUT)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
