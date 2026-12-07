"""Codex app-server JSONL transport for short, bounded requests."""

from __future__ import annotations

import json
import os
import subprocess
import threading
from contextlib import contextmanager, suppress
from pathlib import Path


def plan_events(
    process, prompt: str, model: str, effort: str, session_id: str,
    images: tuple[Path, ...], allowed_servers: set[str],
):
    """Run a native Plan turn and translate notifications to the exec event shape."""
    def send(message: dict) -> None:
        process.stdin.write((json.dumps(message) + "\n").encode("utf-8"))
        process.stdin.flush()

    def receive():
        for line in process.stdout:
            message = json.loads(line)
            if "id" in message and "method" in message:
                if message["method"] == "item/tool/requestUserInput":
                    send({"id": message["id"], "result": {"answers": {}}})
                else:
                    send({"id": message["id"], "error": {"code": -32601, "message": "Unavailable in workbench Plan mode"}})
                continue
            yield message

    incoming = receive()
    request_id = 0

    def request(method: str, params: dict) -> dict:
        nonlocal request_id
        request_id += 1
        send({"id": request_id, "method": method, "params": params})
        for message in incoming:
            if message.get("id") == request_id:
                if message.get("error"):
                    raise RuntimeError(message["error"].get("message") or method)
                return message.get("result") or {}
        raise RuntimeError("Codex app-server closed before responding")

    try:
        request("initialize", {
            "clientInfo": {"name": "orbit_mes", "version": "1.0"},
            "capabilities": {"experimentalApi": True},
        })
        send({"method": "initialized"})
        options = {"model": model, "sandbox": "read-only", "approvalPolicy": "on-request"}
        if session_id:
            options.update(threadId=session_id, excludeTurns=True)
        result = request("thread/resume" if session_id else "thread/start", options)
        thread_id = result["thread"]["id"]
        inventory = request("mcpServerStatus/list", {"threadId": thread_id, "limit": 100})
        unexpected = [
            server["name"] for server in inventory["data"]
            if server.get("tools") and (server["name"] not in allowed_servers or "execute" in server["tools"])
        ]
        if inventory.get("nextCursor") or unexpected:
            raise RuntimeError(f"Codex Plan 的 MCP 工具超出权限范围：{', '.join(unexpected) or '清单未列全'}")
        yield {"type": "thread.started", "thread_id": thread_id}
        inputs = [{"type": "text", "text": prompt}]
        inputs.extend({"type": "localImage", "path": str(path)} for path in images)
        result = request("turn/start", {
            "threadId": thread_id, "input": inputs,
            "collaborationMode": {
                "mode": "plan",
                "settings": {"model": model, "reasoning_effort": effort or None, "developer_instructions": None},
            },
        })
        turn_id = result["turn"]["id"]
        for message in incoming:
            params = message.get("params") or {}
            if params.get("threadId") != thread_id:
                continue
            method = message.get("method")
            if method == "turn/completed" and params["turn"]["id"] == turn_id:
                turn = params["turn"]
                if turn["status"] != "completed":
                    yield {"type": "turn.failed", "error": turn.get("error") or {"message": turn["status"]}}
                return
            if params.get("turnId") != turn_id or method not in ("item/started", "item/completed"):
                continue
            item = params["item"].copy()
            kind = item["type"]
            if kind == "mcpToolCall":
                item["type"] = "mcp_tool_call"
            elif kind in ("agentMessage", "plan"):
                item["type"] = "agent_message"
            elif kind == "reasoning":
                item["text"] = "\n".join(item.get("summary") or [])
            yield {"type": method.replace("/", "."), "item": item}
        raise RuntimeError("Codex app-server closed before the Plan turn finished")
    except (RuntimeError, OSError, ValueError, KeyError) as exc:
        yield {"type": "turn.failed", "error": {"message": str(exc)}}
    finally:
        with suppress(OSError):
            process.stdin.close()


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
