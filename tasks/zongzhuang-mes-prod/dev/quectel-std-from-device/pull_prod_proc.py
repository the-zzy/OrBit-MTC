#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""把总装正式库的过程正文拉到本地文件（只读，不打印正文）。

为什么需要
----------
仓库里的 `sql/17-quectel-pull-skip-empty.sql`（正文 25796）和 `var/procs/` 快照（26172）
与总装正式库现网（26579，modify_date 2026-12-10 19:10:16）**都不一致**。
改过程必须以现网正文为基准，否则发布会覆盖现网。

用法
----
    .venv/Scripts/python.exe -I -X utf8 pull_prod_proc.py
    .venv/Scripts/python.exe -I -X utf8 pull_prod_proc.py --proc APIBP_QuectelEnvPull --out ../current/APIBP_QuectelEnvPull.prod.sql
"""

import argparse
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
sys.path.insert(0, str(ROOT / "scripts"))
from secret_env import load_env  # noqa: E402

import pymssql  # noqa: E402


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--env", default="zongzhuang-mes-prod")
    ap.add_argument("--db", default="OrBitXIZC")
    ap.add_argument("--proc", default="APIBP_QuectelEnvPull")
    ap.add_argument("--out", default=str(HERE / "current" / "APIBP_QuectelEnvPull.prod.sql"))
    args = ap.parse_args()

    cfg = load_env(args.env)
    conn = pymssql.connect(server=cfg["DB_HOST"], port=int(cfg.get("DB_PORT") or 1433),
                            user=cfg["DB_USER"], password=cfg["DB_PASSWORD"], database=args.db)
    try:
        cur = conn.cursor(as_dict=True)
        cur.execute(
            "SELECT m.definition AS defn, o.modify_date AS md, o.name AS nm "
            "FROM sys.objects o JOIN sys.sql_modules m ON m.object_id = o.object_id "
            "WHERE o.type = 'P' AND o.name = %s", args.proc)
        row = cur.fetchone()
        cur.close()
    finally:
        conn.close()

    if not row:
        print("库里没有过程：", args.proc)
        return 2

    out = Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    body = row["defn"]
    out.write_text(body, encoding="utf-8")
    print("已写：", out)
    print("长度：", len(body), " 现网 modify_date：", row["md"])
    return 0


if __name__ == "__main__":
    sys.exit(main())
