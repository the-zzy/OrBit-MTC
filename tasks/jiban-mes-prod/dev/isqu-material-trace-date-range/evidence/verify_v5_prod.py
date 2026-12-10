"""V5 上线后核对：在正式库上按用户条件跑 V5 过程，核对行数与耗时。

只读：过程本身只做 SELECT。
用法：
  .venv/Scripts/python.exe -I -X utf8 tasks/jiban-mes-prod/dev/isqu-material-trace-date-range/tools/verify_v5_prod.py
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
OUT = ROOT / "var" / "isqu_v5_prod.json"


def read_catalog(source: str) -> dict:
    values: dict[str, str] = {}
    for line in (ROOT / "db" / "catalog" / source).read_text(encoding="utf-8-sig").splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, raw = line.split("=", 1)
        values[key.strip()] = raw.strip().strip("'\"")
    return values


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
    cur = conn.cursor(as_dict=True)
    out = []

    def call(label: str, sender: str, **kw):
        params = {
            "I_Sender": sender,
            "MLotSN": kw.get("MLotSN", ""),
            "ProductId": kw.get("ProductId", ""),
            "DateCode": kw.get("DateCode", ""),
            "VendorId": kw.get("VendorId", ""),
            "ProductName": kw.get("ProductName", ""),
            "ProductionLotNO": kw.get("ProductionLotNO", ""),
            "StartDate": kw.get("StartDate", ""),
            "EndDate": kw.get("EndDate", ""),
        }
        args = ", ".join(f"@{k} = %s" for k in params)
        started = time.time()
        cur.execute(f"EXEC dbo.MaterialAssIssueQuerydoMethod {args}", tuple(params.values()))
        rows = cur.fetchall()
        elapsed = time.time() - started
        dates = [r.get("CreateDate") for r in rows if r.get("CreateDate") is not None]
        rec = {
            "label": label,
            "elapsed_s": round(elapsed, 2),
            "row_count": len(rows),
            "min_create": str(min(dates)) if dates else None,
            "max_create": str(max(dates)) if dates else None,
        }
        print(json.dumps(rec, ensure_ascii=False))
        out.append(rec)

    # 1) 用户条件：产品 30121005004 + 12-01 ~ 12-09
    call("产品 30121005004 + 2026-12-01~2026-12-09", "MaterialBackDetailQuery",
         ProductName="30121005004", StartDate="2026-12-01", EndDate="2026-12-09")
    # 2) 同一条件复跑
    call("同上复跑", "MaterialBackDetailQuery",
         ProductName="30121005004", StartDate="2026-12-01", EndDate="2026-12-09")
    # 3) 另一个按钮分支
    call("物料反查产品 分支（产品 + 12-01~12-09）", "MaterialAssIssueQuery",
         ProductName="30121005004", StartDate="2026-12-01", EndDate="2026-12-09")
    # 4) 不存在的批号（应为 0 行）
    call("主批号 NOTEXIST（应 0 行）", "MaterialBackDetailQuery", MLotSN="NOTEXIST123")

    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(out, ensure_ascii=False, indent=2), encoding="utf-8")
    conn.close()
    print("written:", OUT)


if __name__ == "__main__":
    main()
