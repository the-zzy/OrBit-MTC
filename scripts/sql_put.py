"""按 GO 切批把 SQL 脚本发到 MES 库（powershell 版 proc_sql.ps1 的 Python 替代）。

为什么有它：Git Bash 在 fork powershell 子进程时会崩（add_item 错误），
本脚本用 pymssql 直连，不依赖 powershell。

用法：
    .venv/Scripts/python.exe -I scripts/sql_put.py <环境名> <sql文件> [--dry-run]
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))

import pymssql  # noqa: E402
from secret_env import load_env  # noqa: E402

try:
    sys.stdout.reconfigure(encoding="utf-8")
except Exception:  # noqa: BLE001
    pass


def catalog_db(env_name: str) -> str | None:
    """从 db/catalog/{env} 读 DB=。凭据文件里没有库名，MCP 也是从这里取的。"""
    f = ROOT / "db" / "catalog" / env_name
    if not f.is_file():
        return None
    m = re.search(r"(?:^|\s)DB=(\S+)", f.read_text(encoding="utf-8-sig", errors="replace"))
    return m.group(1).strip("'\"") if m else None


def connect(env_name: str):
    cfg = load_env(env_name)
    host = cfg.get("DB_HOST") or cfg.get("HOST")
    db = catalog_db(env_name) or cfg.get("DB_NAME") or cfg.get("DB") or "OrBitXIZC"
    user = cfg.get("DB_USER") or cfg.get("USER")
    pwd = cfg.get("DB_PASSWORD") or cfg.get("PASSWORD")
    port = cfg.get("DB_PORT") or cfg.get("PORT")
    if not (host and db and user):
        raise SystemExit(f"{env_name} 凭据缺少 HOST/DB/USER")
    kwargs = dict(server=host, database=db, user=user, password=pwd, charset="UTF-8")
    if port:
        kwargs["port"] = int(port)
    return pymssql.connect(**kwargs)


def split_batches(sql: str) -> list[str]:
    # 去掉整行注释，再按 GO 切批
    lines = [ln for ln in sql.split("\n") if not ln.strip().startswith("--")]
    cleaned = "\n".join(lines)
    return [b for b in re.split(r"(?im)^\s*GO\s*$", cleaned) if b.strip()]


def main() -> int:
    if len(sys.argv) < 3:
        print("用法: sql_put.py <环境名> <sql文件> [--dry-run]")
        return 2
    env_name, sql_file = sys.argv[1], sys.argv[2]
    dry = "--dry-run" in sys.argv

    path = Path(sql_file)
    if not path.is_absolute():
        path = Path.cwd() / sql_file
    sql = path.read_text(encoding="utf-8-sig")  # utf-8-sig：BOM 不留在第一个批次里
    batches = split_batches(sql)
    print(f"文件: {path}  批次: {len(batches)}  dry-run={dry}")

    conn = connect(env_name)
    cur = conn.cursor()
    try:
        for i, batch in enumerate(batches, 1):
            cur.execute(batch)
            if cur.description:
                for row in cur.fetchall():
                    print(f"  [批{i}] {row}")
            else:
                print(f"  [批{i}] ok")
        if dry:
            conn.rollback()
            print("dry-run: rolled back")
        else:
            conn.commit()
            print("committed")
    except Exception as exc:  # noqa: BLE001
        conn.rollback()
        print(f"FAILED: {exc}")
        return 1
    finally:
        conn.close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
