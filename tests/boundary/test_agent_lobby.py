import json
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
                if "你是 OrBitMES Agent 大厅的 需求AI" in messages[0]["content"]:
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


class LobbyBoardTests(unittest.TestCase):
    def setUp(self):
        folder = self.enterContext(tempfile.TemporaryDirectory())
        self.board = agent_lobby.LobbyBoard(Path(folder) / "tasks.json")
        self.enterContext(patch.object(self.board, "_remember_async"))
        self.task_id = self.board.create(agent_lobby.LobbyTaskCreate(title="历史任务回放"), "tester")["id"]

    def wait_for_turn(self):
        deadline = monotonic() + 3
        while True:
            task = self.board.detail(self.task_id)
            if not task["thinking"]:
                return task
            self.assertLess(monotonic(), deadline, "协作未结束")
            sleep(0.01)

    @staticmethod
    def plan(*steps, questions=()):
        return json.dumps({
            "summary": "协作计划", "questions": list(questions),
            "steps": [
                {"agent": agent, "objective": title, "title": title, "dependsOn": deps}
                for agent, title, deps in steps
            ],
        }, ensure_ascii=False)

    def assign(self):
        self.board.assign(self.task_id, agent_lobby.COORDINATOR, "admin", True)

    def test_invalid_dependency_and_missing_review_are_rejected(self):
        for plan in (
            self.plan(("不存在", "错误代理", []), ("ops-investigator", "排查", [1])),
            self.plan(("ops-investigator", "排查", [2]), ("dev-verifier", "复核", [])),
            self.plan(("ops-investigator", "排查", []), ("dev-verifier", "复核却没收到排查结果", [])),
            self.plan(("dev-implementer", "实施", []), ("dev-reviewer", "审核", [])),
        ):
            with self.subTest(plan=plan), self.assertRaises(ValueError):
                agent_lobby.parse_plan(plan)

    def test_ops_review_waits_for_replanned_dependency_and_gets_result(self):
        missing_dep = self.plan(("ops-investigator", "看板停更排查", []), ("dev-verifier", "复核", []))
        ordered = self.plan(("ops-investigator", "看板停更排查", []), ("dev-verifier", "复核", [1]))
        review_input = []

        def model(system, context):
            if "availableAgents" in context:
                return ordered if context.get("planValidationError") else missing_dep
            if context.get("step", {}).get("agent") == "dev-verifier":
                review_input.extend(item["result"] for item in context["upstream"])
            return "对照设备上报、入库和接口返回的最后时间点"

        with patch.object(agent_lobby, "_call", side_effect=model) as complete:
            self.assign()
            result = self.wait_for_turn()
        self.assertEqual(result["status"], "待审核")
        self.assertEqual(review_input, ["对照设备上报、入库和接口返回的最后时间点"])
        self.assertEqual(complete.call_count, 5)

    def test_clarification_drops_provisional_steps_and_passes_member_context(self):
        waiting = self.plan(("ops-surveyor", "未确认的旧稿", []), questions=["目标库？"])
        confirmed = self.plan(("ops-investigator", "DSSS 只读排查", []))

        def model(system, context):
            if "availableAgents" in context:
                return confirmed if context["request"] == "基板测试库" else waiting
            if "step" in context:
                self.assertIn("基板测试库", [item["text"] for item in context["memberHistory"]])
            return "只读核对方案"

        with patch.object(agent_lobby, "_call", side_effect=model):
            self.board.comment(self.task_id, "@task-coordinator 帮忙排查", "tester", True)
            task = self.wait_for_turn()
            self.assertEqual(task["status"], "待确认")
            self.assertEqual(task["plan"]["steps"], [])
            self.board.comment(self.task_id, "基板测试库", "tester", True)
            task = self.wait_for_turn()
        self.assertEqual(task["status"], "待审核")
        self.assertEqual([step["title"] for step in task["plan"]["steps"]], ["DSSS 只读排查"])

    def test_failed_planning_and_summary_leave_actionable_status(self):
        plan = self.plan(("ops-investigator", "排查", []))
        for replies in ([""], ["无效计划", "仍无效"], [plan, "排查结论", ""]):
            with self.subTest(replies=replies), patch.object(agent_lobby, "_call", side_effect=replies):
                self.assign()
                task = self.wait_for_turn()
                self.assertEqual(task["status"], "待确认")
                self.assertEqual(task["messages"][-1]["role"], "system")

    def test_retry_only_runs_new_work_and_can_reach_review_after_failure(self):
        first = self.plan(("ops-investigator", "DSSS 首轮取证", []))
        retry = self.plan(("ops-investigator", "DSSS 补证", []))
        with patch.object(agent_lobby, "_call", side_effect=[first, "", "待补证", retry, "补证草稿", "可送审"]):
            self.assign()
            self.assertEqual(self.wait_for_turn()["status"], "待确认")
            self.board.comment(self.task_id, "按补充条件重试", "tester", True)
            result = self.wait_for_turn()
        self.assertEqual(result["status"], "待审核")
        self.assertEqual([step["status"] for step in result["plan"]["steps"]], ["失败", "已完成"])
        self.assertEqual(self.board.list_state()["tasks"][0]["stepsTotal"], 1)

    def test_legacy_unconfirmed_steps_do_not_run_or_count_in_followup(self):
        legacy = agent_lobby.parse_plan(self.plan(("ops-investigator", "旧计划取证", [])))
        legacy["questions"] = ["发生在哪个环境？"]
        with self.board.lock:
            task = self.board.tasks[self.task_id]
            task["status"] = "待确认"
            task["assignee"] = agent_lobby.COORDINATOR
            task["plan"] = legacy
            self.board._save()
        self.board = agent_lobby.LobbyBoard(self.board.path)
        next_plan = self.plan(
            ("ops-investigator", "按模拟数字解释", []),
            ("dev-verifier", "只复核本轮算式", [1]),
        )
        executed = []

        def model(system, context):
            if "availableAgents" in context:
                return next_plan
            if "step" in context:
                executed.append(context["step"]["title"])
            return "只核对模拟数值"

        with patch.object(self.board, "_remember_async"), patch.object(agent_lobby, "_call", side_effect=model):
            self.board.comment(self.task_id, "只测模拟数值", "tester", True)
            result = self.wait_for_turn()
        self.assertEqual(executed, ["按模拟数字解释", "只复核本轮算式"])
        self.assertEqual([step["status"] for step in result["plan"]["steps"]], ["跳过", "已完成", "已完成"])
        self.assertEqual(result["plan"]["currentStepIds"], [step["id"] for step in result["plan"]["steps"][1:]])
        self.assertEqual(self.board.list_state()["tasks"][0]["stepsTotal"], 2)

    def test_dependencies_start_as_soon_as_ready_and_failures_skip_descendants(self):
        plan = self.plan(
            ("ops-investigator", "慢分支", []),
            ("ops-investigator", "先失败", []),
            ("dev-verifier", "失败的后继", [2]),
            ("dev-reviewer", "失败的后继之二", [3]),
            ("dev-verifier", "独立快分支", []),
            ("dev-reviewer", "快分支的后继", [5]),
        )
        release = Event()
        review_started = Event()

        def model(system, context):
            if "availableAgents" in context:
                return plan
            if "step" in context:
                title = context["step"]["title"]
                if title == "慢分支":
                    release.wait(3)
                if title == "先失败":
                    return ""
                if title == "快分支的后继":
                    self.assertEqual([item["title"] for item in context["upstream"]], ["独立快分支"])
                    review_started.set()
            return "结论"

        with patch.object(agent_lobby, "_call", side_effect=model):
            self.assign()
            try:
                self.assertTrue(review_started.wait(2))
            finally:
                release.set()
                task = self.wait_for_turn()
        self.assertEqual(task["status"], "待确认")
        self.assertEqual([step["status"] for step in task["plan"]["steps"]],
                         ["已完成", "失败", "跳过", "跳过", "已完成", "已完成"])

    def test_busy_mutations_return_conflict_without_persisting(self):
        entered = Event()
        release = Event()

        def model(system, context):
            entered.set()
            release.wait(3)
            return self.plan(questions=["目标库？"])

        client = TestClient(app.app)
        with (
            patch.object(app, "LOBBY_BOARD", self.board),
            patch.object(app, "current_identity", return_value=("admin", "admin")),
            patch.object(app, "describe", return_value={"ready": True}),
            patch.object(agent_lobby, "_call", side_effect=model),
        ):
            self.assign()
            try:
                self.assertTrue(entered.wait(2))
                url = f"/api/lobby/tasks/{self.task_id}"
                self.assertEqual(client.post(f"{url}/comments", json={"text": "补充"}).status_code, 409)
                self.assertEqual(client.post(f"{url}/assign", json={"assignee": "dev-verifier"}).status_code, 409)
                self.assertEqual(client.post(f"{url}/status", json={"status": "已关闭"}).status_code, 409)
                task = client.get(url).json()["task"]
                self.assertEqual(task["assignee"], agent_lobby.COORDINATOR)
                self.assertFalse(task["messages"])
            finally:
                release.set()
                self.wait_for_turn()

    def test_restart_marks_interrupted_round(self):
        with patch.object(agent_lobby, "_call", return_value="备用"):
            self.board.set_status(self.task_id, "执行中", "admin")
            recovered = agent_lobby.LobbyBoard(self.board.path).detail(self.task_id)
        self.assertEqual(recovered["status"], "待确认")
        self.assertIn("重启", recovered["messages"][-1]["text"])
