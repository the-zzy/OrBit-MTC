"""量一下 B 面完成数量两种口径、以及防重判断的耗时（只读）。

用法：.venv/Scripts/python.exe -I -X utf8 tasks/jiban-mes-prod/dev/dsss-bside-finish-qty/bench_finish_qty.py
"""

from __future__ import annotations

import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / "scripts"))

import pymssql  # noqa: E402
from secret_env import load_env  # noqa: E402


def connect():
    cfg = load_env("jiban-mes-prod")
    return pymssql.connect(
        server=cfg.get("DB_HOST") or "172.16.9.111",
        port=int(cfg.get("DB_PORT") or 1433),
        user=cfg.get("DB_USER"),
        password=cfg.get("DB_PASSWORD"),
        database="OrBitXIZC",
        login_timeout=10,
        timeout=120,
    )


def timed(conn, sql, params, rounds=3):
    best = None
    value = None
    for _ in range(rounds):
        start = time.perf_counter()
        cursor = conn.cursor()
        cursor.execute(sql, params)
        row = cursor.fetchone()
        cursor.close()
        elapsed = (time.perf_counter() - start) * 1000
        best = elapsed if best is None else min(best, elapsed)
        value = row[0] if row else None
    return round(best, 1), value


OLD_COUNT = """
SET NOCOUNT ON;
DECLARE @q INT;
SELECT @q = COUNT(FrameQnty) FROM dbo.DCBotMinScan WITH (NOLOCK) WHERE MOId = %s AND Side = 'B';
SELECT @q;
"""

NEW_DEDUP = """
SET NOCOUNT ON;
DECLARE @q INT;
SELECT @q = ISNULL(SUM(x.Qty), 0)
FROM ( SELECT LotSN, MAX(FrameQnty) AS Qty
       FROM   dbo.DCBotMinScan WITH (NOLOCK)
       WHERE  MOId = %s AND Side = 'B'
       GROUP BY LotSN ) x;
SELECT @q;
"""

ROW_COUNT = """
SET NOCOUNT ON;
SELECT COUNT(*) FROM dbo.DCBotMinScan WITH (NOLOCK) WHERE MOId = %s AND Side = 'B';
"""

GUARD_OLD = """
SET NOCOUNT ON;
SELECT COUNT(*) FROM dbo.DCBotMinScan WITH (NOLOCK)
WHERE LotSN = %s AND Side = 'B' AND SpecificationId = 'SPE10000019B';
"""

GUARD_NEW = """
SET NOCOUNT ON;
SELECT COUNT(*) FROM dbo.DCBotMinScan WITH (NOLOCK)
WHERE LotSN = %s AND Side = 'B'
  AND (SpecificationId = 'SPE10000019B' OR LTRIM(RTRIM(SpecificationId)) = '');
"""


def main() -> None:
    conn = connect()
    try:
        print("== 完成数量口径（每工单 3 轮取最快）==")
        for mo in ("MOD10000K4MH", "MOD10000KCIN", "MOD10000KHYA", "MOD10000KGP8"):
            rows, cnt = timed(conn, ROW_COUNT, (mo,), rounds=1)
            old_ms, old_v = timed(conn, OLD_COUNT, (mo,))
            new_ms, new_v = timed(conn, NEW_DEDUP, (mo,))
            print(f"  {mo}: 行数 {cnt} | 旧 COUNT {old_ms} ms -> {old_v} | 新去重 {new_ms} ms -> {new_v}")

        print("== 防重判断（单批号 seek）==")
        for lot in ("1011270116-05435", "1011270116-05703", "534VC1562M10/1011279507-08709"):
            old_ms, old_v = timed(conn, GUARD_OLD, (lot,))
            new_ms, new_v = timed(conn, GUARD_NEW, (lot,))
            print(f"  {lot}: 旧 {old_ms} ms -> 命中 {old_v} | 新 {new_ms} ms -> 命中 {new_v}")
    finally:
        conn.close()


if __name__ == "__main__":
    main()
