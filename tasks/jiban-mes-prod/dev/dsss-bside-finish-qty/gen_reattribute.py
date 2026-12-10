"""生成「误记到工单 001011282709 下的 20 行批号」改归属的脚本和回滚脚本。

只读：连库只做 SELECT，不写库。产出：
  reattribute-misrecorded.sql           按主键把 MOId 改成批号自己的工单（取自 Lot.MOId）
  reattribute-misrecorded.rollback.sql  按主键把 MOId 改回 MOD10000KHYA

用法（必须用项目 venv）：
  .venv/Scripts/python.exe -I -X utf8 tasks/jiban-mes-prod/dev/dsss-bside-finish-qty/gen_reattribute.py
"""

from __future__ import annotations

import hashlib
import sys
from pathlib import Path

sys.path.insert(0, "scripts")

import pymssql  # noqa: E402
from secret_env import load_env  # noqa: E402

ROOT = Path(__file__).resolve().parents[4]
OUT = Path(__file__).resolve().parent
SOURCE = "jiban-mes-prod"
WRONG_MO_ID = "MOD10000KHYA"
WRONG_MO_NAME = "001011282709"
SIDE = "B"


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


def q(text: str) -> str:
    return text.replace("'", "''")


def write(path: Path, lines: list[str]) -> str:
    data = ("\r\n".join(lines) + "\r\n").encode("utf-8")
    path.write_bytes(data)
    return hashlib.sha256(data).hexdigest()


def main() -> int:
    with connect() as conn:
        with conn.cursor() as cur:
            # 1. 误记的行：本工单 B 面、带 LotId 的
            cur.execute(
                "SELECT DCBotMinScanId, LotSN, LotId, FrameQnty, CreateDate "
                "FROM dbo.DCBotMinScan WITH (NOLOCK) "
                f"WHERE MOId = '{WRONG_MO_ID}' AND Side = '{SIDE}' AND LotId <> '' "
                "ORDER BY LotSN"
            )
            rows = cur.fetchall()
            if not rows:
                print("no misrecorded rows")
                return 0

            # 2. 批号自己的工单（Lot.MOId）
            sn_list = ", ".join("N'" + q(r["LotSN"]) + "'" for r in rows)
            cur.execute(
                "SELECT LotSN, LotId, MOId, ProductId, Qty FROM dbo.Lot WITH (NOLOCK) "
                f"WHERE LotSN IN ({sn_list})"
            )
            lots = {r["LotSN"]: r for r in cur.fetchall()}

            missing = [r["LotSN"] for r in rows if r["LotSN"] not in lots]
            if missing:
                print("Lot not found:", missing)
                return 1
            mismatch = [r["LotSN"] for r in rows if lots[r["LotSN"]]["LotId"] != r["LotId"]]
            if mismatch:
                print("LotId mismatch:", mismatch)
                return 1
            blank = [r["LotSN"] for r in rows if not (lots[r["LotSN"]]["MOId"] or "").strip()]
            if blank:
                print("Lot.MOId blank:", blank)
                return 1

            # 3. 目标工单名下是否已有这些批号的 B 面记录（有则会造成重复）
            target_ids = sorted({lots[r["LotSN"]]["MOId"].strip() for r in rows})
            cur.execute(
                "SELECT MOId, COUNT(*) AS RowCnt FROM dbo.DCBotMinScan WITH (NOLOCK) "
                f"WHERE MOId IN ({', '.join(chr(39) + q(t) + chr(39) for t in target_ids)}) "
                f"AND Side = '{SIDE}' AND LotSN IN ({sn_list}) GROUP BY MOId"
            )
            existing = cur.fetchall()

            # 4. 工单名
            cur.execute(
                "SELECT MOId, MOName, MOQtyRequired FROM dbo.MO WITH (NOLOCK) "
                f"WHERE MOId IN ({', '.join(chr(39) + q(t) + chr(39) for t in target_ids)})"
            )
            mo_names = {r["MOId"].strip(): (r["MOName"], r["MOQtyRequired"]) for r in cur.fetchall()}

    header = [
        "-- =============================================",
        f"-- 改归属：把误记到工单 {WRONG_MO_NAME}（{WRONG_MO_ID}）B 面下的批号改回批号自己的工单",
        f"-- 共 {len(rows)} 行，只改 MOId；按主键 DCBotMinScanId 定位，并限定原 MOId + Side",
        "-- 目标工单取自 Lot.MOId",
        "-- 回滚：同目录 reattribute-misrecorded.rollback.sql",
        "-- =============================================",
        "",
    ]
    lines = list(header)
    rb_lines = [
        "-- =============================================",
        f"-- 回滚：把改归属的 {len(rows)} 行 MOId 改回 {WRONG_MO_ID}",
        "-- 按主键定位，并限定改后的 MOId + Side；可重复执行",
        "-- =============================================",
        "",
    ]
    summary = {}
    for row in rows:
        target = lots[row["LotSN"]]["MOId"].strip()
        summary.setdefault(target, []).append(row["LotSN"])
        lines.append(
            f"UPDATE dbo.DCBotMinScan SET MOId = '{q(target)}' "
            f"WHERE DCBotMinScanId = '{q(row['DCBotMinScanId'])}' "
            f"AND MOId = '{WRONG_MO_ID}' AND Side = '{SIDE}';"
        )
        rb_lines.append(
            f"UPDATE dbo.DCBotMinScan SET MOId = '{WRONG_MO_ID}' "
            f"WHERE DCBotMinScanId = '{q(row['DCBotMinScanId'])}' "
            f"AND MOId = '{q(target)}' AND Side = '{SIDE}';"
        )

    fix_path = OUT / "reattribute-misrecorded.sql"
    rb_path = OUT / "reattribute-misrecorded.rollback.sql"
    fix_sha = write(fix_path, lines)
    rb_sha = write(rb_path, rb_lines)

    print(f"rows={len(rows)}")
    for target, sns in summary.items():
        name, req = mo_names.get(target, ("?", "?"))
        print(f"target {target} ({name}, 需求 {req}): {len(sns)} 行, {sns[0]} .. {sns[-1]}")
    print("existing rows under target MO + Side:", existing or "none")
    print(f"fix: {fix_path.name} bytes={fix_path.stat().st_size} sha256={fix_sha}")
    print(f"rollback: {rb_path.name} bytes={rb_path.stat().st_size} sha256={rb_sha}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
