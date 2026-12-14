"""按 GO 切批把 SQL 脚本发到 MES 库（powershell 版 proc_sql.ps1 的 Python 替代）。

为什么有它：Git Bash 在 fork powershell 子进程时会崩（add_item 错误），
本脚本用 pymssql 直连，不依赖 powershell。

用法：
    .venv/Scripts/python.exe -I scripts/sql_put.py <环境名> <sql文件> [--dry-run]
"""
from __future__ import annotations

import argparse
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


def connect(env_name: str, *, reviewed_release: bool = False):
    cfg = load_env(env_name)
    host = cfg.get("DB_HOST") or cfg.get("HOST")
    db = catalog_db(env_name) or cfg.get("DB_NAME") or cfg.get("DB") or "OrBitXIZC"
    user = cfg.get("DB_USER") or cfg.get("USER")
    pwd = cfg.get("DB_PASSWORD") or cfg.get("PASSWORD")
    port = cfg.get("DB_PORT") or cfg.get("PORT")
    if reviewed_release:
        release = load_env(f"{env_name}-deployment")
        if release.get("DB_USER") and release.get("DB_PASSWORD"):
            user, pwd = release["DB_USER"], release["DB_PASSWORD"]
        elif env_name.endswith(("-prod", "-test")) and catalog_db(env_name):
            # 未配置部署专用账号：回落到该环境的日常账号执行（全权限模式）。
            # 日常账号须自带写权限，否则执行阶段会失败并整体回滚。
            print(f"警告：未配置 {env_name}-deployment 部署专用账号，改用日常账号执行")
        else:
            raise SystemExit("未配置目标库部署专用账号")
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


BATCH_SEPARATOR = re.compile(r"[ \t]*GO[ \t]*(?:--[^\r\n]*)?", re.IGNORECASE)
SQL_MARKER = re.compile(r"""--|/\*|\*/|''|""|\]\]|['"\[\]]""")


def split_reviewed_batches(sql: str) -> list[str]:
    """Preserve the source and recognize GO only outside literals and comments."""
    batches, lines = [], []
    quote_end, comment_depth = "", 0
    for line in sql.splitlines(keepends=True):
        if not quote_end and not comment_depth and BATCH_SEPARATOR.fullmatch(line.rstrip("\r\n")):
            if lines:
                batches.append("".join(lines))
            lines = []
            continue
        lines.append(line)
        for marker in SQL_MARKER.findall(line):
            if quote_end:
                if marker == quote_end:
                    quote_end = ""
            elif marker == "/*":
                comment_depth += 1
            elif comment_depth:
                if marker == "*/":
                    comment_depth -= 1
            elif marker == "--":
                break
            elif marker in ("'", '"', "["):
                quote_end = "]" if marker == "[" else marker
    if lines:
        batches.append("".join(lines))
    return [batch for batch in batches if batch.strip()]


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("environment")
    parser.add_argument("files", nargs="+", type=Path)
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--reviewed-release", action="store_true")
    args = parser.parse_args()

    batches = []
    for path in args.files:
        splitter = split_reviewed_batches if args.reviewed_release else split_batches
        file_batches = splitter(path.read_text(encoding="utf-8-sig"))
        if args.reviewed_release and not file_batches:
            parser.error(f"{path.name} 没有可执行批次")
        print(f"文件: {path.name}  批次: {len(file_batches)}  dry-run={args.dry_run}")
        batches.extend((path.name, i, batch) for i, batch in enumerate(file_batches, 1))

    conn = connect(args.environment, reviewed_release=args.reviewed_release)
    cur = conn.cursor()
    try:
        for file, i, batch in batches:
            cur.execute(batch)
            if args.reviewed_release:
                while True:
                    if cur.description:
                        for _ in cur:
                            pass
                    if not cur.nextset():
                        break
            elif cur.description:
                for row in cur.fetchall():
                    print(f"  [{file} 批{i}] {row}")
            print(f"  [{file} 批{i}] ok")
        if args.dry_run:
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
