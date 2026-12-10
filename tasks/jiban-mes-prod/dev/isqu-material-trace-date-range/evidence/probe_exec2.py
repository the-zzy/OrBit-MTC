"""只读探针 2：按用户实际条件复现 ISQU 物料追溯查询。

已知：30121005004 是 Product.prdname / ProductRoot.ProductName（当前料号），
不是 MOLotOnRecord.LotSN（批号，形如 RAKTHD0000...）。上一轮把它当主批号传，返回 0 行。

用法：
  .venv/Scripts/python.exe -I -X utf8 tasks/jiban-mes-prod/dev/isqu-material-trace-date-range/tools/probe_exec2.py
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
OUT = ROOT / "var" / "isqu_probe2.json"


def read_catalog(source: str) -> dict:
    values: dict[str, str] = {}
    for line in (ROOT / "db" / "catalog" / source).read_text(encoding="utf-8-sig").splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, raw = line.split("=", 1)
        values[key.strip()] = raw.strip().strip("'\"")
    return values


def connect(cfg: dict):
    return pymssql.connect(
        server=cfg.get("DB_HOST") or cfg.get("HOST", ""),
        port=int(cfg.get("DB_PORT") or "1433"),
        user=cfg.get("DB_USER", ""),
        password=cfg.get("DB_PASSWORD", ""),
        database=cfg.get("DB", ""),
        login_timeout=10,
        timeout=300,
        as_dict=True,
    )


def run(conn, label: str, params: dict) -> dict:
    cur = conn.cursor(as_dict=True)
    args = ", ".join(f"@{k} = %s" for k in params)
    started = time.time()
    cur.execute(f"EXEC dbo.MaterialAssIssueQuerydoMethod {args}", tuple(params.values()))
    rows = cur.fetchall()
    elapsed = time.time() - started
    dates = [r.get("CreateDate") for r in rows if r.get("CreateDate") is not None]
    summary = {
        "label": label,
        "elapsed_s": round(elapsed, 2),
        "row_count": len(rows),
        "min_create": str(min(dates)) if dates else None,
        "max_create": str(max(dates)) if dates else None,
        "sample_lot": [str(r.get("LotSN")) for r in rows[:5]],
        "sample_lot_product": [str(r.get("LotProductName")) for r in rows[:5]],
    }
    print(json.dumps(summary, ensure_ascii=False))
    return summary


def main() -> None:
    cfg = dict(load_env(SOURCE))
    cfg.update(read_catalog(SOURCE))
    base = {
        "I_Sender": "MaterialBackDetailQuery",
        "MLotSN": "",
        "ProductId": "",
        "DateCode": "",
        "VendorId": "",
        "ProductName": "",
        "ProductionLotNO": "",
        "StartDate": "",
        "EndDate": "",
    }
    results = []
    conn = connect(cfg)
    try:
        # A 产品名称=30121005004，无时间
        p = dict(base); p["ProductName"] = "30121005004"
        results.append(run(conn, "产品名称=30121005004，无时间", p))

        # B 产品名称=30121005004 + 结束时间 2026-12-01
        p = dict(base); p["ProductName"] = "30121005004"; p["EndDate"] = "2026-12-01"
        results.append(run(conn, "产品名称=30121005004，结束 2026-12-01", p))

        # C 产品名称=30121005004 + 2026-12-01 ~ 2026-12-09
        p = dict(base); p["ProductName"] = "30121005004"
        p["StartDate"] = "2026-12-01"; p["EndDate"] = "2026-12-09"
        results.append(run(conn, "产品名称=30121005004，2026-12-01 ~ 2026-12-09", p))

        # D 主批号传一个真实存在的批号形态（RAKTHD 前缀，来自界面结果列）
        p = dict(base); p["MLotSN"] = "30121005004"
        results.append(run(conn, "主批号=30121005004（对照，应 0 行）", p))
    finally:
        conn.close()

    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(results, ensure_ascii=False, indent=2), encoding="utf-8")
    print("written:", OUT)


if __name__ == "__main__":
    main()
