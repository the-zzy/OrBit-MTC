"""Verify the release gate and byte-for-byte archive without making database connections."""

import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from fastapi import FastAPI
from fastapi.testclient import TestClient

from scripts.sql_put import split_reviewed_batches
from server import deployment_review as deployment


class DeploymentTest(unittest.TestCase):
    def test_only_top_level_go_separates_reviewed_batches(self):
        first = "SELECT 'one\n-- keep\nGO\ntwo'; /* nested /* comment */\nGO\n*/\n"
        second = "SELECT [literal]]name];\n"
        self.assertEqual(split_reviewed_batches(first + "GO -- next\n" + second), [first, second])

    def test_agent_submission_archives_order_and_runs_only_when_review_passes(self):
        with tempfile.TemporaryDirectory() as work:
            root = Path(work)
            tasks = root / "tasks"
            tasks.mkdir()
            catalog = root / "db" / "catalog"
            catalog.mkdir(parents=True)
            (catalog / "sample-prod").touch()
            (tasks / "first.sql").write_bytes(b"SELECT 1")
            (tasks / "second.sql").write_bytes(b"SELECT 2")
            (tasks / "verification.md").write_bytes(b"test results")
            archive = root / "archive"
            queue = deployment.DeploymentQueue()
            app = FastAPI()
            app.include_router(deployment.make_router(lambda: True, lambda: "boss"))
            client = TestClient(app, client=("127.0.0.1", 12345))
            token = queue.grant("boss", "chat1")
            payload = {"source": "sample-prod", "paths": ["tasks/first.sql", "tasks/second.sql"],
                       "evidence": ["tasks/verification.md"], "expected_result": "release",
                       "procedures": ["dbo.Repair"], "deploy": True}

            def review(record, folder):
                (tasks / "first.sql").write_bytes(b"worktree modified after submission")
                status = "blocked" if record["intent"] == "stop" else "passed"
                return {"status": status, "summary": status}

            executed = []

            def execute(command, **options):
                self.assertEqual(command[-1], "--reviewed-release")
                executed.extend(Path(file).read_bytes() for file in command[-3:-1])

            with (patch.multiple(deployment, ROOT=root, ARCHIVE=archive, queue=queue),
                  patch.object(deployment, "inspect_sql", side_effect=review),
                  patch.object(deployment.subprocess, "run", side_effect=execute)):
                path = deployment.AGENT_SUBMIT
                self.assertEqual(client.post(path, json=payload).status_code, 403)
                headers = {"X-Deployment-Token": token}
                response = client.post(path, json=payload, headers=headers)
                self.assertEqual(response.status_code, 202)
                first = response.json()["id"]
                blocked = client.post(path, json={**payload, "expected_result": "stop"}, headers=headers)
                self.assertEqual(blocked.status_code, 202)
                review_only = client.post(path, json={**payload, "deploy": False, "evidence": []}, headers=headers)
                self.assertEqual(review_only.status_code, 202)
                queue.worker.shutdown()
                result_path = f"{path}?job_id={review_only.json()['id']}"
                verdict = client.get(result_path, headers=headers).json()
                self.assertEqual(verdict["review"], {"status": "passed", "summary": "passed"})
                other = queue.grant("boss", "other-chat")
                self.assertEqual(client.get(result_path, headers={"X-Deployment-Token": other}).status_code, 404)
                queue.revoke(token)
                self.assertEqual(client.post(path, json=payload, headers=headers).status_code, 403)
                self.assertEqual(executed, [b"SELECT 1", b"SELECT 2"])
                results = client.get("/api/deployment/submissions?conversation=chat1").json()
                self.assertEqual({entry["id"]: entry["status"] for entry in results},
                                 {first: "released", blocked.json()["id"]: "blocked", review_only.json()["id"]: "passed"})
                self.assertEqual((archive / first / "01.sql").read_bytes(), b"SELECT 1")
