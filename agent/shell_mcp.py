"""Read-only workspace diagnostics exposed over MCP."""

import io
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tokenize
from typing import Literal

from mcp.server.fastmcp import FastMCP


ROOT = Path(__file__).resolve().parents[1]
server = FastMCP("orbit-shell", log_level="WARNING")


def _run(executable: str, arguments: list[str]) -> str:
    environment = {
        key: os.environ[key]
        for key in ("SystemRoot", "WINDIR", "PATH", "TEMP", "TMP")
        if key in os.environ
    }
    environment["LANG"] = "C.UTF-8"
    try:
        result = subprocess.run(
            [executable, *arguments],
            cwd=ROOT,
            env=environment,
            stdin=subprocess.DEVNULL,
            capture_output=True,
            encoding="utf-8",
            errors="replace",
            timeout=10,
            check=False,
        )
    except subprocess.TimeoutExpired as error:
        raise RuntimeError("命令执行超过 10 秒") from error
    if result.returncode:
        raise RuntimeError(f"退出码 {result.returncode}\n{result.stderr.strip()}")
    return result.stdout.strip()


@server.tool()
def bash() -> str:
    """用 Git Bash 查看工作区当前目录。仅执行固定的 pwd。"""
    git = shutil.which("git.exe")
    bash_path = Path(git).parent.parent / "usr/bin/bash.exe" if git else None
    if bash_path is None or not bash_path.is_file():
        raise RuntimeError("找不到 Git Bash")
    return _run(str(bash_path), ["--noprofile", "--norc", "-c", "pwd"])


@server.tool()
def powershell() -> str:
    """查看 Windows PowerShell 版本。"""
    executable = Path(os.environ["SystemRoot"]) / "System32/WindowsPowerShell/v1.0/powershell.exe"
    script = "[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false); $PSVersionTable.PSVersion.ToString()"
    return _run(str(executable), ["-NoProfile", "-NonInteractive", "-Command", script])


@server.tool()
def python() -> str:
    """查看项目 Python 的版本及标准输出、标准错误编码。"""
    script = "import sys; print(sys.version.split()[0], sys.stdout.encoding, sys.stderr.encoding)"
    return _run(sys.executable, ["-I", "-X", "utf8", "-c", script])


@server.tool()
def git(operation: Literal["status", "diff_stat", "diff_check"]) -> str:
    """查看 Git 状态、变更统计或检查变更中的空白错误。"""
    executable = shutil.which("git.exe")
    if not executable:
        raise RuntimeError("找不到 Git")
    commands = {
        "status": ["status", "--short"],
        "diff_stat": ["diff", "--no-ext-diff", "--no-textconv", "--stat", "HEAD"],
        "diff_check": ["diff", "--no-ext-diff", "--no-textconv", "--check", "HEAD"],
    }
    return _run(executable, [
        "--no-pager", "--no-optional-locks",
        "-c", f"safe.directory={ROOT.as_posix()}",
        "-c", "core.fsmonitor=false", *commands[operation],
    ])


@server.tool()
def python_syntax(paths: list[str]) -> str:
    """检查仓库 Python 源文件的语法，最多 20 个文件。"""
    if not 1 <= len(paths) <= 20:
        raise ValueError("请传入 1 到 20 个 Python 文件")
    source_roots = {"agent", "server", "db", "scripts", "tests", "tasks"}
    for item in paths:
        path = (ROOT / item).resolve()
        if not path.is_relative_to(ROOT):
            raise ValueError("源文件须位于工作区内")
        relative = path.relative_to(ROOT)
        if len(relative.parts) < 2 or relative.parts[0] not in source_roots or path.suffix != ".py":
            raise ValueError("只接受项目源码目录内的 .py 文件")
        if not path.is_file():
            raise ValueError(f"找不到文件：{relative.as_posix()}")
        with path.open("rb") as stream:
            data = stream.read(1_000_001)
        if len(data) > 1_000_000:
            raise ValueError(f"文件超过 1 MB：{relative.as_posix()}")
        encoding, _ = tokenize.detect_encoding(io.BytesIO(data).readline)
        compile(data.decode(encoding), relative.as_posix(), "exec", dont_inherit=True)
    return f"{len(paths)} 个 Python 文件语法检查通过"


if __name__ == "__main__":
    server.run(transport="stdio")
