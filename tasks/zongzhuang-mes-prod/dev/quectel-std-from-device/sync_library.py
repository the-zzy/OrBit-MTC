#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""把过程源码写进过程档案 library/{plant}/_procedures/，并刷新 index.json。

用法
----
    # 1) 先装现网原文（本机差异对照的「原库定义」）
    .venv/Scripts/python.exe -I -X utf8 sync_library.py --version current
    # 2) 再装改动后版本（本机差异对照的「修改后代码」）
    .venv/Scripts/python.exe -I -X utf8 sync_library.py --version new

文件里用 CREATE OR ALTER：本机库可能还没这个过程。
index.json 里记 sha256 / size / pulledAt / status（status=待发布 表示还没上正式库）。
"""

import argparse
import hashlib
import json
import sys
from datetime import datetime
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
LIB_DIR = ROOT / "library" / "zongzhuang" / "_procedures"
INDEX = LIB_DIR / "index.json"
TARGET = LIB_DIR / "APIBP_QuectelEnvPull.sql"

CURRENT = HERE / "current" / "APIBP_QuectelEnvPull.prod.sql"
NEW = HERE / "deploy" / "APIBP_QuectelEnvPull.std-from-device.sql"


def to_source(text: str) -> str:
    text = text.replace("ALTER PROCEDURE dbo.APIBP_QuectelEnvPull",
                        "CREATE OR ALTER PROCEDURE dbo.APIBP_QuectelEnvPull", 1)
    return text


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--version", choices=["current", "new"], required=True)
    ap.add_argument("--status", default=None)
    args = ap.parse_args()

    src = CURRENT if args.version == "current" else NEW
    body = to_source(src.read_text(encoding="utf-8"))
    TARGET.write_text(body, encoding="utf-8")

    sha = hashlib.sha256(body.encode("utf-8")).hexdigest()
    idx = json.loads(INDEX.read_text(encoding="utf-8"))
    idx.setdefault("procedures", {})["APIBP_QuectelEnvPull"] = {
        "file": "APIBP_QuectelEnvPull.sql",
        "path": "library/zongzhuang/_procedures/APIBP_QuectelEnvPull.sql",
        "source": "zongzhuang-mes-prod",
        "pulledAt": datetime.now().astimezone().isoformat(timespec="seconds"),
        "sha256": sha,
        "size": len(body.encode("utf-8")),
        "status": args.status or ("待发布" if args.version == "new" else "现网原文"),
        "note": ("2026-12-11 总装正式库现网原文（modify_date 2026-12-10 19:10:16，"
                 "sys.sql_modules 长度 26579）" if args.version == "current" else
                 "2026-12-11 改动版：StdTemperature/StdHumidity 改取设备设定"
                 "（dmData id=8/9/10/11），取不到才回落 18-28℃/40-70%；**尚未发布正式库**"),
        "usedBy": ["tasks/zongzhuang-mes-prod/dev/quectel-std-from-device/"],
    }
    idx["generatedAt"] = datetime.now().astimezone().isoformat(timespec="seconds")
    INDEX.write_text(json.dumps(idx, ensure_ascii=False, indent=2), encoding="utf-8")

    print("已写：", TARGET)
    print("sha256：", sha, " size：", len(body.encode("utf-8")), " 版本：", args.version)
    return 0


if __name__ == "__main__":
    sys.exit(main())
