"""把已发布的过程登记进 library/jiban/_procedures/index.json，并记上 ISQU 引用。

一次性脚本：读本机拉回的现网定义（var/procs/{库}/{过程名}.sql）
-> procedure_store.store_procedure 落盘到 library/jiban/_procedures/ 并刷新索引
-> sync_usage 记录 ISQU 在用。
"""

from __future__ import annotations

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[5]
sys.path.insert(0, str(ROOT))

from server import app
from server import procedure_store

PLANT = "jiban"
SOURCE = "jiban-mes-prod"
NAME = "MaterialAssIssueQuerydoMethod"
FILE = ROOT / "var" / "procs" / SOURCE / f"{NAME}.sql"

definition = FILE.read_text(encoding="utf-8")

connection = app.open_database(SOURCE)
try:
    cursor = connection.cursor(as_dict=True)
    entry = procedure_store.store_procedure(PLANT, SOURCE, NAME, definition, cursor=cursor)
finally:
    connection.close()

procedure_store.sync_usage(PLANT, "ISQU", {NAME})

print("index entry:", entry.get("path"), "sha256:", entry.get("sha256"), "upToDate:", entry.get("upToDate"))
