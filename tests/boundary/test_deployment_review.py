"""Verify the publish gate and byte-for-byte archive without making database connections."""

import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from fastapi import FastAPI
from fastapi.testclient import TestClient

from scripts.sql_put import split_reviewed_batches
from server import deployment_review as deployment


class DeploymentTest(unittest.TestCase):
    def test_same_test_sql_is_not_resubmitted_when_result_is_unconfirmed(self):
        with tempfile.TemporaryDirectory() as work:
            root = Path(work)
            tasks = root / "tasks"
            tasks.mkdir()
            (tasks / "deploy.sql").write_text("SELECT 1", encoding="utf-8")
            (tasks / "copy.sql").write_text("SELECT 1", encoding="utf-8")
            catalog = root / "db" / "catalog"
            catalog.mkdir(parents=True)
            (catalog / "sample-test").touch()
            queue = deployment.DeploymentQueue()
            self.addCleanup(queue.worker.shutdown)
            with (patch.multiple(deployment, ROOT=root, ARCHIVE=root / "archive"),
                  patch.object(queue.worker, "submit") as submit):
                first = queue.enqueue(deployment.DeployRequest(
                    source="sample-test", paths=["tasks/deploy.sql"], expected_result="发布测试库", procedures=[],
                ), "boss", "chat1")
                deployment.save(root / "archive" / first["id"], first, "unconfirmed")
                second = queue.enqueue(deployment.DeployRequest(
                    source="sample-test", paths=["tasks/copy.sql"], expected_result="补充发布说明", procedures=[],
                ), "boss", "chat1")
                self.assertEqual(second["id"], first["id"])
                self.assertEqual(second["status"], "unconfirmed")
                submit.assert_called_once()

    def test_restart_only_resumes_jobs_that_never_started(self):
        with tempfile.TemporaryDirectory() as work:
            archive = Path(work)
            for state in ("queued", "publishing"):
                folder = archive / state
                folder.mkdir()
                deployment.save(folder, {"flow": "publish"}, state)
            queue = deployment.DeploymentQueue()
            self.addCleanup(queue.worker.shutdown)
            with patch.object(deployment, "ARCHIVE", archive), patch.object(queue.worker, "submit") as submit:
                queue.resume()
            self.assertEqual(submit.call_count, 1)
            self.assertEqual(submit.call_args.args[1], archive / "queued")
            self.assertEqual(deployment.load_record(archive / "publishing")["status"], "unconfirmed")

    def test_only_top_level_go_separates_reviewed_batches(self):
        first = "SELECT 'one\n-- keep\nGO\ntwo'; /* nested /* comment */\nGO\n*/\n"
        second = "SELECT [literal]]name];\n"
        self.assertEqual(split_reviewed_batches(first + "GO -- next\n" + second), [first, second])

    def test_agent_submission_archives_order_and_executes_snapshots(self):
        with tempfile.TemporaryDirectory() as work:
            root = Path(work)
            tasks = root / "tasks"
            tasks.mkdir()
            catalog = root / "db" / "catalog"
            catalog.mkdir(parents=True)
            (catalog / "sample-prod").touch()
            (tasks / "first.sql").write_bytes(b"SELECT 1")
            (tasks / "second.sql").write_bytes(b"SELECT 2")
            (tasks / "rollback.sql").write_bytes(b"SELECT 3")
            archive = root / "archive"
            queue = deployment.DeploymentQueue()
            app = FastAPI()
            app.include_router(deployment.make_router(lambda: True, lambda: "boss"))
            client = TestClient(app, client=("127.0.0.1", 12345))
            token = queue.grant("boss", "chat1")
            payload = {"source": "sample-prod", "paths": ["tasks/first.sql", "tasks/second.sql"],
                       "evidence": ["tasks/rollback.sql"], "expected_result": "release",
                       "procedures": ["dbo.Repair"]}

            executed = []

            def execute(command, **options):
                self.assertEqual(command[-1], "--reviewed-release")
                executed.extend(Path(file).read_bytes() for file in command[-3:-1])

            with (patch.multiple(deployment, ROOT=root, ARCHIVE=archive, queue=queue),
                  patch.object(deployment.subprocess, "run", side_effect=execute)):
                path = deployment.AGENT_SUBMIT
                self.assertEqual(client.post(path, json=payload).status_code, 403)
                headers = {"X-Deployment-Token": token}
                response = client.post(path, json=payload, headers=headers)
                self.assertEqual(response.status_code, 202)
                first = response.json()["id"]
                # The worktree may change after submission; only the archived snapshot runs.
                (tasks / "first.sql").write_bytes(b"worktree modified after submission")
                queue.worker.shutdown()
                verdict = client.get(f"{path}?job_id={first}", headers=headers).json()
                self.assertEqual(verdict["status"], "released")
                other = queue.grant("boss", "other-chat")
                self.assertEqual(client.get(f"{path}?job_id={first}", headers={"X-Deployment-Token": other}).status_code, 404)
                queue.revoke(token)
                self.assertEqual(client.post(path, json=payload, headers=headers).status_code, 403)
                self.assertEqual(executed, [b"SELECT 1", b"SELECT 2"])
                results = client.get("/api/deployment/submissions?conversation=chat1").json()
                self.assertEqual({entry["id"]: entry["status"] for entry in results}, {first: "released"})
                self.assertEqual((archive / first / "01.sql").read_bytes(), b"SELECT 1")
