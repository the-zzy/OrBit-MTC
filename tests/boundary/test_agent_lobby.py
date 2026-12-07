import tempfile
import unittest
from pathlib import Path
from threading import Event
from time import monotonic, sleep
from unittest.mock import patch

from fastapi.testclient import TestClient

from server import agent_lobby, app


class AgentLobbyTests(unittest.TestCase):
    def test_lobby_requires_login(self):
        client = TestClient(app.app)
        self.assertEqual(client.get("/api/agent/lobby").status_code, 401)
        self.assertEqual(client.post("/api/agent/lobby", json={"text": "讨论验收条件"}).status_code, 401)

    def test_members_share_messages_and_replies_survive_a_new_room_instance(self):
        with (
            tempfile.TemporaryDirectory() as folder,
            patch.object(app, "describe", return_value={"ready": True}),
        ):
            path = Path(folder) / "room.jsonl"
            room = agent_lobby.LobbyRoom(path)
            entered = Event()
            finish = Event()

            def model(messages, **_):
                if "你是 OrBitMES Agent 大厅的需求AI" in messages[0]["content"]:
                    entered.set()
                    finish.wait(2)
                    return "验收条件草稿。\n@审核AI 检查遗漏"
                self.assertIn("检查遗漏", messages[1]["content"])
                self.assertIn("验收条件草稿", messages[1]["content"])
                return "应补充重复提交场景。"

            client = TestClient(app.app)
            with patch.object(app, "LOBBY_ROOM", room), patch.object(agent_lobby, "complete", side_effect=model):
                try:
                    with patch.object(app, "current_identity", return_value=("alice", "user")):
                        response = client.post("/api/agent/lobby", json={"text": "@需求AI 讨论报工验收", "agent": "实施AI"})
                    self.assertEqual(response.status_code, 202)
                    self.assertTrue(entered.wait(2))
                    with patch.object(app, "current_identity", return_value=("bob", "user")):
                        history = client.get("/api/agent/lobby").json()
                        self.assertEqual(history["messages"][0]["account"], "alice")
                        self.assertEqual(history["thinking"], "需求AI")
                        self.assertEqual(client.post("/api/agent/lobby", json={"text": "另一条消息"}).status_code, 409)
                finally:
                    finish.set()
                    deadline = monotonic() + 2
                    while room.state()["thinking"] and monotonic() < deadline:
                        sleep(0.01)

            with patch.object(app, "LOBBY_ROOM", agent_lobby.LobbyRoom(path)), patch.object(
                app, "current_identity", return_value=("bob", "user")
            ):
                history = client.get("/api/agent/lobby").json()
            self.assertEqual([message["speaker"] for message in history["messages"]], ["成员", "需求AI", "审核AI"])
            self.assertIsNone(history["thinking"])

    def test_repeated_handoffs_stop_after_four_replies(self):
        replies = ["@审核AI 审核", "@需求AI 修订"] * 3
        with patch.object(agent_lobby, "complete", side_effect=replies) as model:
            events = list(agent_lobby.run_lobby(agent_lobby.LobbyRequest(text="梳理需求"), []))
        self.assertEqual(model.call_count, 4)
        self.assertEqual(events[-1]["type"], "done")
