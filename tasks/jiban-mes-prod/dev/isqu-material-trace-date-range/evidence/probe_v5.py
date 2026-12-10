"""只读探针 5：对比「现状写法」与「V5 可 SARG 写法」在同一组条件下的耗时。

V5 的改动点：
  1) HitLots 的两个条件不再用 `(列=@参数 OR @参数='')`，参数非空才进 WHERE（可 SARG）
  2) 主查询的 a 侧条件（LotSN / LotProductId / CreateDate 区间）同样按需拼接
  3) b 侧条件（ProductionDateCode / VendorId / ProductionLotNO）同样按需拼接
其余（Chain / ReelMap / ExtMap 递归与映射、列与列序、vendorsn 分支）保持 V4 原样。

在正式库上只跑 SELECT，不改过程、不写数据。
用法：
  .venv/Scripts/python.exe -I -X utf8 tasks/jiban-mes-prod/dev/isqu-material-trace-date-range/tools/probe_v5.py
"""

from __future__ import annotations

import json
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[5]
sys.path.insert(0, str(ROOT / "scripts"))

from secret_env import load_env

import pymssql

SOURCE = "jiban-mes-prod"
OUT = ROOT / "var" / "isqu_probe_v5.json"
PRODUCT_ID = "PRD100007Y64"     # 30121005004 的 ProductId
START = "2026-12-01"
END = "2026-12-09 23:59:59"

DECL = (
    "DECLARE @ProductId CHAR(12) = %s, @dtStart DATETIME = %s, @dtEnd DATETIME = %s; "
)

HEAD = """
;WITH HitLots AS
(
    SELECT DISTINCT a.LotSN
    FROM    dbo.MOLotOnRecord a WITH ( NOLOCK )
    WHERE   %s
),
Chain AS
(
    SELECT  w.LotSN, w.LotSN AS RootLotSN, w.OriginalLotSN, 0 AS Lvl
    FROM    dbo.WW_RMInventory w WITH ( NOLOCK )
    WHERE   w.LotSN IN ( SELECT LotSN FROM HitLots )
    UNION ALL
    SELECT  w.LotSN, c.RootLotSN, w.OriginalLotSN, c.Lvl + 1
    FROM    Chain c
    JOIN    dbo.WW_RMInventory w WITH ( NOLOCK )
            ON w.LotSN = c.OriginalLotSN
           AND ISNULL(c.OriginalLotSN, '') <> ''
           AND c.OriginalLotSN <> c.LotSN
    WHERE   c.Lvl < 20
),
ReelMap AS
(
    SELECT  c.RootLotSN, MAX(pt.reelId) AS reelId, MAX(pt.itemBarcode) AS itemBarcode
    FROM    Chain c
    JOIN    dbo.ProductTask pt WITH ( NOLOCK )
            ON pt.RelateSN = c.LotSN AND ISNULL(pt.reelId, '') <> ''
    GROUP BY c.RootLotSN
),
ExtMap AS
(
    SELECT  c.RootLotSN, MIN(e.VendorSn) AS VendorSn
    FROM    Chain c
    JOIN    dbo.WW_RMinventoryExt e WITH ( NOLOCK )
            ON e.Lotsn = c.LotSN AND ISNULL(e.VendorSn, '') <> ''
    GROUP BY c.RootLotSN
)
SELECT DISTINCT
        a.CreateDate, d.prdname AS ProductName, d.ProductDescription, h.CustomerName, c.SOName,
        RIGHT(c.MOName, 10) AS MOName, c.MOQtyRequired, a.LotSN, e.prdname AS LotProductName, a.BeginQty,
        a.UnLoadQty, a.MachineNumber, a.Side, a.SLotNO, b.LotQty, b.ProductionDateCode,
        f.VendorName + ' ' + f.VendorAbbr AS VendorName,
        CASE WHEN rm.reelId IS NOT NULL THEN rm.reelId ELSE b.ProductionLotNO END AS ProductionLotNO,
        CASE WHEN rm.itemBarcode IS NOT NULL THEN rm.itemBarcode
             WHEN em.VendorSn IS NOT NULL THEN em.VendorSn
             WHEN ISNULL(we.VendorSn, '') <> '' THEN we.VendorSn
             WHEN ext.VendorSn <> '' THEN ext.VendorSn
             WHEN exti.VendorSn <> '' THEN exti.VendorSn
             ELSE wwr.VendorSn END AS vendorsn
FROM    dbo.MOLotOnRecord a WITH ( NOLOCK )
LEFT JOIN dbo.WW_RMInventory b WITH ( NOLOCK ) ON b.LotSN = a.LotSN
LEFT JOIN dbo.MO c WITH ( NOLOCK ) ON c.MOId = a.MOId
LEFT JOIN dbo.Product d WITH ( NOLOCK ) ON d.ProductId = a.ProductId
LEFT JOIN dbo.Product e WITH ( NOLOCK ) ON e.ProductId = a.LotProductId
LEFT JOIN dbo.Vendor f WITH ( NOLOCK ) ON f.VendorId = b.VendorId
LEFT JOIN dbo.WW_RMinventoryExt we WITH ( NOLOCK ) ON b.WWId = we.WWID
LEFT JOIN ReelMap rm WITH ( NOLOCK ) ON rm.RootLotSN = a.LotSN
LEFT JOIN ExtMap  em WITH ( NOLOCK ) ON em.RootLotSN = a.LotSN
LEFT JOIN dbo.MergeRmSn mr (NOLOCK) ON mr.ParentenSn = a.LotSN
LEFT JOIN dbo.WW_RMinventoryExt wwr (NOLOCK) ON wwr.Lotsn = mr.Lotsn AND wwr.VendorSn <> ''
LEFT JOIN dbo.WW_RMInventory wwm (NOLOCK) ON wwm.LotSN = a.LotSN
LEFT JOIN dbo.WW_RMinventoryExt ext (NOLOCK) ON ext.Lotsn = wwm.OriginalLotSN AND ext.VendorSn <> ''
LEFT JOIN dbo.MergeRmSn mri (NOLOCK) ON mri.ParentenSn = a.LotSN
LEFT JOIN dbo.WW_RMInventory wwmi (NOLOCK) ON wwmi.LotSN = mri.LotSN AND wwmi.OriginalLotSN <> ''
LEFT JOIN dbo.WW_RMinventoryExt exti (NOLOCK) ON exti.Lotsn = wwmi.OriginalLotSN AND exti.VendorSn <> ''
LEFT JOIN dbo.SO g WITH ( NOLOCK ) ON g.SOName = c.SOName
LEFT JOIN dbo.Customer h WITH ( NOLOCK ) ON h.CustomerId = g.CustomerId
WHERE   %s
OPTION ( MAXRECURSION 100 );
"""

# 现状写法（不可 SARG）
OLD_HIT = "(a.LotSN = @MLotSN OR @MLotSN = '') AND (a.LotProductId = @ProductId OR @ProductId = '')"
OLD_WHERE = (
    "(a.LotSN = @MLotSN OR @MLotSN = '') AND (a.LotProductId = @ProductId OR @ProductId = '') "
    "AND (b.ProductionDateCode = @DateCode OR @DateCode = '') "
    "AND (b.VendorId = @VendorId OR @VendorId = '') "
    "AND (b.ProductionLotNO = @ProductionLotNO OR @ProductionLotNO = '') "
    "AND (ISNULL(@StartDate,'') = '' OR a.CreateDate >= @dtStart) "
    "AND (ISNULL(@EndDate,'') = '' OR a.CreateDate <= @dtEnd)"
)

# V5 写法（可 SARG，参数非空才进 WHERE）
NEW_HIT = "a.LotProductId = @ProductId AND a.CreateDate >= @dtStart AND a.CreateDate <= @dtEnd"
NEW_WHERE = (
    "a.LotProductId = @ProductId AND a.CreateDate >= @dtStart AND a.CreateDate <= @dtEnd"
)


def read_catalog(source: str) -> dict:
    values: dict[str, str] = {}
    for line in (ROOT / "db" / "catalog" / source).read_text(encoding="utf-8-sig").splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, raw = line.split("=", 1)
        values[key.strip()] = raw.strip().strip("'\"")
    return values


def timed(conn, label: str, sql: str, params):
    cur = conn.cursor(as_dict=True)
    started = time.time()
    cur.execute(sql, params)
    rows = cur.fetchall()
    elapsed = time.time() - started
    print(json.dumps({"label": label, "elapsed_s": round(elapsed, 2), "row_count": len(rows)}, ensure_ascii=False))
    return {"label": label, "elapsed_s": round(elapsed, 2), "row_count": len(rows)}


def main() -> None:
    cfg = dict(load_env(SOURCE))
    cfg.update(read_catalog(SOURCE))
    conn = pymssql.connect(
        server=cfg.get("DB_HOST") or cfg.get("HOST", ""),
        port=int(cfg.get("DB_PORT") or "1433"),
        user=cfg.get("DB_USER", ""),
        password=cfg.get("DB_PASSWORD", ""),
        database=cfg.get("DB", ""),
        login_timeout=10,
        timeout=900,
        as_dict=True,
    )
    out = []
    try:
        old_decl = (
            "DECLARE @MLotSN NVARCHAR(50) = '', @ProductId CHAR(12) = %s, @DateCode NVARCHAR(50) = '', "
            "@VendorId CHAR(12) = '', @ProductionLotNO NVARCHAR(50) = '', "
            "@StartDate NVARCHAR(50) = '', @EndDate NVARCHAR(50) = '', "
            "@dtStart DATETIME = %s, @dtEnd DATETIME = %s; "
        )
        new_decl = DECL

        out.append(timed(conn, "现状写法（产品+时间窗）",
                         old_decl + (HEAD % (OLD_HIT, OLD_WHERE)), (PRODUCT_ID, START, END)))
        out.append(timed(conn, "V5 可SARG写法（产品+时间窗）",
                         new_decl + (HEAD % (NEW_HIT, NEW_WHERE)), (PRODUCT_ID, START, END)))
        out.append(timed(conn, "V5 可SARG写法复跑",
                         new_decl + (HEAD % (NEW_HIT, NEW_WHERE)), (PRODUCT_ID, START, END)))
    finally:
        conn.close()

    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(out, ensure_ascii=False, indent=2), encoding="utf-8")
    print("written:", OUT)


if __name__ == "__main__":
    main()
