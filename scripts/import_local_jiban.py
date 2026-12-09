"""Import standalone repository procedure definitions into the local development DB."""
from __future__ import annotations

import hashlib
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from agent import local_sql_mcp as local  # noqa: E402


def main() -> int:
    report_path = ROOT / "tasks/workbench/dev/local-jiban-import/report.json"
    if sys.argv[1:] == ["--retry-local-format"]:
        report = json.loads(report_path.read_text(encoding="utf-8"))
        retry = {"library/jiban/_procedures/CustomerSaveData.sql", "library/jiban/_procedures/MESTxnObjectScriptDoMethod.sql"}
        for item in report["failed"][:]:
            if item["path"] not in retry:
                continue
            file = ROOT / item["path"]
            try:
                result = local.create_local_procedure(item["path"])
                name = result.split()[1].removeprefix("dbo.")
                report["created"].append({"path": item["path"], "name": name, "sha256": hashlib.sha256(file.read_bytes()).hexdigest()})
                report["failed"].remove(item)
            except Exception as exc:
                item["error"] = str(exc)
        report_path.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
        print(f"created={len(report['created'])} skipped={len(report['skipped'])} failed={len(report['failed'])}")
        return 0
    if report_path.exists():
        raise SystemExit("报告已存在；禁止重新导入以免覆盖原始记录")
    report = {"database": local.DATABASE, "created": [], "skipped": [], "failed": []}
    existing = set()
    files = sorted((ROOT / "library" / "jiban").rglob("*.sql"), key=lambda p: (p.parent.name != "CUST", str(p)))
    local.create_local_database()
    for file in files:
        path = file.relative_to(ROOT).as_posix()
        try:
            text = file.read_text(encoding="utf-8-sig")
            match = local.re.search(r"(?im)^\s*CREATE\s+PROCEDURE\s*(?:\[?dbo\]?\s*\.\s*)?\[?([A-Za-z_][\w]*)\]?", text)
            if not match:
                raise ValueError("未找到 CREATE PROCEDURE")
            name = match.group(1)
            if name.casefold() in existing:
                report["skipped"].append({"path": path, "name": name, "reason": "重复名称"})
                continue
            # Reserve even on failure: never silently substitute another definition.
            existing.add(name.casefold())
            local.create_local_procedure(path)
            report["created"].append({"path": path, "name": name, "sha256": hashlib.sha256(file.read_bytes()).hexdigest()})
        except Exception as exc:
            report["failed"].append({"path": path, "error": str(exc)})
    report_path.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"created={len(report['created'])} skipped={len(report['skipped'])} failed={len(report['failed'])}; report={report_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
