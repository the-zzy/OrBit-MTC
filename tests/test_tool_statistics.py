import json
import tempfile
import unittest
from datetime import date
from pathlib import Path

from server.tool_statistics import build_tool_statistics


class ToolStatisticsTests(unittest.TestCase):
    def test_error_outcomes_are_exclusive_in_tool_rows_and_daily_totals(self):
        def tool(result="", **fields):
            return {"kind": "tool", "rawName": "Bash", "result": result, **fields}

        record = {
            "account": "test",
            "timestamp": "2026-12-06T16:15:00+00:00",
            "timeline": [
                tool("The user doesn't want to proceed with this tool use. Request timed out.", isError=True),
                tool("PreToolUse:Bash hook error: 超时设置不合规", isError=True),
                tool("<tool_use_error>Blocked: sleep 30 followed by cat", isError=True),
                tool("Execution timed out", isError=True),
                tool("Invalid column name", isError=True),
                tool("Blocked: quoted from a successful command's output \ufffd", completed=True),
                tool(),
            ],
        }
        with tempfile.TemporaryDirectory() as directory:
            history = Path(directory)
            (history / "test.jsonl").write_text(json.dumps(record) + "\n", encoding="utf-8")
            report = build_tool_statistics(history, 1, {"test"}, end=date(2026, 12, 7))

        self.assertEqual(len(report["rows"]), 1)
        self.assertEqual(len(report["daily"]), 1)
        expected = {"calls": 7, "timeouts": 1, "failures": 1, "declined": 1, "blocked": 2, "errors": 4}
        row, day = report["rows"][0], report["daily"][0]
        for result in (row, day):
            self.assertEqual({key: result[key] for key in expected}, expected)
            self.assertEqual(result["encodingWarnings"], 1)
        self.assertEqual(report["failureReasons"], [
            {"category": "Bash", "reason": "数据库表列或对象不匹配", "count": 1},
        ])
        self.assertEqual(day["date"], "2026-12-07")
        self.assertEqual((row["successes"], row["unknown"]), (1, 1))
