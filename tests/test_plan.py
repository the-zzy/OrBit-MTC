import json
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from fastapi.testclient import TestClient

from agent import plan as agent_plan
from server import app


class PlanParseTests(unittest.TestCase):
    def test_json_fence_becomes_the_plan(self):
        text = (
            "先查了库，结论如下。\n```json\n"
            '{"title":"报检没推送","functions":"报检","procedures":"Txn_QmsPush","userWords":"没推过去","coreRequest":"要推到 QMS","reasonable":"是","defaultSolution":"补推","impactScope":"这一张单","accepted":"否","handoff":true,"target":{"mcp":"jiban","category":"ops","feature":"qms-push"}}\n'
            "```"
        )
        parsed = agent_plan.extract_plan(text)
        self.assertEqual(parsed["title"], "报检没推送")
        self.assertEqual(parsed["functions"], "报检")
        self.assertEqual(parsed["procedures"], "Txn_QmsPush")
        self.assertEqual(parsed["userWords"], "没推过去")
        self.assertEqual(parsed["coreRequest"], "要推到 QMS")
        self.assertEqual(parsed["reasonable"], "是")
        self.assertEqual(parsed["defaultSolution"], "补推")
        self.assertEqual(parsed["impactScope"], "这一张单")
        self.assertEqual(parsed["accepted"], "否")
        self.assertTrue(parsed["handoff"])
        self.assertEqual(parsed["target"]["mcp"], "jiban-mes-prod")
        self.assertEqual(parsed["target"]["feature"], "qms-push")

    def test_user_requirement_asks_in_plain_language(self):
        text = agent_plan.user_requirement_instructions("jiban-mes-prod", "基板")
        self.assertIn("正文只写问题", text)
        self.assertIn("不要问对方数据库", text)
        self.assertIn("页面不会展示这段", text)
        self.assertIn("handoff 必须是 false", text)
        self.assertIn("jiban-mes-prod", text)

    def test_text_without_json_falls_back_to_user_words(self):
        parsed = agent_plan.extract_plan("只有一段说明。")
        self.assertEqual(parsed["userWords"], "只有一段说明。")
        self.assertFalse(parsed["handoff"])

    def test_short_library_name_is_expanded(self):
        self.assertEqual(agent_plan.normalize_target({"mcp": "guangyuan-wms"})["mcp"], "guangyuan-wms-prod")
        self.assertEqual(agent_plan.normalize_target({"mcp": "shuma"})["mcp"], "shuma-mes-prod")

    def test_bad_category_and_feature_are_dropped(self):
        target = agent_plan.normalize_target({"category": "nope", "feature": "Bad_Name"})
        self.assertEqual(target["category"], "dev")
        self.assertEqual(target["feature"], "")


class PlanLifecycleTests(unittest.TestCase):
    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        self.root = Path(self.folder.name)
        self.tasks = self.root / "tasks"
        self.tasks.mkdir()
        (self.tasks / "README.md").write_text(
            "# 任务交付物\n\n## 当前任务\n\n| 任务 | 目录 |\n|---|---|\n| 旧任务 | `tasks/jiban-mes-prod/dev/old/` |\n",
            encoding="utf-8",
        )
        self.patches = [
            patch.object(agent_plan, "PLAN_DIR", self.root / "plans"),
            patch.object(agent_plan, "TASKS_DIR", self.tasks),
            patch.object(agent_plan, "TASKS_README", self.tasks / "README.md"),
        ]
        for item in self.patches:
            item.start()

    def tearDown(self):
        for item in self.patches:
            item.stop()
        self.folder.cleanup()

    def test_open_questions_keep_the_plan_collecting(self):
        plan = agent_plan.apply_agent_result(
            "chat-003",
            agent_plan.extract_plan('```json\n{"title":"还要问","handoff":false,"coreRequest":"功能名还没有"}\n```'),
        )
        self.assertEqual(plan["status"], agent_plan.STATUS_COLLECTING)
        self.assertEqual(plan["coreRequest"], "功能名还没有")
        self.assertFalse(plan["handoff"])

    def test_agent_result_creates_a_plan_and_pushes_it_to_review(self):
        plan = agent_plan.apply_agent_result(
            "chat-001",
            agent_plan.extract_plan('```json\n{"title":"收集","handoff":true,"coreRequest":"要改提示"}\n```'),
        )
        self.assertEqual(plan["status"], agent_plan.STATUS_REVIEW)
        self.assertEqual(plan["conversationId"], "chat-001")
        self.assertEqual(len(agent_plan.list_plans("chat-001")), 1)

    def test_archived_plan_is_not_overwritten_by_a_new_turn(self):
        first = agent_plan.new_plan("chat-002", "第一版")
        agent_plan.apply_edits(first, {"target": {"mcp": "jiban-mes-prod", "category": "dev", "feature": "demo"}})
        agent_plan.archive_plan(first)

        second = agent_plan.apply_agent_result("chat-002", agent_plan.extract_plan('```json\n{"title":"第二版"}\n```'))
        self.assertNotEqual(second["id"], first["id"])
        self.assertEqual(second["status"], agent_plan.STATUS_COLLECTING)
        self.assertEqual(agent_plan.read_plan(first["id"])["status"], agent_plan.STATUS_ARCHIVED)

    def test_archive_writes_the_task_document_and_the_readme_row(self):
        plan = agent_plan.new_plan("chat-003", "报检推送排查")
        agent_plan.apply_edits(
            plan,
            {
                "title": "报检推送排查",
                "functions": "报检",
                "procedures": "Txn_QmsPush",
                "userWords": "没推过去",
                "coreRequest": "要推到 QMS",
                "reasonable": "是",
                "defaultSolution": "补推这一张",
                "impactScope": "这一张单",
                "accepted": "否",
                "handoff": True,
                "target": {"mcp": "jiban-mes-prod", "category": "ops", "feature": "qms-movedate-push"},
            },
        )
        archived = agent_plan.archive_plan(plan)

        document = self.tasks / "jiban-mes-prod" / "ops" / "qms-movedate-push" / "plan.md"
        self.assertTrue(document.is_file())
        text = document.read_text(encoding="utf-8")
        self.assertIn("# 报检推送排查", text)
        self.assertIn("## 涉及的功能", text)
        self.assertIn("Txn_QmsPush", text)
        self.assertIn("## 是否转接管理员", text)
        self.assertIn("是", text)
        self.assertEqual(archived["archivePath"], "tasks/jiban-mes-prod/ops/qms-movedate-push/plan.md")

        readme = (self.tasks / "README.md").read_text(encoding="utf-8")
        self.assertIn("tasks/jiban-mes-prod/ops/qms-movedate-push/", readme)
        self.assertIn("| 旧任务 |", readme)

    def test_archive_refuses_an_incomplete_target(self):
        plan = agent_plan.new_plan("chat-004", "没选库")
        with self.assertRaises(agent_plan.PlanError):
            agent_plan.archive_plan(plan)


class PlanApiTests(unittest.TestCase):
    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        self.root = Path(self.folder.name)
        self.tasks = self.root / "tasks"
        self.tasks.mkdir()
        (self.tasks / "README.md").write_text("# 任务交付物\n\n| 任务 | 目录 |\n|---|---|\n", encoding="utf-8")
        self.patches = [
            patch.object(agent_plan, "PLAN_DIR", self.root / "plans"),
            patch.object(agent_plan, "TASKS_DIR", self.tasks),
            patch.object(agent_plan, "TASKS_README", self.tasks / "README.md"),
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

    def test_plan_is_created_edited_submitted_and_archived(self):
        created = self.client.post("/api/agent/plans", json={"conversationId": "chat-100", "title": "改一改"})
        self.assertEqual(created.status_code, 200)
        plan_id = created.json()["id"]
        self.assertEqual(created.json()["status"], "collecting")

        saved = self.client.put(
            f"/api/agent/plans/{plan_id}",
            json={
                "title": "改一改",
                "functions": "报检",
                "procedures": "Txn_QmsPush",
                "userWords": "没推过去",
                "coreRequest": "要推到 QMS",
                "reasonable": "是",
                "defaultSolution": "补推",
                "impactScope": "这一张单",
                "accepted": "否",
                "handoff": False,
                "target": {"mcp": "jiban-mes-prod", "category": "dev", "feature": "demo-task"},
            },
        )
        self.assertEqual(saved.status_code, 200)
        self.assertEqual(saved.json()["coreRequest"], "要推到 QMS")
        self.assertEqual(saved.json()["procedures"], "Txn_QmsPush")

        submitted = self.client.post(f"/api/agent/plans/{plan_id}/submit")
        self.assertEqual(submitted.json()["status"], "review")

        done = self.client.post(f"/api/agent/plans/{plan_id}/complete")
        self.assertEqual(done.status_code, 200)
        self.assertEqual(done.json()["status"], "archived")
        self.assertTrue((self.tasks / "jiban-mes-prod" / "dev" / "demo-task" / "plan.md").is_file())

        listed = self.client.get("/api/agent/plans?conversationId=chat-100").json()["plans"]
        self.assertEqual([item["id"] for item in listed], [plan_id])

    def test_archived_plan_can_not_be_edited(self):
        created = self.client.post("/api/agent/plans", json={"conversationId": "chat-101"})
        plan_id = created.json()["id"]
        self.client.put(
            f"/api/agent/plans/{plan_id}",
            json={
                "title": "x",
                "target": {"mcp": "jiban-mes-prod", "category": "dev", "feature": "demo-task"},
            },
        )
        self.client.post(f"/api/agent/plans/{plan_id}/complete")
        again = self.client.put(
            f"/api/agent/plans/{plan_id}",
            json={"title": "y", "target": {}},
        )
        self.assertEqual(again.status_code, 409)

    def test_archive_without_a_feature_name_is_refused(self):
        created = self.client.post("/api/agent/plans", json={"conversationId": "chat-102"})
        plan_id = created.json()["id"]
        response = self.client.post(f"/api/agent/plans/{plan_id}/complete")
        self.assertEqual(response.status_code, 400)
        self.assertIn("库", response.json()["detail"])


if __name__ == "__main__":
    unittest.main()
