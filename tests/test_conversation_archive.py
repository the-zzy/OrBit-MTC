import json
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from fastapi.testclient import TestClient

from server import app

CONVERSATION_ID = "conv-archive-0001"


def write_conversation(folder: Path, conversation_id: str = CONVERSATION_ID) -> None:
    folder.mkdir(parents=True, exist_ok=True)
    record = {
        "timestamp": "2026-11-20T10:00:00+08:00",
        "mode": "chat",
        "user": "看看 CKDYN 怎么走",
        "timeline": [{"kind": "text", "text": "先查 SysPlugIn"}],
    }
    (folder / f"{conversation_id}.jsonl").write_text(
        json.dumps(record, ensure_ascii=False) + "\n", encoding="utf-8"
    )


class ConversationArchiveTests(unittest.TestCase):
    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        self.root = Path(self.folder.name)
        self.conversations = self.root / "conversations"
        self.patches = [
            patch.object(app, "AI_CONVERSATIONS", self.conversations),
            patch.object(app, "SECRETS", self.root / "secrets"),
            patch.dict(app._sessions, clear=True),
        ]
        for item in self.patches:
            item.start()
        self.client = TestClient(app.app)
        self.client.post("/api/login", json={"username": "admin", "password": "orbit"})

    def tearDown(self):
        for item in self.patches:
            item.stop()
        self.folder.cleanup()

    def test_archive_hides_the_conversation_and_keeps_the_file(self):
        write_conversation(self.conversations)

        listed = self.client.get("/api/agent/conversations").json()
        self.assertEqual([item["id"] for item in listed["conversations"]], [CONVERSATION_ID])
        self.assertEqual(listed["archived"], [])

        response = self.client.post(f"/api/agent/conversations/{CONVERSATION_ID}/archive")
        self.assertEqual(response.status_code, 200)

        listed = self.client.get("/api/agent/conversations").json()
        self.assertEqual(listed["conversations"], [])
        self.assertEqual([item["id"] for item in listed["archived"]], [CONVERSATION_ID])
        self.assertTrue(listed["archived"][0]["archivedAt"])
        # 归档只是收起来，对话文件还在，能再打开。
        self.assertTrue((self.conversations / f"{CONVERSATION_ID}.jsonl").is_file())
        opened = self.client.get(f"/api/agent/conversations/{CONVERSATION_ID}")
        self.assertEqual(opened.status_code, 200)

    def test_unarchive_puts_the_conversation_back(self):
        write_conversation(self.conversations)
        self.client.post(f"/api/agent/conversations/{CONVERSATION_ID}/archive")

        response = self.client.post(f"/api/agent/conversations/{CONVERSATION_ID}/unarchive")
        self.assertEqual(response.status_code, 200)

        listed = self.client.get("/api/agent/conversations").json()
        self.assertEqual([item["id"] for item in listed["conversations"]], [CONVERSATION_ID])
        self.assertEqual(listed["archived"], [])

    def test_unarchive_of_a_live_conversation_is_rejected(self):
        write_conversation(self.conversations)
        response = self.client.post(f"/api/agent/conversations/{CONVERSATION_ID}/unarchive")
        self.assertEqual(response.status_code, 404)

    def test_deleting_a_conversation_removes_the_file_and_index(self):
        write_conversation(self.conversations)
        self.client.post(f"/api/agent/conversations/{CONVERSATION_ID}/archive")

        response = self.client.delete(f"/api/agent/conversations/{CONVERSATION_ID}")
        self.assertEqual(response.status_code, 200)

        listed = self.client.get("/api/agent/conversations").json()
        self.assertEqual(listed["conversations"], [])
        self.assertEqual(listed["archived"], [])
        # 真删：留档文件和归档索引里的条目一起清掉。
        self.assertFalse((self.conversations / f"{CONVERSATION_ID}.jsonl").exists())
        index = json.loads((self.conversations / "archive-index.json").read_text(encoding="utf-8"))
        self.assertNotIn(CONVERSATION_ID, index)

    def test_unknown_conversation_cannot_be_archived(self):
        response = self.client.post("/api/agent/conversations/conv-missing-1/archive")
        self.assertEqual(response.status_code, 404)

    def test_open_returns_the_library_and_mode(self):
        record = {
            "timestamp": "2026-11-20T10:00:00+08:00",
            "mode": "plan",
            "source": "jiban-mes-prod",
            "user": "看看装箱",
            "timeline": [{"kind": "text", "text": "好"}],
        }
        self.conversations.mkdir(parents=True, exist_ok=True)
        (self.conversations / f"{CONVERSATION_ID}.jsonl").write_text(
            json.dumps(record, ensure_ascii=False) + "\n", encoding="utf-8"
        )

        opened = self.client.get(f"/api/agent/conversations/{CONVERSATION_ID}")
        self.assertEqual(opened.status_code, 200)
        body = opened.json()
        self.assertEqual(body["mode"], "plan")
        self.assertEqual(body["source"], "jiban-mes-prod")

    def test_interrupted_turn_is_visible_and_final_record_replaces_fallback_placeholder(self):
        write_conversation(self.conversations)
        trace_id = "trace-fallback"
        pending = {"traceId": trace_id, "user": "继续排查", "running": True}
        record = {"traceId": trace_id, "user": "继续排查", "meta": {"outcome": "cancelled"}}
        app.start_turn_record(CONVERSATION_ID, pending)
        url = f"/api/agent/conversations/{CONVERSATION_ID}"
        self.assertEqual(self.client.get(url).json()["messages"][-1]["meta"]["outcome"], "interrupted")

        with patch.object(Path, "replace", side_effect=PermissionError):
            app.finish_turn_record(CONVERSATION_ID, record, trace_id)

        messages = self.client.get(url).json()["messages"]
        self.assertEqual([item["role"] for item in messages], ["user", "assistant", "user", "assistant"])
        self.assertEqual(messages[-1]["meta"]["outcome"], "cancelled")
        self.assertEqual(self.client.get(f"/api/agent/traces/{trace_id}").json()["record"], record)

    def test_finish_preserves_existing_records_on_read_failure(self):
        write_conversation(self.conversations)
        open_path = Path.open

        def fail_read(path, mode="r", *args, **kwargs):
            if path.suffix == ".jsonl" and mode == "r":
                raise PermissionError("read blocked")
            return open_path(path, mode, *args, **kwargs)

        record = {"traceId": "trace-read-failure", "user": "新一轮"}
        with patch.object(Path, "open", fail_read):
            app.finish_turn_record(CONVERSATION_ID, record, record["traceId"])

        records = app.read_records(self.conversations / f"{CONVERSATION_ID}.jsonl")
        self.assertEqual(records[0]["user"], "看看 CKDYN 怎么走")
        self.assertEqual(records[1], record)

    def test_open_reads_the_library_from_older_tool_names(self):
        record = {
            "timestamp": "2026-11-20T10:00:00+08:00",
            "mode": "readonly",
            "user": "查一下",
            "timeline": [{"kind": "tool", "rawName": "mcp__zongzhuang-mes-prod__query", "result": "ok"}],
        }
        self.conversations.mkdir(parents=True, exist_ok=True)
        (self.conversations / f"{CONVERSATION_ID}.jsonl").write_text(
            json.dumps(record, ensure_ascii=False) + "\n", encoding="utf-8"
        )

        body = self.client.get(f"/api/agent/conversations/{CONVERSATION_ID}").json()
        self.assertEqual(body["source"], "zongzhuang-mes-prod")
        self.assertEqual(body["mode"], "readonly")


if __name__ == "__main__":
    unittest.main()
