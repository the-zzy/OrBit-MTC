"""只读探针：在基板正式库上按用户给的条件复现 ISQU 物料追溯查询，核对时间过滤是否生效。

用法：
  .venv/Scripts/python.exe -I -X utf8 tasks/jiban-mes-prod/dev/isqu-material-trace-date-range/tools/probe_exec.py

只跑 SELECT 型存储过程，不写任何数据。结果写 var/isqu_probe.json，控制台只出摘要。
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
OUT = ROOT / "var" / "isqu_probe.json"


def read_catalog(source: str) -> dict:
    values: dict[str, str] = {}
    path = ROOT / "db" / "catalog" / source
    for line in path.read_text(encoding="utf-8-sig").splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, raw = line.split("=", 1)
        values[key.strip()] = raw.strip().strip("'\"")
    return values


def run(cfg: dict, label: str, params: dict) -> dict:
    conn = pymssql.connect(
        server=cfg.get("DB_HOST") or cfg.get("HOST", ""),
        port=int(cfg.get("DB_PORT") or "1433"),
        user=cfg.get("DB_USER", ""),
        password=cfg.get("DB_PASSWORD", ""),
        database=cfg.get("DB", ""),
        login_timeout=10,
        timeout=180,
        as_dict=True,
    )
    try:
        cur = conn.cursor(as_dict=True)
        args = ", ".join(f"@{k} = %s" for k in params)
        sql = f"EXEC dbo.MaterialAssIssueQuerydoMethod {args}"
        started = time.time()
        cur.execute(sql, tuple(params.values()))
        rows = cur.fetchall()
        elapsed = time.time() - started
        dates = [r.get("CreateDate") for r in rows if r.get("CreateDate") is not None]
        summary = {
            "label": label,
            "params": params,
            "elapsed_s": round(elapsed, 2),
            "row_count": len(rows),
            "min_create": str(min(dates)) if dates else None,
            "max_create": str(max(dates)) if dates else None,
            "sample": [
                {k: str(v) for k, v in list(r.items())[:6]} for r in rows[:3]
            ],
        }
        print(json.dumps(summary, ensure_ascii=False, indent=2))
        return summary
    finally:
        conn.close()


def main() -> None:
    cfg = dict(load_env(SOURCE))
    cfg.update(read_catalog(SOURCE))
    base = {
        "I_Sender": "MaterialBackDetailQuery",
        "MLotSN": "30121005004",
        "ProductId": "",
        "DateCode": "",
        "VendorId": "",
        "ProductName": "",
        "ProductionLotNO": "",
        "StartDate": "",
        "EndDate": "",
    }
    results = []

    # 1) 只给主批号，不给时间：看返回行的创建时间范围
    results.append(run(cfg, "仅主批号，无时间", dict(base)))

    # 2) 主批号 + 结束时间 2026-12-01：时间过滤是否生效
    p = dict(base)
    p["EndDate"] = "2026-12-01"
    results.append(run(cfg, "主批号 + 结束时间 2026-12-01", p))

    # 3) 主批号 + 起止时间 2026-12-01 ~ 2026-12-08
    p = dict(base)
    p["StartDate"] = "2026-12-01"
    p["EndDate"] = "2026-12-08"
    results.append(run(cfg, "主批号 + 2026-12-01 ~ 2026-12-08", p))

    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(results, ensure_ascii=False, indent=2), encoding="utf-8")
    print("written:", OUT)


if __name__ == "__main__":
    main()
