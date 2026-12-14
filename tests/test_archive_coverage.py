import json
import tempfile
import unittest
from datetime import date
from pathlib import Path
from unittest.mock import patch

from fastapi.testclient import TestClient

from server import app
from server.archive_coverage import build_archive_coverage


DAY = date(2026, 12, 7)
STAMP = "2026-12-06T16:30:00+00:00"


def write_records(path, *records):
    path.write_text("".join(json.dumps(record) + "\n" for record in records), encoding="utf-8")


class ArchiveCoverageTests(unittest.TestCase):
    def test_reconciles_audit_by_conversation_and_trace(self):
        def run(conversation, trace, **detail):
            return {"timestamp": STAMP, "target": conversation, "action": "agent.run",
                    "detail": {"traceId": trace, **detail}}

        def frame(trace, **fields):
            return {"traceId": trace, "timestamp": STAMP, **fields}

        with tempfile.TemporaryDirectory() as directory:
            folder = Path(directory)
            history = folder / "conversations"
            history.mkdir()
            audit = folder / "audit.jsonl"
            write_records(
                audit, run("saved", "shared"), run("saved", "absent"),
                run("missing", "shared"), run("pending", "p"), run("active", "a"),
                run("failed", "f", archived=False), run("deleted", "d"), run("legacy", ""),
                {"timestamp": "2026-12-15T10:00:00+08:00", "target": "deleted", "action": "conversation.delete"},
            )
            write_records(history / "saved.jsonl", frame("shared", running=True), frame("shared"))
            write_records(history / "pending.jsonl", frame("p", running=True))
            write_records(history / "orphan.jsonl", frame("o", running=True), frame("finalized", running=True),
                          frame("finalized", timestamp="2026-12-08T00:01:00+08:00"))
            report = build_archive_coverage(audit, history, DAY, DAY, {("active", "a")})

        self.assertEqual(report, {
            "auditAvailable": True, "audited": 8, "orphanPending": 1,
            "totals": {
                "matched": 1, "active": 1, "pending": 1, "removed": 1, "writeFailed": 1,
                "missingFile": 1, "missingTrace": 1, "unreadable": 0, "untraceable": 1,
            },
        })

    def test_coverage_endpoint_is_admin_only(self):
        with tempfile.TemporaryDirectory() as directory, patch.multiple(
            app, SECRETS=Path(directory), AI_CONVERSATIONS=Path(directory) / "conversations",
        ), patch.object(app.agent_audit, "AUDIT_FILE", Path(directory) / "audit.jsonl"), patch.dict(
            app._sessions, clear=True,
        ):
            (Path(directory) / "workbench-users.env").write_text(
                "tester=secret:user\nreviewer=secret:admin\n", encoding="utf-8",
            )
            client = TestClient(app.app)
            url = "/api/agent/archive-coverage?start=2026-12-07&end=2026-12-07"
            client.post("/api/login", json={"username": "tester", "password": "secret"})
            self.assertEqual(client.get(url).status_code, 403)
            self.assertFalse(client.get("/api/tool-statistics").json()["canCheckArchives"])
            client.post("/api/login", json={"username": "reviewer", "password": "secret"})
            self.assertTrue(client.get("/api/tool-statistics").json()["canCheckArchives"])
            response = client.get(url)
            self.assertEqual(response.status_code, 200)
            self.assertFalse(response.json()["auditAvailable"])
            self.assertEqual(response.json()["audited"], 0)
