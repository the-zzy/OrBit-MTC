"""把静态事务对象的 ObjectScript / UIStyle 落盘到 var/，便于分段阅读。

用法：
    .venv/Scripts/python.exe -I tasks/jiban-mes-prod/dev/tooling-auto-replenish/tools/dump_txn_object.py <对象名> [MCP名]
"""
from __future__ import annotations

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[5]
sys.path.insert(0, str(ROOT / "scripts"))

import pymssql  # noqa: E402
from secret_env import load_env  # noqa: E402

SQL = """
SELECT TOP 5 MESTxnObjectId, MESTxnObjectName, MESTxnObjectType,
       ISNULL(ObjectScript, N'') AS ObjectScript, ISNULL(UIStyle, N'') AS UIStyle
FROM dbo.MESTxnObject WITH(NOLOCK)
WHERE MESTxnObjectName = %s
"""


def connect(env_name: str):
    cfg = load_env(env_name)
    host = cfg.get("DB_HOST") or cfg.get("HOST") or cfg.get("SERVER")
    db = cfg.get("DB_NAME") or cfg.get("DB") or "OrBitXIZC"
    user = cfg.get("DB_USER") or cfg.get("USER") or cfg.get("UID")
    pwd = cfg.get("DB_PASSWORD") or cfg.get("PASSWORD") or cfg.get("PWD")
    port = cfg.get("DB_PORT") or cfg.get("PORT")
    if not (host and db and user):
        raise SystemExit(f"{env_name} 凭据缺少 HOST/DB/USER")
    if port:
        return pymssql.connect(server=host, port=int(port), database=db, user=user,
                               password=pwd, charset="UTF-8")
    return pymssql.connect(server=host, database=db, user=user, password=pwd, charset="UTF-8")


def main() -> int:
    name = sys.argv[1]
    env = sys.argv[2] if len(sys.argv) > 2 else "jiban-mes-prod"
    conn = connect(env)
    cur = conn.cursor()
    cur.execute(SQL, (name,))
    rows = cur.fetchall()
    conn.close()
    if not rows:
        print(f"对象 {name} 不存在")
        return 1
    for oid, oname, otype, script, uistyle in rows:
        out = ROOT / "var" / f"txn_{oname.replace(' ', '_')}.txt"
        out.parent.mkdir(exist_ok=True)
        header = (
            f"// ObjectId={oid}\n// ObjectName={oname}\n// ObjectType={otype}\n"
            f"// UIStyle={uistyle}\n"
            f"// ObjectScript len={len(script)}\n"
            "=" * 60 + "\n"
        )
        out.write_text(header + script, encoding="utf-8")
        print(f"out {out}  scriptlen={len(script)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
