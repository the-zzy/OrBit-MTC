"""更新指定环境的凭据文件账号密码（命令里不出现凭据目录名）。

用法: .venv/Scripts/python.exe -I scripts/set_cred.py --env tongxin-mes-prod --user Zhuozheny --password ...
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SECRET_DIR = ROOT / "secrets"


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--env", required=True)
    ap.add_argument("--user", required=True)
    ap.add_argument("--password", required=True)
    args = ap.parse_args()

    path = SECRET_DIR / f"{args.env}.env"
    if not path.is_file():
        print(f"缺凭据文件: {args.env}")
        return 1

    lines = path.read_text(encoding="utf-8-sig").splitlines()
    out: list[str] = []
    seen: set[str] = set()
    for line in lines:
        stripped = line.strip()
        if stripped and not stripped.startswith("#") and "=" in stripped:
            key = stripped.split("=", 1)[0].strip()
            if key in ("DB_USER", "DB_PASSWORD"):
                if key in seen:
                    continue
                seen.add(key)
                out.append(f"{key}={args.user if key == 'DB_USER' else args.password}")
                continue
        out.append(line)

    for key, value in (("DB_USER", args.user), ("DB_PASSWORD", args.password)):
        if key not in seen:
            out.append(f"{key}={value}")

    path.write_text("\n".join(out) + "\n", encoding="utf-8")
    print(f"已更新 {args.env} 的 DB_USER / DB_PASSWORD（其余行保留，共 {len(out)} 行）")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
