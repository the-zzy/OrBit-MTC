"""Codex app-server JSONL transport for short, bounded requests."""

from __future__ import annotations

import json
import os
import subprocess
import threading
from contextlib import contextmanager
from pathlib import Path


@contextmanager
def connection(cli: str, cwd: Path, timeout_seconds: int):
    env = os.environ.copy()
    if not env.get("CODEX_HOME"):
        env["CODEX_HOME"] = str(Path.home() / ".codex")
    with subprocess.Popen(
        [cli, "-a", "never", "app-server", "--listen", "stdio://"], cwd=cwd,
        stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
        text=True, encoding="utf-8", env=env,
    ) as process:
        def send(message: dict) -> None:
            process.stdin.write(json.dumps(message) + "\n")
            process.stdin.flush()

        def events():
            for line in process.stdout:
                yield json.loads(line)

        incoming = events()
        sequence = 0

        def request(method: str, params: dict | None = None) -> dict:
            nonlocal sequence
            sequence += 1
            message = {"method": method, "id": sequence}
            if params is not None:
                message["params"] = params
            send(message)
            for event in incoming:
                if event.get("id") != sequence or "method" in event:
                    continue
                if "error" in event:
                    raise RuntimeError(str(event["error"].get("message") or "Codex 请求失败")[:300])
                return event.get("result") or {}
            raise RuntimeError("Codex 未返回响应")

        timeout = threading.Timer(timeout_seconds, process.kill)
        timeout.start()
        try:
            request("initialize", {"clientInfo": {"name": "orbit_mes", "version": "1.0"}})
            send({"method": "initialized"})
            yield request, incoming
        finally:
            timeout.cancel()
            if process.poll() is None:
                process.kill()


def compact(cli: str, cwd: Path, thread_id: str, model: str) -> None:
    with connection(cli, cwd, 120) as (request, incoming):
        request("thread/resume", {
            "threadId": thread_id, "approvalPolicy": "never", "sandbox": "read-only",
            "model": model, "cwd": str(cwd), "excludeTurns": True,
        })
        request("thread/compact/start", {"threadId": thread_id})
        for event in incoming:
            params = event.get("params") or {}
            if params.get("threadId") != thread_id or event.get("method") != "turn/completed":
                continue
            turn = params.get("turn") or {}
            if turn.get("status") == "completed":
                return
            raise RuntimeError("Codex 上下文压缩未完成")
        raise RuntimeError("未收到 Codex 压缩完成事件")
