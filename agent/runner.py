"""浏览器版 Agent：用无头 Claude Code 跑一个完整回合，逐条事件吐给页面。

不读 secrets 里的密钥内容，只把它交给子进程的环境变量。
"""

from __future__ import annotations

import json
import os
import shutil
import subprocess
import threading
import time
from collections.abc import Iterator
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ENV_FILE = ROOT / "secrets" / "llm.env"
MCP_FILE = ROOT / ".mcp.json"
VAR = ROOT / "var"

MODES = {
    "readonly": {
        "label": "只读",
        "note": "能读仓库、查八套库，不改文件、不执行命令",
    },
    "plan": {
        "label": "计划",
        "note": "收集任务、查清事实、出实施计划，不改文件、不执行命令",
    },
}

# 工作台是给别人用的，只开放只读。要改文件或执行命令请用 VSCode / 终端。
# plan 模式同样只读，只是让 Agent 按计划格式回话。
ALLOWED_MODES = ("readonly", "plan")

READ_TOOLS = ["Read", "Grep", "Glob", "TodoWrite"]
EDIT_TOOLS = [*READ_TOOLS, "Write", "Edit", "NotebookEdit"]
DENY_ALWAYS = ["Read(./secrets/**)", "Read(**/secrets/**)"]
_run_lock = threading.Lock()


class AgentError(RuntimeError):
    """给页面看的错误。"""


def _load_config() -> dict[str, str]:
    if not ENV_FILE.is_file():
        return {}
    values: dict[str, str] = {}
    for line in ENV_FILE.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, raw = line.split("=", 1)
        values[key.strip()] = raw.strip().strip("'\"")
    return values


def _cli_path() -> str | None:
    for name in ("claude.cmd", "claude.exe", "claude"):
        found = shutil.which(name)
        if found:
            return found
    fallback = Path("E:/soft/npm-global/claude.cmd")
    return str(fallback) if fallback.is_file() else None


def _mcp_servers() -> list[str]:
    try:
        data = json.loads(MCP_FILE.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return []
    return sorted((data.get("mcpServers") or {}).keys())


def server_names() -> list[str]:
    return _mcp_servers()


def _scoped_mcp_config(sources: list[str] | None) -> Path | None:
    """只把本次要查的库写进临时配置；八套全开时沿用项目 .mcp.json。"""
    if not sources:
        return None
    all_servers = _mcp_servers()
    chosen = [name for name in all_servers if name in set(sources)]
    if not chosen:
        raise AgentError("没有可用的库")
    if len(chosen) == len(all_servers):
        return None
    try:
        data = json.loads(MCP_FILE.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as error:
        raise AgentError("读不到 .mcp.json") from error
    servers = data.get("mcpServers") or {}
    scoped = {name: servers[name] for name in chosen if name in servers}
    if not scoped:
        raise AgentError("没有可用的库")
    VAR.mkdir(parents=True, exist_ok=True)
    path = VAR / f"mcp-{'-'.join(scoped)}.json"
    path.write_text(json.dumps({"mcpServers": scoped}, ensure_ascii=False, indent=2), encoding="utf-8")
    return path


def model_names(config: dict[str, str] | None = None) -> list[str]:
    """可选模型。LLM_MODELS 用逗号分开，默认模型始终排在第一个。"""
    config = _load_config() if config is None else config
    names: list[str] = []
    for name in [config.get("LLM_MODEL", ""), *config.get("LLM_MODELS", "").split(",")]:
        cleaned = name.strip()
        if cleaned and cleaned not in names:
            names.append(cleaned)
    return names


def describe() -> dict:
    config = _load_config()
    ready = bool(config.get("LLM_BASE_URL") and config.get("LLM_API_KEY") and config.get("LLM_MODEL"))
    names = model_names(config) if ready else []
    return {
        "ready": ready and _cli_path() is not None,
        "model": names[0] if names else "",
        "models": names,
        "cli": _cli_path() or "",
        "modes": [{"id": key, **value} for key, value in MODES.items() if key in ALLOWED_MODES],
        "servers": _mcp_servers(),
    }


def _allowed_tools(mode: str, sources: list[str] | None = None) -> list[str]:
    base = EDIT_TOOLS if mode == "edit" else READ_TOOLS
    tools = list(base)
    for server in sources or _mcp_servers():
        tools.append(f"mcp__{server}__query")
        if mode in ("readonly", "plan"):
            for extra in ("procedure", "list_tables", "describe_table"):
                tools.append(f"mcp__{server}__{extra}")
    return tools


def _build_env(model: str = "") -> dict[str, str]:
    config = _load_config()
    base, key, default_model = config.get("LLM_BASE_URL", ""), config.get("LLM_API_KEY", ""), config.get("LLM_MODEL", "")
    if not base or not key or not default_model:
        raise AgentError("还没接入大模型")
    chosen = model if model in model_names(config) else default_model
    env = dict(os.environ)
    env.update(
        {
            "ANTHROPIC_BASE_URL": base,
            "ANTHROPIC_AUTH_TOKEN": key,
            "ANTHROPIC_MODEL": chosen,
            "ANTHROPIC_SMALL_FAST_MODEL": config.get("LLM_SMALL_MODEL", chosen),
            "CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC": "1",
        }
    )
    return env


def _command(mode: str, session_id: str, sources: list[str] | None = None, model: str = "") -> list[str]:
    cli = _cli_path()
    if not cli:
        raise AgentError("找不到 claude 命令")
    args = [
        cli,
        "-p",
        "--output-format",
        "stream-json",
        "--verbose",
        "--include-partial-messages",
        "--max-turns",
        "40",
        "--permission-mode",
        "default",
    ]
    config_path = _scoped_mcp_config(sources)
    if config_path is not None:
        args += ["--mcp-config", str(config_path), "--strict-mcp-config"]
    if mode == "full":
        args += ["--dangerously-skip-permissions"]
    else:
        args += ["--allowedTools", ",".join(_allowed_tools(mode, sources))]
        args += ["--disallowedTools", ",".join(DENY_ALWAYS + ["Bash", "Task"])]
    if session_id:
        args += ["--resume", session_id]
    if model:
        args += ["--model", model]
    return args


def _tool_result_text(block: dict) -> str:
    content = block.get("content")
    if isinstance(content, str):
        return content
    parts: list[str] = []
    for item in content or []:
        if not isinstance(item, dict):
            continue
        if item.get("type") == "text":
            parts.append(str(item.get("text", "")))
    return "\n".join(parts)


def stream(
    prompt: str,
    mode: str = "readonly",
    session_id: str = "",
    sources: list[str] | None = None,
    model: str = "",
) -> Iterator[dict]:
    """跑一个回合，逐条产出事件。"""
    if not prompt.strip():
        raise AgentError("请输入问题")
    if mode not in ALLOWED_MODES:
        raise AgentError("工作台只允许只读模式")
    if sources is not None:
        known = set(_mcp_servers())
        unknown = [name for name in sources if name not in known]
        if unknown:
            raise AgentError(f"没有这套库：{unknown[0]}")
        sources = [name for name in _mcp_servers() if name in set(sources)] or None
    if not _run_lock.acquire(blocking=False):
        raise AgentError("上一个回合还没结束，请稍等")
    process = None
    try:
        chosen = model if model in model_names() else ""
        command = _command(mode, session_id, sources, chosen)
        env = _build_env(chosen)
        process = subprocess.Popen(
            command,
            cwd=str(ROOT),
            env=env,
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            bufsize=0,
        )
        assert process.stdin and process.stdout
        process.stdin.write(prompt.encode("utf-8"))
        process.stdin.close()

        saw_delta = False
        answered = False
        block_types: dict[int, str] = {}
        thinking_start = 0.0
        for raw in process.stdout:
            line = raw.decode("utf-8", errors="replace").strip()
            if not line:
                continue
            try:
                event = json.loads(line)
            except json.JSONDecodeError:
                continue
            kind = event.get("type")

            if kind == "system" and event.get("subtype") == "init":
                yield {"type": "meta", "sessionId": event.get("session_id", ""), "model": event.get("model", "")}
            elif kind == "stream_event":
                inner = event.get("event") or {}
                inner_type = inner.get("type")
                index = inner.get("index", 0)
                if inner_type == "content_block_start":
                    saw_delta = False
                    block = inner.get("content_block") or {}
                    block_types[index] = block.get("type", "")
                    if block.get("type") == "thinking":
                        thinking_start = time.monotonic()
                        yield {"type": "thinking_start"}
                elif inner_type == "content_block_stop":
                    if block_types.get(index) == "thinking":
                        yield {"type": "thinking_done", "ms": int((time.monotonic() - thinking_start) * 1000)}
                delta = inner.get("delta") or {}
                if delta.get("type") == "thinking_delta" and delta.get("thinking"):
                    yield {"type": "thinking_delta", "text": delta["thinking"]}
                elif delta.get("type") == "text_delta" and delta.get("text"):
                    saw_delta = True
                    answered = True
                    yield {"type": "text", "text": delta["text"]}
            elif kind == "assistant":
                for block in (event.get("message") or {}).get("content") or []:
                    if block.get("type") == "text" and block.get("text") and not saw_delta:
                        answered = True
                        yield {"type": "text", "text": block["text"]}
                    elif block.get("type") == "tool_use":
                        yield {
                            "type": "tool",
                            "id": block.get("id", ""),
                            "name": block.get("name", ""),
                            "input": block.get("input") or {},
                        }
            elif kind == "user":
                for block in (event.get("message") or {}).get("content") or []:
                    if block.get("type") == "tool_result":
                        yield {
                            "type": "tool_result",
                            "id": block.get("tool_use_id", ""),
                            "isError": bool(block.get("is_error")),
                            "text": _tool_result_text(block)[:20000],
                        }
            elif kind == "result":
                yield {
                    "type": "done",
                    "sessionId": event.get("session_id", "") or session_id,
                    "turns": event.get("num_turns", 0),
                    "durationMs": event.get("duration_ms", 0),
                    "costUsd": event.get("total_cost_usd", 0),
                    "isError": bool(event.get("is_error")) or event.get("subtype") not in (None, "success"),
                    "subtype": event.get("subtype", ""),
                }
                if not answered and isinstance(event.get("result"), str) and event["result"].strip():
                    yield {"type": "text", "text": event["result"].strip()}
        process.wait(timeout=30)
        err = (process.stderr.read() or b"").decode("utf-8", errors="replace").strip()
        if process.returncode and err:
            yield {"type": "error", "message": err.splitlines()[-1][:300]}
    except FileNotFoundError as exc:
        raise AgentError("找不到 claude 命令") from exc
    finally:
        if process and process.poll() is None:
            process.terminate()
        _run_lock.release()
