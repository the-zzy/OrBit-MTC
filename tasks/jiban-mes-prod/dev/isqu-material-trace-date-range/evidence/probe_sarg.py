"""只读探针 3：对比三种 WHERE 写法在同一组条件下的耗时，验证可 SARG 改写的收益。

在正式库上只跑 SELECT COUNT(*)，不改任何数据、不改过程。
  V1 现状：短路 OR 写法（(列=@参数 OR @参数='')）
  V2 RECOMPILE + 短路 OR 写法
  V3 动态 SQL：参数非空才拼条件（可 SARG）
  V4 纯可 SARG 字面量条件

用法：
  .venv/Scripts/python.exe -I -X utf8 tasks/jiban-mes-prod/dev/isqu-material-trace-date-range/tools/probe_sarg.py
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
OUT = ROOT / "var" / "isqu_probe_sarg.json"
PRODUCT_ID = "PRD100007Y64"   # 30121005004 的 ProductId
START = "2026-12-01"
END = "2026-12-09 23:59:59"


def read_catalog(source: str) -> dict:
    values: dict[str, str] = {}
    for line in (ROOT / "db" / "catalog" / source).read_text(encoding="utf-8-sig").splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, raw = line.split("=", 1)
        values[key.strip()] = raw.strip().strip("'\"")
    return values


def timed(conn, label: str, script: str, params=None):
    """script 里用 %s 占位，由 DECLARE/SET 拼成一条多语句批次执行（只读）。"""
    cur = conn.cursor(as_dict=True)
    started = time.time()
    cur.execute(script, params or ())
    row = cur.fetchone()
    elapsed = time.time() - started
    print(json.dumps({"label": label, "elapsed_s": round(elapsed, 2), "row": row}, ensure_ascii=False))
    return {"label": label, "elapsed_s": round(elapsed, 2), "row": row}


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
        timeout=600,
        as_dict=True,
    )
    out = []
    try:
        decl = (
            "DECLARE @ProductId CHAR(12) = %s, @StartDate DATETIME = %s, @EndDate DATETIME = %s; "
        )

        # V1 现状写法（时间条件同样 OR 包裹）
        v1 = decl + (
            "SELECT COUNT(*) AS cnt FROM dbo.MOLotOnRecord a WITH (NOLOCK) "
            "WHERE (a.LotProductId = @ProductId OR @ProductId = '') "
            "AND (ISNULL(@StartDate,'') = '' OR a.CreateDate >= @StartDate) "
            "AND (ISNULL(@EndDate,'') = '' OR a.CreateDate <= @EndDate)"
        )
        out.append(timed(conn, "V1 现状 OR 写法（产品+时间）", v1,
                         (PRODUCT_ID, START, END)))

        # V2 同样语句加 RECOMPILE（参数嗅探后折叠 OR）
        v2 = decl + (
            "SELECT COUNT(*) AS cnt FROM dbo.MOLotOnRecord a WITH (NOLOCK) "
            "WHERE (a.LotProductId = @ProductId OR @ProductId = '') "
            "AND (ISNULL(@StartDate,'') = '' OR a.CreateDate >= @StartDate) "
            "AND (ISNULL(@EndDate,'') = '' OR a.CreateDate <= @EndDate) "
            "OPTION (RECOMPILE)"
        )
        out.append(timed(conn, "V2 OR 写法 + RECOMPILE（产品+时间）", v2,
                         (PRODUCT_ID, START, END)))

        # V3 可 SARG：产品 + 时间
        v3 = decl + (
            "SELECT COUNT(*) AS cnt FROM dbo.MOLotOnRecord a WITH (NOLOCK) "
            "WHERE a.LotProductId = @ProductId "
            "AND a.CreateDate >= @StartDate AND a.CreateDate <= @EndDate"
        )
        out.append(timed(conn, "V3 可 SARG（产品+时间）", v3,
                         (PRODUCT_ID, START, END)))

        # V4 只有时间条件（模拟用户只填日期）
        v4 = decl + (
            "SELECT COUNT(*) AS cnt FROM dbo.MOLotOnRecord a WITH (NOLOCK) "
            "WHERE a.CreateDate >= @StartDate AND a.CreateDate <= @EndDate"
        )
        out.append(timed(conn, "V4 可 SARG（仅时间）", v4, (PRODUCT_ID, START, END)))
    finally:
        conn.close()

    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(out, ensure_ascii=False, indent=2), encoding="utf-8")
    print("written:", OUT)


if __name__ == "__main__":
    main()
