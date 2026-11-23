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
            '{"title":"报检没推送","summary":"查了 QMS MESID","target":{"mcp":"jiban","category":"ops","feature":"qms-push"},"steps":[{"title":"查 QMS","detail":"按 MESID 查"}]}\n'
            "```"
        )
        parsed = agent_plan.extract_plan(text)
        self.assertEqual(parsed["title"], "报检没推送")
        self.assertEqual(parsed["target"]["mcp"], "jiban-mes-prod")
        self.assertEqual(parsed["target"]["feature"], "qms-push")
        self.assertEqual(parsed["steps"][0]["title"], "查 QMS")

    def test_text_without_json_falls_back_to_summary(self):
        parsed = agent_plan.extract_plan("只有一段说明。")
        self.assertEqual(parsed["summary"], "只有一段说明。")
        self.assertEqual(parsed["steps"], [])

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

    def test_agent_result_creates_a_plan_and_pushes_it_to_review(self):
        plan = agent_plan.apply_agent_result(
            "chat-001",
            agent_plan.extract_plan('```json\n{"title":"收集","steps":[{"title":"查"}]}\n```'),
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
        self.assertEqual(second["status"], agent_plan.STATUS_REVIEW)
        self.assertEqual(agent_plan.read_plan(first["id"])["status"], agent_plan.STATUS_ARCHIVED)

    def test_archive_writes_the_task_document_and_the_readme_row(self):
        plan = agent_plan.new_plan("chat-003", "报检推送排查")
        agent_plan.apply_edits(
            plan,
            {
                "title": "报检推送排查",
                "summary": "查 QMS MESID 找漏推原因",
                "target": {"mcp": "jiban-mes-prod", "category": "ops", "feature": "qms-movedate-push"},
                "steps": [{"title": "查 MESID", "detail": "按批号查", "done": True}],
            },
        )
        archived = agent_plan.archive_plan(plan)

        document = self.tasks / "jiban-mes-prod" / "ops" / "qms-movedate-push" / "plan.md"
        self.assertTrue(document.is_file())
        text = document.read_text(encoding="utf-8")
        self.assertIn("# 报检推送排查", text)
        self.assertIn("- [x] 查 MESID", text)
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
                "summary": "说明",
                "target": {"mcp": "jiban-mes-prod", "category": "dev", "feature": "demo-task"},
                "steps": [{"id": "s1", "title": "第一步", "detail": "做什么", "done": False}],
            },
        )
        self.assertEqual(saved.status_code, 200)
        self.assertEqual(saved.json()["steps"][0]["title"], "第一步")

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
                "summary": "",
                "target": {"mcp": "jiban-mes-prod", "category": "dev", "feature": "demo-task"},
                "steps": [],
            },
        )
        self.client.post(f"/api/agent/plans/{plan_id}/complete")
        again = self.client.put(
            f"/api/agent/plans/{plan_id}",
            json={"title": "y", "summary": "", "target": {}, "steps": []},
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
