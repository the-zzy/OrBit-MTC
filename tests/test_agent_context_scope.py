"""对话上下文的库作用域。

跨库操作是常态：dev / admin 档不锁库，库只是这轮的起点，
换一次库不该把上下文切掉。计划档锁库，换库就该另起一段对话。
"""

import json
import tempfile
import time
import unittest
from pathlib import Path
from unittest.mock import patch

from fastapi.testclient import TestClient

from server import app
from server import conversation_memory


def write_login_files(root: Path) -> tuple[Path, Path]:
    catalog = root / "catalog"
    secrets = root / "secrets"
    catalog.mkdir()
    secrets.mkdir()
    (catalog / "demo-mes-prod").write_text(
        "STAGE=prod\nLABEL='演示 MES 正式'\nDB=DEMO\n", encoding="utf-8"
    )
    (secrets / "workbench-users.env").write_text(
        "root=rootpw:admin\nbob=bobpw:user\n", encoding="utf-8"
    )
    return catalog, secrets


def finished_records(conversations: Path, conversation_id: str) -> list[dict]:
    path = conversations / f"{conversation_id}.jsonl"
    records: list[dict] = []
    if not path.exists():
        return records
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line:
            continue
        try:
            records.append(json.loads(line))
        except json.JSONDecodeError:
            continue
    return [item for item in records if not item.get("running")]


def wait_for_turns(conversations: Path, conversation_id: str, count: int,
                   timeout: float = 20.0) -> list[dict]:
    deadline = time.time() + timeout
    while time.time() < deadline:
        records = finished_records(conversations, conversation_id)
        if len(records) >= count:
            return records
        time.sleep(0.05)
    raise AssertionError(f"{conversation_id} 没跑到 {count} 轮")


def stream_mock(session_id: str = "sess-1"):
    def fake(*args, **kwargs):
        yield {"type": "meta", "sessionId": session_id}
        yield {"type": "done", "exitCode": 0, "usage": {}, "sessionId": session_id}

    return fake


class ScopeUnitTests(unittest.TestCase):
    def test_only_plan_mode_is_scoped_by_library(self):
        record = {"mode": "admin", "source": "jiban-mes-prod"}
        self.assertTrue(conversation_memory.scope_matches(record, "admin", "zongzhuang-mes-prod"))
        self.assertTrue(conversation_memory.turn_matches(record, "admin", "zongzhuang-mes-prod"))
        self.assertFalse(conversation_memory.scope_matches(record, "dev", "jiban-mes-prod"))
        self.assertFalse(conversation_memory.turn_matches(record, "dev", "jiban-mes-prod"))

    def test_plan_mode_stays_scoped_by_library(self):
        record = {"mode": "plan", "source": "jiban-mes-prod"}
        self.assertTrue(conversation_memory.scope_matches(record, "plan", "jiban-mes-prod"))
        self.assertFalse(conversation_memory.scope_matches(record, "plan", "zongzhuang-mes-prod"))
        self.assertFalse(conversation_memory.turn_matches(record, "plan", "zongzhuang-mes-prod"))

    def test_scope_key_follows_the_same_rule(self):
        self.assertEqual(conversation_memory.scope_key("admin", "jiban-mes-prod"), "admin")
        self.assertEqual(conversation_memory.scope_key("dev", ""), "dev")
        self.assertEqual(conversation_memory.scope_key("plan", "jiban-mes-prod"), "plan:jiban-mes-prod")


class AgentContextScopeTests(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        root = Path(folder.name)
        self.catalog, self.secrets = write_login_files(root)
        self.conversations = root / "conversations"
        self.conversations.mkdir()
        for name, value in (
            ("CATALOG", self.catalog),
            ("SECRETS", self.secrets),
            ("AI_CONVERSATIONS", self.conversations),
        ):
            patcher = patch.object(app, name, value)
            patcher.start()
            self.addCleanup(patcher.stop)
        sessions = patch.dict(app._sessions, clear=True)
        sessions.start()
        self.addCleanup(sessions.stop)

    def admin_client(self) -> TestClient:
        client = TestClient(app.app)
        client.post("/api/login", json={"username": "root", "password": "rootpw"})
        return client

    def plain_client(self) -> TestClient:
        client = TestClient(app.app)
        client.post("/api/login", json={"username": "bob", "password": "bobpw"})
        return client

    def test_admin_switch_library_resumes_the_cli_session(self):
        client = self.admin_client()
        with patch.object(app.agent_runner, "describe", return_value={"ready": True}), patch.object(
            app.agent_runner, "stream", side_effect=stream_mock()
        ) as model_stream:
            first = client.post("/api/agent/run", json={
                "conversationId": "conv-scope-resume", "prompt": "第一轮", "mode": "admin", "source": "",
            })
            self.assertEqual(first.status_code, 200, first.text)
            wait_for_turns(self.conversations, "conv-scope-resume", 1)

            second = client.post("/api/agent/run", json={
                "conversationId": "conv-scope-resume", "prompt": "第二轮", "mode": "admin",
                "source": "jiban-mes-prod", "sessionId": "sess-1",
            })
            self.assertEqual(second.status_code, 200, second.text)
            wait_for_turns(self.conversations, "conv-scope-resume", 2)

        self.assertEqual(model_stream.call_args.args[2], "sess-1")

    def test_release_capability_is_granted_in_dev_and_admin_modes(self):
        client = self.admin_client()
        with patch.object(app.agent_runner, "describe", return_value={"ready": True}), patch.object(
            app.agent_runner, "stream", side_effect=stream_mock()
        ) as model_stream:
            for mode in ("dev", "admin"):
                response = client.post("/api/agent/run", json={
                    "conversationId": f"conv-release-{mode}", "prompt": "核对环境", "mode": mode, "source": "",
                })
                self.assertEqual(response.status_code, 200, response.text)
                self.assertIn('"type": "turn_status"', response.text)
                self.assertIn("deployment", model_stream.call_args.kwargs)

    def test_overloaded_outcome_is_sent_and_persisted(self):
        def overloaded(*args, **kwargs):
            yield {"type": "error", "message": "API Error: 529", "exitCode": 1}

        client = self.admin_client()
        with patch.object(app.agent_runner, "describe", return_value={"ready": True}), patch.object(
            app.agent_runner, "stream", side_effect=overloaded
        ):
            response = client.post("/api/agent/run", json={
                "conversationId": "conv-overloaded", "prompt": "继续", "mode": "dev", "source": "",
            })
        self.assertIn('"outcome": "overloaded"', response.text)
        messages = client.get("/api/agent/conversations/conv-overloaded").json()["messages"]
        self.assertEqual(messages[-1]["meta"]["outcome"], "overloaded")

    def test_admin_switch_library_still_injects_text_history(self):
        """会话续不上时，靠文字记忆兜底：换库也不能把上一轮丢掉。"""
        client = self.admin_client()
        with patch.object(app.agent_runner, "describe", return_value={"ready": True}), patch.object(
            app.agent_runner, "stream", side_effect=stream_mock()
        ) as model_stream:
            first = client.post("/api/agent/run", json={
                "conversationId": "conv-scope-memory", "prompt": "第一轮问的是套模", "mode": "admin", "source": "",
            })
            self.assertEqual(first.status_code, 200, first.text)
            wait_for_turns(self.conversations, "conv-scope-memory", 1)

            second = client.post("/api/agent/run", json={
                "conversationId": "conv-scope-memory", "prompt": "第二轮问的是工单", "mode": "admin",
                "source": "jiban-mes-prod",
            })
            self.assertEqual(second.status_code, 200, second.text)
            wait_for_turns(self.conversations, "conv-scope-memory", 2)

        prompt = model_stream.call_args.args[0]
        self.assertIn("【本对话历史】", prompt)
        self.assertIn("第一轮问的是套模", prompt)

    def test_plan_mode_keeps_libraries_apart(self):
        client = self.plain_client()
        with patch.object(app.agent_runner, "describe", return_value={"ready": True}), patch.object(
            app.agent_runner, "stream", side_effect=stream_mock()
        ) as model_stream:
            first = client.post("/api/agent/run", json={
                "conversationId": "conv-scope-plan", "prompt": "第一轮", "mode": "plan",
                "source": "jiban-mes-prod",
            })
            self.assertEqual(first.status_code, 200, first.text)
            wait_for_turns(self.conversations, "conv-scope-plan", 1)

            second = client.post("/api/agent/run", json={
                "conversationId": "conv-scope-plan", "prompt": "第二轮", "mode": "plan",
                "source": "zongzhuang-mes-prod", "sessionId": "sess-1",
            })
            self.assertEqual(second.status_code, 200, second.text)
            wait_for_turns(self.conversations, "conv-scope-plan", 2)

        self.assertEqual(model_stream.call_args.args[2], "")
        self.assertNotIn("【本对话历史】", model_stream.call_args.args[0])

    def test_switch_cli_rebuilds_history_and_resumes_the_new_thread(self):
        conversation_id = "conv-switch-cli"
        claude_model = "MiniMax-M3.1-Flash"
        codex_model = "GPT-6.2 Sol"
        thread_id = "12345678-1234-1234-1234-123456789abc"
        for index in range(5):
            app.append_conversation(conversation_id, {
                "account": "root", "mode": "dev", "model": claude_model,
                "sessionId": "claude-session", "user": f"此前第 {index} 轮",
                "meta": {"contextScope": "conversation"},
            })
        app.append_conversation(conversation_id, {
            "account": "root", "mode": "dev", "model": claude_model,
            "sessionId": "claude-session", "user": "检查 CK1072 的工作台历史对话",
            "assistant": "未完成的答复", "exitCode": 1,
            "meta": {"contextScope": "conversation", "cancelled": True},
        })
        payload = {
            "conversationId": conversation_id, "mode": "dev", "model": codex_model,
            "sessionId": "claude-session", "prompt": "帮它归档",
        }
        client = self.admin_client()
        with patch.object(app.agent_runner, "describe", return_value={
            "ready": True, "models": [claude_model, codex_model],
        }), patch.object(app.agent_runner, "stream", side_effect=stream_mock(thread_id)) as model_stream:
            response = client.post("/api/agent/run", json=payload)
            self.assertEqual(response.status_code, 200, response.text)
            wait_for_turns(self.conversations, conversation_id, 7)
            prompt, _, session_id, _, model, _ = model_stream.call_args.args
            self.assertEqual((session_id, model), ("", codex_model))
            self.assertIn("此前第 0 轮", prompt)
            self.assertIn("检查 CK1072 的工作台历史对话", prompt)
            self.assertNotIn("未完成的答复", prompt)
            self.assertIn("帮它归档", prompt)

            payload.update(model="GPT-6.1 Terra", prompt="继续")
            with patch.object(app.agent_runner, "describe", return_value={
                "ready": True, "models": [payload["model"]],
            }):
                response = client.post("/api/agent/run", json=payload)
            self.assertEqual(response.status_code, 200, response.text)
            wait_for_turns(self.conversations, conversation_id, 8)
            prompt, _, session_id, _, model, _ = model_stream.call_args.args
            self.assertEqual((session_id, model), (thread_id, payload["model"]))
            self.assertNotIn("【本对话历史】", prompt)


if __name__ == "__main__":
    unittest.main()
