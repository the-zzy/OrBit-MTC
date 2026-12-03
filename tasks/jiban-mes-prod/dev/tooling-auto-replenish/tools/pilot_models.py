"""取 DIP 车间未来窗口的在产机型清单（第一期工装需求主数据的补录起点）。

只读脚本：不写库，不打印凭据，结果落同目录 CSV，stdout 只打汇总行。

用法：
    .venv/Scripts/python.exe -I tasks/jiban-mes-prod/dev/tooling-auto-replenish/tools/pilot_models.py \
        --env jiban-mes-prod --days 6 --out pilot-models.csv
"""
from __future__ import annotations

import argparse
import csv
import sys
from datetime import date, timedelta
from pathlib import Path

ROOT = Path(__file__).resolve().parents[5]
sys.path.insert(0, str(ROOT / "scripts"))

import pymssql  # noqa: E402
from secret_env import load_env  # noqa: E402

SQL = """
SELECT
    p.prdname                        AS ModelName,
    COUNT(DISTINCT w.WorkcenterName) AS WcCnt,
    COUNT(DISTINCT i.MOId)           AS MOCnt,
    SUM(i.MOScheduleQty)             AS PlanQty,
    MIN(i.MOScheduleDate)            AS FirstDate,
    MAX(i.MOScheduleDate)            AS LastDate,
    COUNT(DISTINCT i.WorkcenterName) AS RawWcCnt
FROM dbo.MOScheduleItem i
INNER JOIN dbo.Workcenter w ON w.WorkcenterId = i.WorkcenterId
INNER JOIN dbo.MO m ON m.MOId = i.MOId
INNER JOIN dbo.Product p ON p.ProductId = m.ProductId
WHERE i.MOScheduleDate >= %s
  AND i.MOScheduleDate <= %s
  AND w.DivisionId = 'DIV1000000WF'
  AND w.WorkcenterName LIKE 'D__'
GROUP BY p.prdname
ORDER BY PlanQty DESC
"""

SQL_WC = """
SELECT w.WorkcenterName AS WcName, COUNT(DISTINCT i.MOId) AS MOCnt, SUM(i.MOScheduleQty) AS PlanQty
FROM dbo.MOScheduleItem i
INNER JOIN dbo.Workcenter w ON w.WorkcenterId = i.WorkcenterId
WHERE i.MOScheduleDate >= %s AND i.MOScheduleDate <= %s
  AND w.DivisionId = 'DIV1000000WF' AND w.WorkcenterName LIKE 'D__'
GROUP BY w.WorkcenterName ORDER BY PlanQty DESC
"""


def connect(env_name: str):
    cfg = load_env(env_name)
    host = cfg.get("DB_HOST") or cfg.get("HOST") or cfg.get("SERVER")
    db = cfg.get("DB_NAME") or cfg.get("DB") or "OrBitXIZC"
    user = cfg.get("DB_USER") or cfg.get("USER") or cfg.get("UID")
    pwd = cfg.get("DB_PASSWORD") or cfg.get("PASSWORD") or cfg.get("PWD")
    port = cfg.get("DB_PORT") or cfg.get("PORT")
    if not (host and db and user):
        raise SystemExit(f"{env_name} 凭据缺少 HOST/DB/USER")
    if port:
        return pymssql.connect(server=host, port=int(port), database=db, user=user,
                               password=pwd, charset="UTF-8")
    return pymssql.connect(server=host, database=db, user=user, password=pwd, charset="UTF-8")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--env", default="jiban-mes-prod")
    ap.add_argument("--days", type=int, default=6, help="含今天在内的窗口天数")
    ap.add_argument("--out", default="pilot-models.csv")
    args = ap.parse_args()

    today = date.today()
    end = today + timedelta(days=args.days - 1)

    conn = connect(args.env)
    cur = conn.cursor()
    cur.execute(SQL, (today, end))
    rows = cur.fetchall()
    out_path = Path(__file__).resolve().parent / args.out
    with out_path.open("w", encoding="utf-8-sig", newline="") as fh:
        writer = csv.writer(fh)
        writer.writerow(["ModelName", "WcCnt", "MOCnt", "PlanQty", "FirstDate", "LastDate"])
        for r in rows:
            writer.writerow([r[0], r[1], r[2], r[3], r[4], r[5]])

    cur.execute(SQL_WC, (today, end))
    wc_rows = cur.fetchall()
    wc_path = out_path.with_name("pilot-workcenters.csv")
    with wc_path.open("w", encoding="utf-8-sig", newline="") as fh:
        writer = csv.writer(fh)
        writer.writerow(["WcName", "MOCnt", "PlanQty"])
        writer.writerows(wc_rows)

    conn.close()
    print(f"window {today}..{end}  models={len(rows)}  workcenters={len(wc_rows)}")
    print(f"out {out_path}")
    print(f"out {wc_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
