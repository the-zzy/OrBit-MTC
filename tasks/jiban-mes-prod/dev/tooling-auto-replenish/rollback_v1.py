"""回滚需求5 客户端脚本：把 MESTxnObject.ToolingPrepCheck 的 ObjectScript 写回发布前的 v1。

用法（一次性直连，回滚属于写操作，慎用）：
    .venv/Scripts/python.exe -I -X utf8 tasks/jiban-mes-prod/dev/tooling-auto-replenish/rollback_v1.py [环境名]

回滚源文件：同目录 ObjectScript.v1.backup.txt（发布前备份，21082 字符）。
"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
sys.path.insert(0, str(ROOT / "scripts"))

import pymssql
from secret_env import load_env

env = sys.argv[1] if len(sys.argv) > 1 else "jiban-mes-prod"
old = (HERE / "ObjectScript.v1.backup.txt").read_text(encoding="utf-8")
cfg = load_env(env)
conn = pymssql.connect(
    server=cfg.get("DB_HOST") or cfg.get("HOST"),
    database=cfg.get("DB_NAME") or cfg.get("DB") or "OrBitXIZC",
    user=cfg.get("DB_USER") or cfg.get("USER"),
    password=cfg.get("DB_PASSWORD") or cfg.get("PASSWORD"),
    charset="UTF-8",
)
cur = conn.cursor()
cur.execute("UPDATE dbo.MESTxnObject SET ObjectScript=%s WHERE MESTxnObjectName=%s", (old, "ToolingPrepCheck"))
print("回滚影响行数:", cur.rowcount)
conn.commit()
cur.execute("SELECT LEN(ISNULL(ObjectScript,'')) FROM dbo.MESTxnObject WITH(NOLOCK) WHERE MESTxnObjectName=%s", ("ToolingPrepCheck",))
print("回滚后长度:", cur.fetchone()[0])
conn.close()
