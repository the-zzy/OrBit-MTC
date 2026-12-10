"""生成「工单 001011282709 B 面重复扫描行」的清理脚本和回滚脚本。

只读：连库只做 SELECT，不写库。产出：
  cleanup-duplicates.sql              按主键删除重复行（每个批号保留最早一行）
  cleanup-duplicates.rollback-NN.sql  把删掉的行逐行插回，已存在则跳过

用法（必须用项目 venv）：
  .venv/Scripts/python.exe -I -X utf8 tasks/jiban-mes-prod/dev/dsss-bside-finish-qty/gen_cleanup.py
"""

from __future__ import annotations

import hashlib
import sys
from datetime import datetime
from decimal import Decimal
from pathlib import Path

sys.path.insert(0, "scripts")

import pymssql  # noqa: E402
from secret_env import load_env  # noqa: E402

ROOT = Path(__file__).resolve().parents[4]
OUT = Path(__file__).resolve().parent
SOURCE = "jiban-mes-prod"
MO_ID = "MOD10000KHYA"
MO_NAME = "001011282709"
SIDE = "B"

# 列顺序照抄现网表结构；类型只用于决定字面量写法
COLUMNS = [
    ("DCBotMinScanId", "char"),
    ("DataChainId", "char"),
    ("FrameQnty", "int"),
    ("LotId", "char"),
    ("LotSN", "nvarchar"),
    ("MOId", "char"),
    ("ProductId", "char"),
    ("Operator", "nvarchar"),
    ("Side", "nvarchar"),
    ("SpecificationId", "char"),
    ("DefectLocation", "nvarchar"),
    ("DefectCode", "nvarchar"),
    ("DefectDescription", "nvarchar"),
    ("WorkflowId", "char"),
    ("WorkflowStepId", "char"),
    ("WorkcenterId", "char"),
    ("ResourceId", "char"),
    ("UserId", "char"),
    ("CreateDate", "datetime"),
    ("Fixlotsn", "varchar"),
    ("LockDate", "datetime"),
    ("Qty", "decimal"),
]

DELETE_BATCH = 500
ROLLBACK_ROWS_PER_FILE = 1200  # 每行约 680 字节，单文件控制在 1 MB 内


def read_catalog(name: str) -> dict[str, str]:
    values: dict[str, str] = {}
    for line in (ROOT / "db" / "catalog" / name).read_text(encoding="utf-8").splitlines():
        if "=" in line:
            key, raw = line.split("=", 1)
            values[key.strip()] = raw.strip()
    return values


def connect():
    catalog = read_catalog(SOURCE)
    cfg = load_env(SOURCE)
    return pymssql.connect(
        server=cfg.get("DB_HOST") or catalog.get("HOST", ""),
        port=int(cfg.get("DB_PORT") or "1433"),
        user=cfg.get("DB_USER", ""),
        password=cfg.get("DB_PASSWORD", ""),
        database=catalog.get("DB", ""),
        login_timeout=10,
        timeout=120,
        as_dict=True,
    )


def literal(value, kind: str) -> str:
    if value is None:
        return "NULL"
    if kind == "int":
        return str(int(value))
    if kind == "decimal":
        return str(Decimal(value))
    if kind == "datetime":
        ms = value.microsecond // 1000
        return "'" + value.strftime("%Y-%m-%d %H:%M:%S") + f".{ms:03d}'"
    text = str(value).replace("'", "''")
    return ("N'" if kind == "nvarchar" else "'") + text + "'"


def write(path: Path, lines: list[str]) -> str:
    data = ("\r\n".join(lines) + "\r\n").encode("utf-8")
    path.write_bytes(data)
    return hashlib.sha256(data).hexdigest()


def main() -> int:
    col_list = ", ".join(name for name, _ in COLUMNS)
    sql = (
        f"SELECT {col_list} FROM dbo.DCBotMinScan WITH (NOLOCK) "
        f"WHERE MOId = '{MO_ID}' AND Side = '{SIDE}'"
    )
    with connect() as conn:
        with conn.cursor() as cur:
            cur.execute(sql)
            rows = cur.fetchall()

    # 每个批号保留最早一行（CreateDate，同秒按主键）
    keep: dict[str, dict] = {}
    for row in rows:
        key = row["LotSN"]
        rank = (row["CreateDate"], row["DCBotMinScanId"])
        if key not in keep or rank < (keep[key]["CreateDate"], keep[key]["DCBotMinScanId"]):
            keep[key] = row
    keep_ids = {row["DCBotMinScanId"] for row in keep.values()}
    to_delete = [row for row in rows if row["DCBotMinScanId"] not in keep_ids]
    to_delete.sort(key=lambda r: (r["LotSN"], r["CreateDate"], r["DCBotMinScanId"]))

    # 清理脚本：按主键分批删除，并带上工单 + 面别兜底条件
    header = [
        "-- =============================================",
        f"-- 清理：工单 {MO_NAME}（{MO_ID}）B 面重复扫描行",
        f"-- 每个批号保留最早一行，删除其余 {len(to_delete)} 行（现共 {len(rows)} 行 / {len(keep)} 个批号）",
        "-- 删除条件：主键 DCBotMinScanId，并限定 MOId + Side",
        "-- 回滚：同目录 cleanup-duplicates.rollback-NN.sql",
        "-- =============================================",
        "",
    ]
    lines = list(header)
    batches = []
    for start in range(0, len(to_delete), DELETE_BATCH):
        chunk = to_delete[start : start + DELETE_BATCH]
        ids = ", ".join(literal(r["DCBotMinScanId"], "char") for r in chunk)
        lines.append(
            f"DELETE FROM dbo.DCBotMinScan WHERE MOId = '{MO_ID}' AND Side = '{SIDE}' "
            f"AND DCBotMinScanId IN ({ids});"
        )
        batches.append(len(chunk))
    cleanup_path = OUT / "cleanup-duplicates.sql"
    cleanup_sha = write(cleanup_path, lines)

    # 回滚脚本：逐行插回，主键已存在则跳过
    rb_header = [
        "-- =============================================",
        f"-- 回滚：恢复工单 {MO_NAME}（{MO_ID}）B 面被清理的 {len(to_delete)} 行",
        "-- 逐行 INSERT，主键已存在则跳过，可重复执行",
        "-- =============================================",
        "",
    ]
    rollback_files = []
    for index, start in enumerate(range(0, len(to_delete), ROLLBACK_ROWS_PER_FILE), start=1):
        chunk = to_delete[start : start + ROLLBACK_ROWS_PER_FILE]
        rb_lines = [f"-- 第 {index} 段，共 {len(chunk)} 行", ""]
        for row in chunk:
            values = ", ".join(literal(row[name], kind) for name, kind in COLUMNS)
            rb_lines.append(
                f"IF NOT EXISTS (SELECT 1 FROM dbo.DCBotMinScan WHERE DCBotMinScanId = "
                f"{literal(row['DCBotMinScanId'], 'char')})"
            )
            rb_lines.append(f"    INSERT INTO dbo.DCBotMinScan ({col_list}) VALUES ({values});")
        path = OUT / f"cleanup-duplicates.rollback-{index:02d}.sql"
        sha = write(path, rb_lines)
        rollback_files.append((path.name, len(chunk), path.stat().st_size, sha))

    print(f"rows={len(rows)} distinct_lot={len(keep)} delete={len(to_delete)}")
    print(f"cleanup: {cleanup_path.name} batches={batches} bytes={cleanup_path.stat().st_size} sha256={cleanup_sha}")
    for name, count, size, sha in rollback_files:
        print(f"rollback: {name} rows={count} bytes={size} sha256={sha}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
