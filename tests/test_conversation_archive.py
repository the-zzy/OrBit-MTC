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

    def test_deleting_an_archived_conversation_clears_the_index(self):
        write_conversation(self.conversations)
        self.client.post(f"/api/agent/conversations/{CONVERSATION_ID}/archive")

        response = self.client.delete(f"/api/agent/conversations/{CONVERSATION_ID}")
        self.assertEqual(response.status_code, 200)

        listed = self.client.get("/api/agent/conversations").json()
        self.assertEqual(listed["conversations"], [])
        self.assertEqual(listed["archived"], [])
        index = json.loads((self.conversations / "archive-index.json").read_text(encoding="utf-8"))
        self.assertEqual(index, {})

    def test_unknown_conversation_cannot_be_archived(self):
        response = self.client.post("/api/agent/conversations/conv-missing-1/archive")
        self.assertEqual(response.status_code, 404)


if __name__ == "__main__":
    unittest.main()
