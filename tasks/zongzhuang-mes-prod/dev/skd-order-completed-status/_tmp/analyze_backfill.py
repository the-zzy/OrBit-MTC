# -*- coding: utf-8 -*-
"""只读分析某时间范围内 SKD 订单按新口径（排除 508 + 假机）的完成候选数量。
用法：python analyze_backfill.py <from yyyy-mm-dd> <to yyyy-mm-dd>
"""
import sys
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[5]
sys.path.insert(0, str(ROOT / "scripts"))
from secret_env import load_env  # noqa: E402

import pymssql  # noqa: E402

ENV = "zongzhuang-mes-prod"


def read_env_lines(path: Path) -> dict:
    values = {}
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        k, v = line.split("=", 1)
        values[k.strip()] = v.strip().strip("'\"")
    return values


def connect():
    catalog = read_env_lines(ROOT / "db" / "catalog" / ENV)
    sec = load_env(ENV)
    return pymssql.connect(
        server=sec.get("DB_HOST") or catalog.get("HOST", ""),
        port=int(sec.get("DB_PORT") or "1433"),
        user=sec.get("DB_USER", ""),
        password=sec.get("DB_PASSWORD", ""),
        database=catalog.get("DB", ""),
        login_timeout=10,
        timeout=300,
        as_dict=True,
    )


SQL = r"""
WITH Ord AS (
    SELECT  SKDOrderInfoId, OrderNo, MainState, CompleteTime, CreateTime
    FROM    dbo.SKDOrderInfo WITH (NOLOCK)
    WHERE   CreateTime >= %s AND CreateTime < %s
),
Items AS (
    SELECT  i.SKDOrderInfoId, ISNULL(i.TotalQty, 0) AS TotalQty,
            ISNULL(p.RealQty, 0) AS RealQty
    FROM    dbo.SKDOrderItem i WITH (NOLOCK)
    JOIN    Ord o ON o.SKDOrderInfoId = i.SKDOrderInfoId
    OUTER APPLY (
        SELECT  SUM(c.RealQty) AS RealQty
        FROM    dbo.KDOrderItem b WITH (NOLOCK)
        JOIN    dbo.KDBoxItem c WITH (NOLOCK) ON c.KDOrderItemId = b.KDOrderItemId
        JOIN    dbo.KDBoxInfo d WITH (NOLOCK) ON d.KDBoxInfoId = c.KDBoxInfoId
        WHERE   b.SKDOrderItemId = i.SKDOrderItemId
          AND   c.IsCancel = 0 AND c.IsGift = N'否'
          AND   b.IsCancel = 0 AND d.IsCancel = 0
    ) p
    WHERE   ISNULL(LTRIM(RTRIM(i.MtcPartNo)), N'') NOT LIKE N'508%%'
      AND   ISNULL(LTRIM(RTRIM(i.BoxUnit)), N'') <> N'假机'
),
Stat AS (
    SELECT  SKDOrderInfoId,
            COUNT(*) AS ItemCnt,
            SUM(TotalQty) AS TotalQty,
            SUM(CASE WHEN RealQty <> TotalQty THEN 1 ELSE 0 END) AS BadCnt
    FROM    Items
    GROUP BY SKDOrderInfoId
),
LastBox AS (
    SELECT  k.OrderName, MAX(bi.CreateDate) AS LastDate
    FROM    dbo.KDOrderInfo k WITH (NOLOCK)
    JOIN    Ord o ON o.OrderNo = k.OrderName
    JOIN    dbo.KDBoxItem bi WITH (NOLOCK)
            ON bi.KDOrderInfoId = k.KDOrderInfoId AND bi.IsCancel = 0
    GROUP BY k.OrderName
)
SELECT  LEFT(CONVERT(varchar(7), o.CreateTime, 120), 7) AS ym,
        COUNT(*) AS orders,
        SUM(CASE WHEN ISNULL(o.MainState, N'') = N'7' THEN 1 ELSE 0 END) AS done7,
        SUM(CASE WHEN ISNULL(o.MainState, N'') <> N'7' AND s.ItemCnt > 0
                  AND s.TotalQty > 0 AND s.BadCnt = 0 THEN 1 ELSE 0 END) AS new_candidate,
        SUM(CASE WHEN ISNULL(o.MainState, N'') <> N'7' AND s.ItemCnt > 0
                  AND s.TotalQty > 0 AND s.BadCnt = 0 AND lb.LastDate IS NULL
                 THEN 1 ELSE 0 END) AS cand_no_lastbox,
        SUM(CASE WHEN ISNULL(o.MainState, N'') = N'7' AND o.CompleteTime IS NULL
                 THEN 1 ELSE 0 END) AS done7_no_time
FROM    Ord o
LEFT JOIN Stat s ON s.SKDOrderInfoId = o.SKDOrderInfoId
LEFT JOIN LastBox lb ON lb.OrderName = o.OrderNo
GROUP BY LEFT(CONVERT(varchar(7), o.CreateTime, 120), 7)
ORDER BY ym
"""


def main():
    start, end = sys.argv[1], sys.argv[2]
    conn = connect()
    cur = conn.cursor()
    cur.execute(SQL, (start, end))
    rows = cur.fetchall()
    conn.close()
    print(json.dumps(rows, ensure_ascii=False, indent=2, default=str))


if __name__ == "__main__":
    main()
