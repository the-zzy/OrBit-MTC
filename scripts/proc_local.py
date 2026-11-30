"""按需取存储过程到固定本地位置，取了就复用，库里改了才重新拉。

位置固定：var/procs/{MCP名}/{过程名}.sql
索引：    var/procs/{MCP名}/_index.tsv   过程名 <TAB> 修改时间

用法（必须用项目 venv）：
  .venv/Scripts/python.exe -I scripts/proc_local.py --source jiban-mes-prod --name Txn_AOIAutoScan_before
  .venv/Scripts/python.exe -I scripts/proc_local.py --source jiban-mes-prod --name Xxx --refresh

只取一个过程，不批量拉全库。取到后直接 Read 本地文件，不必再回库。
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

try:
    import pymssql
except ImportError:
    sys.exit("pymssql 未安装。改用 .venv/Scripts/python.exe -I 运行。")

ROOT = Path(__file__).resolve().parents[1]
CATALOG = ROOT / "db" / "catalog"
SECRETS = ROOT / "secrets"


def read_env(path: Path) -> dict[str, str]:
    values: dict[str, str] = {}
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, raw = line.split("=", 1)
        values[key.strip()] = raw.strip().strip("'\"")
    return values


def connect(source: str):
    catalog = read_env(CATALOG / source)
    secrets = read_env(SECRETS / f"{source}.env")
    return pymssql.connect(
        server=secrets.get("DB_HOST") or catalog.get("HOST", ""),
        port=int(secrets.get("DB_PORT") or "1433"),
        user=secrets.get("DB_USER", ""),
        password=secrets.get("DB_PASSWORD", ""),
        database=catalog.get("DB", ""),
        login_timeout=10,
        timeout=60,
        as_dict=True,
    )


def normalize(name: str) -> str:
    name = name.strip()
    if "." in name:
        name = name.split(".")[-1]
    if not name.replace("_", "").replace("$", "").isalnum():
        raise SystemExit("过程名不合法")
    return name


def read_index(path: Path) -> dict[str, str]:
    index: dict[str, str] = {}
    if not path.is_file():
        return index
    for line in path.read_text(encoding="utf-8").splitlines():
        parts = line.split("\t")
        if len(parts) == 2:
            index[parts[0]] = parts[1]
    return index


def write_index(path: Path, index: dict[str, str]) -> None:
    with path.open("w", encoding="utf-8", newline="\n") as handle:
        for key in sorted(index):
            handle.write(f"{key}\t{index[key]}\n")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", required=True, help="MCP 名，如 jiban-mes-prod")
    parser.add_argument("--name", required=True, help="过程名，可带 dbo.")
    parser.add_argument("--refresh", action="store_true", help="忽略索引，强制重拉")
    args = parser.parse_args()

    name = normalize(args.name)
    folder = ROOT / "var" / "procs" / args.source
    folder.mkdir(parents=True, exist_ok=True)
    target = folder / f"{name}.sql"
    index_path = folder / "_index.tsv"
    index = read_index(index_path)

    with connect(args.source) as conn:
        cur = conn.cursor()
        cur.execute(
            "SELECT CONVERT(varchar(19), o.modify_date, 120) AS mod, LEN(m.definition) AS chars "
            "FROM sys.objects AS o WITH (NOLOCK) "
            "JOIN sys.sql_modules AS m ON m.object_id = o.object_id "
            "WHERE o.object_id = OBJECT_ID(%s)",
            (f"dbo.{name}",),
        )
        row = cur.fetchone()
        if not row:
            print(f"NOT FOUND: dbo.{name}", file=sys.stderr)
            return 1
        mod = str(row["mod"] or "")
        if not args.refresh and index.get(name) == mod and target.is_file():
            print(f"cached {target} ({target.stat().st_size} bytes, mod {mod})")
            return 0
        cur.execute(
            "SELECT m.definition FROM sys.sql_modules AS m WHERE m.object_id = OBJECT_ID(%s)",
            (f"dbo.{name}",),
        )
        definition = (cur.fetchone() or {}).get("definition") or ""

    target.write_text(definition, encoding="utf-8")
    index[name] = mod
    write_index(index_path, index)
    print(f"updated {target} ({len(definition)} chars, mod {mod})")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
