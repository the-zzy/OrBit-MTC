"""模拟 MES 客户端的「导入 Excel」动作，验证需求5 全链路。

链路：Excel 正表 → 展开成 (日期×工单) → DataSet XML → dbo.ToolingPlanImportDoMethod
      → dbo.DIPPlan → dbo.ToolingPrepCheckDoMethod → 核对结果

这个脚本同时是**客户端脚本的契约**：XML 的元素名、顺序、字段名，
都必须和 tools/ 下这个脚本一致（客户端 ObjectScript 照抄即可）。

用法：
    .venv/Scripts/python.exe -I tasks/jiban-mes-prod/dev/tooling-auto-replenish/tools/simulate_import.py \
        --env jiban-mes-prod [--plan-date 2026-11-10] [--skip-import]
"""
from __future__ import annotations

import argparse
import re
import sys
import zipfile
import xml.etree.ElementTree as ET
from datetime import date, datetime, timedelta
from pathlib import Path

ROOT = Path(__file__).resolve().parents[5]
sys.path.insert(0, str(ROOT / "scripts"))

try:
    sys.stdout.reconfigure(encoding="utf-8")
except Exception:
    pass

NS = "{http://schemas.openxmlformats.org/spreadsheetml/2006/main}"
XLSX = ROOT / "tasks/jiban-mes-prod/dev/tooling-auto-replenish/DIP-2车间生产计划表2026-11-09.xlsx"

COL_DATE_START = 26   # Z 列起是日期
COL_SPEC = 4         # D 组件规格描述
COL_PRD = 5          # E 品号
COL_LINE = 6         # F 线别
COL_MO = 7           # G 工单号
COL_MODEL = 10       # J 机型
FIRST_DATA_ROW = 6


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


def read_plan(xlsx: Path):
    """返回 (batch_no, rows) —— rows 是展开后的 (日期, 线别, 工单号, 品号, 机型, 数量)。"""
    z = zipfile.ZipFile(xlsx)
    sst = load_sst(z)

    rows_by_rn: dict[int, dict[int, str]] = {}
    with z.open("xl/worksheets/sheet1.xml") as f:
        for ev, el in ET.iterparse(f, events=("end",)):
            if el.tag != NS + "row":
                continue
            rn = int(el.get("r"))
            vals: dict[int, str] = {}
            for c in el.findall(NS + "c"):
                v = cellval(c, sst).strip()
                if v:
                    vals[colof(c.get("r"))] = v
            rows_by_rn[rn] = vals
            el.clear()

    # 第 3 行：Z 列起是日期序列号
    date_cols: dict[int, str] = {}
    for c, v in rows_by_rn.get(3, {}).items():
        if c >= COL_DATE_START:
            try:
                dt = (datetime(1899, 12, 30) + timedelta(days=int(float(v)))).date()
            except (TypeError, ValueError):
                continue
            date_cols[c] = dt.isoformat()

    # 制表日期（第 2 行 Z 列文本），作批次号
    batch_no = ""
    raw = rows_by_rn.get(2, {}).get(COL_DATE_START, "")
    if raw:
        m = re.search(r"(\d{4}-\d{2}-\d{2})", raw)
        batch_no = m.group(1) if m else raw[:40]

    out = []
    for rn in sorted(rows_by_rn):
        if rn < FIRST_DATA_ROW:
            continue
        vals = rows_by_rn[rn]
        prd = vals.get(COL_PRD, "")
        if not prd:
            continue
        line = vals.get(COL_LINE, "")
        mo = vals.get(COL_MO, "")
        model = vals.get(COL_MODEL, "")
        for c, dstr in date_cols.items():
            qty = vals.get(c, "")
            if qty in (None, ""):
                continue
            try:
                q = float(qty)
            except ValueError:
                continue
            if q <= 0:
                continue
            out.append((dstr, line, mo, prd, model, q))
    return batch_no, out


def esc(v) -> str:
    s = "" if v is None else str(v)
    return (s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
             .replace('"', "&quot;").replace("'", "&apos;"))


def to_xml(rows) -> str:
    parts = ["<?xml version=\"1.0\" encoding=\"utf-8\"?><NewDataSet>"]
    for d, line, mo, prd, model, qty in rows:
        parts.append("<Table1>")
        parts.append(f"<PlanDate>{esc(d)}</PlanDate>")
        parts.append(f"<WorkcenterName>{esc(line)}</WorkcenterName>")
        parts.append(f"<MOName>{esc(mo)}</MOName>")
        parts.append(f"<ProductName>{esc(prd)}</ProductName>")
        parts.append(f"<ModelName>{esc(model)}</ModelName>")
        parts.append(f"<PlanQty>{esc(qty)}</PlanQty>")
        parts.append("</Table1>")
    parts.append("</NewDataSet>")
    return "".join(parts)


def connect(env_name: str):
    import pymssql
    from secret_env import load_env
    cfg = load_env(env_name)
    host = cfg.get("DB_HOST")
    db = cfg.get("DB_NAME") or cfg.get("DB") or "OrBitXIZC"
    user = cfg.get("DB_USER")
    pwd = cfg.get("DB_PASSWORD")
    port = cfg.get("DB_PORT")
    # autocommit=True：过程里用了 SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED，
    # 若客户端开显式事务会报 3930（事务不支持写日志）。MES 客户端本身无显式事务。
    if port:
        return pymssql.connect(server=host, port=int(port), database=db, user=user,
                               password=pwd, charset="UTF-8", autocommit=True)
    return pymssql.connect(server=host, database=db, user=user, password=pwd, charset="UTF-8",
                           autocommit=True)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--env", default="jiban-mes-prod")
    ap.add_argument("--plan-date", default="", help="核对日期，默认取 Excel 里的第一天")
    ap.add_argument("--skip-import", action="store_true")
    ap.add_argument("--batch-no", default="", help="覆盖批次号（模拟新版 Excel 制表日期变了）")
    ap.add_argument("--xml-out", default="")
    args = ap.parse_args()

    batch_no, rows = read_plan(XLSX)
    if args.batch_no:
        batch_no = args.batch_no
    print(f"批次号(制表日期): {batch_no}")
    print(f"展开后的(日期×工单)行数: {len(rows)}")
    dates = sorted({r[0] for r in rows})
    print(f"日期范围: {dates[0]} ~ {dates[-1]}  共 {len(dates)} 天")

    xml = to_xml(rows)
    if args.xml_out:
        Path(args.xml_out).write_text(xml, encoding="utf-8")
        print(f"XML 已落盘: {args.xml_out}  ({len(xml)} 字符)")

    conn = connect(args.env)
    cur = conn.cursor()

    if not args.skip_import:
        cur.execute(
            """
            DECLARE @m NVARCHAR(MAX)
            EXEC dbo.ToolingPlanImportDoMethod
                @I_ReturnMessage = @m OUTPUT,
                @I_OrBitUserId = N'AIAssistant',
                @I_ResourceId  = N'',
                @BatchNo      = %s,
                @SheetName    = N'正表',
                @LineCount    = %s,
                @XMlData      = %s
            SELECT @m AS Msg
            """,
            (batch_no, str(len(rows)), xml),
        )
        msg_row = cur.fetchone()
        print(f"导入结果: {msg_row[0] if msg_row else '(无返回)'}")

        cur.execute("SELECT COUNT(*), COUNT(DISTINCT WorkcenterName), COUNT(DISTINCT ProductId), "
                    "MIN(PlanDate), MAX(PlanDate) FROM dbo.DIPPlan WITH(NOLOCK) WHERE BatchNo = %s",
                    (batch_no,))
        n, wc, prd, dmin, dmax = cur.fetchone()
        print(f"DIPPlan 落库: {n} 行 / {wc} 条线体 / {prd} 个品号 / {dmin}~{dmax}")

    plan_date = args.plan_date or dates[0]
    print(f"\n=== 核对 {plan_date} ===")
    cur.execute(
        """
        DECLARE @m NVARCHAR(MAX)
        EXEC dbo.ToolingPrepCheckDoMethod
            @I_ReturnMessage = @m OUTPUT,
            @I_OrBitUserId = N'AIAssistant',
            @PlanDate = %s
        """,
        (plan_date,),
    )
    rows_out = cur.fetchall()
    cols = [d[0] for d in cur.description]
    print("列: " + " | ".join(cols))

    sums = [r for r in rows_out if r[0] == "SUM"]
    details = [r for r in rows_out if r[0] == "DETAIL"]
    misses = [r for r in rows_out if r[0] == "MISS"]
    print(f"\n汇总行 {len(sums)} / 明细行 {len(details)} / 未挂组合 {len(misses)}")

    if sums:
        print("\n-- 按工具类型汇总 --")
        for r in sums:
            print("  " + " | ".join(f"{c}={v}" for c, v in zip(cols, r) if v not in (None, "")))
    if misses:
        print("\n-- 未挂工具类别组的品号（前 10）--")
        for r in misses[:10]:
            print("  " + " | ".join(f"{c}={v}" for c, v in zip(cols, r) if v not in (None, "")))
    conn.close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
