"""只读监控：总装正式库上 dbo.WebAPI_THKanbanFlash 的单次执行耗时。

用法（在仓库根）：
    .venv/Scripts/python.exe -I -X utf8 tasks/zongzhuang-mes-prod/dev/th-kanban-remote-latest/_tmp/monitor_kanban.py [秒数]

只做 SELECT：轮询 sys.dm_exec_requests 抓正在跑的看板过程，结束时再查一次计划缓存统计。
凭据由 scripts/secret_env.py 在进程内加载，不打印。
"""

from __future__ import annotations

import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[5]
sys.path.insert(0, str(ROOT / "scripts"))

import pymssql  # noqa: E402
from secret_env import load_env  # noqa: E402

SRC = "zongzhuang-mes-prod"
SEC = load_env(SRC)
CAT: dict[str, str] = {}
for line in (ROOT / "db" / "catalog" / SRC).read_text(encoding="utf-8").splitlines():
    line = line.strip()
    if line and not line.startswith("#") and "=" in line:
        k, v = line.split("=", 1)
        CAT[k.strip()] = v.strip().strip("'\"")

DUR = float(sys.argv[1]) if len(sys.argv) > 1 else 120.0
POLL_SQL = """
SELECT r.session_id,
       CONVERT(VARCHAR(23), r.start_time, 121),
       r.total_elapsed_time / 1000.0,
       r.cpu_time,
       r.reads,
       r.logical_reads,
       ISNULL(r.wait_type, ''),
       r.blocking_session_id
FROM sys.dm_exec_requests r
CROSS APPLY sys.dm_exec_sql_text(r.sql_handle) st
WHERE st.text LIKE N'%THKanbanFlash%' AND r.session_id <> @@SPID
"""
CACHE_SQL = """
SELECT TOP 12 qs.execution_count,
       qs.total_elapsed_time / 1000.0,
       qs.total_elapsed_time / NULLIF(qs.execution_count, 0) / 1000.0,
       qs.max_elapsed_time / 1000.0,
       CONVERT(VARCHAR(23), qs.last_execution_time, 121),
       LEFT(REPLACE(REPLACE(SUBSTRING(st.text, (qs.statement_start_offset / 2) + 1,
            (qs.statement_end_offset - qs.statement_start_offset) / 2), CHAR(13), ' '), CHAR(10), ' '), 80)
FROM sys.dm_exec_query_stats qs
CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) st
WHERE st.text LIKE N'%THKanbanFlash%' AND st.text LIKE N'%3D 温湿度看板：fit-v3%'
  AND st.text NOT LIKE N'%dm_exec_query_stats%'
ORDER BY qs.total_elapsed_time DESC
"""
PROC_SQL = """
SELECT execution_count,
       total_elapsed_time / 1000.0,
       max_elapsed_time / 1000.0,
       CONVERT(VARCHAR(23), last_execution_time, 121)
FROM sys.dm_exec_procedure_stats
WHERE OBJECT_NAME(object_id, database_id) = 'WebAPI_THKanbanFlash'
"""

conn = pymssql.connect(
    server=SEC.get("DB_HOST") or CAT.get("HOST", ""),
    port=int(SEC.get("DB_PORT") or "1433"),
    user=SEC.get("DB_USER", ""),
    password=SEC.get("DB_PASSWORD", ""),
    database=CAT.get("DB", ""),
    login_timeout=10,
    timeout=240,
    autocommit=True,
)
seen: dict[tuple, dict] = {}
cur = conn.cursor()
t0 = time.time()
while time.time() - t0 < DUR:
    cur.execute(POLL_SQL)
    for sid, start, elapsed, cpu, reads, lreads, wait, blk in cur.fetchall():
        key = (sid, start)
        rec = seen.setdefault(key, {"elapsed": 0.0, "cpu": 0, "reads": 0, "lreads": 0, "wait": "", "blk": 0, "n": 0})
        rec["elapsed"] = max(rec["elapsed"], float(elapsed))
        rec["cpu"] = max(rec["cpu"], int(cpu))
        rec["reads"] = max(rec["reads"], int(reads))
        rec["lreads"] = max(rec["lreads"], int(lreads))
        rec["wait"] = wait
        rec["blk"] = max(rec["blk"], int(blk))
        rec["n"] += 1
    time.sleep(0.3)

print(f"轮询 {DUR:.0f} 秒，捕获 {len(seen)} 次执行")
for (sid, start), rec in sorted(seen.items(), key=lambda x: x[0][1]):
    print(f"  会话 {sid} 开始 {start} 已耗时(抓到最大值) {rec['elapsed']:.0f} ms  cpu {rec['cpu']} ms  "
          f"reads {rec['reads']} logical_reads {rec['lreads']} 最后等待 {rec['wait'] or '-'} "
          f"阻塞者 {rec['blk']} 采样 {rec['n']} 次")

try:
    cur.execute(PROC_SQL)
    rows = cur.fetchall()
    print(f"procedure_stats：{len(rows)} 行")
    for row in rows:
        print("  次数 %s 合计 %.0f ms 最长 %.0f ms 最后 %s" % row)
except Exception as exc:  # 统计视图没权限或没有缓存计划
    print(f"procedure_stats 查不到：{type(exc).__name__}")

try:
    cur.execute(CACHE_SQL)
    rows = cur.fetchall()
    print(f"计划缓存里看板过程的语句：{len(rows)} 条")
    for row in rows:
        print("  次数 %s 合计 %.0f ms 平均 %.0f ms 最长 %.0f ms 最后 %s | %s" % row)
except Exception as exc:
    print(f"计划缓存查询失败：{type(exc).__name__}")
conn.close()
