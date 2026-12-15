"""Submit local SQL paths and return the workbench deployment result to the calling agent."""

import json
import re
import sys
import time
from urllib.error import HTTPError
from urllib.parse import urlencode
from urllib.request import ProxyHandler, Request, build_opener

from mcp.server.fastmcp import FastMCP

server = FastMCP("orbit-deployment", log_level="WARNING")


def request_deploy(*, payload: dict | None = None, job_id: str = "") -> dict:
    port, token = sys.argv[1:]
    query = "?" + urlencode({"job_id": job_id}) if job_id else ""
    request = Request(
        f"http://127.0.0.1:{int(port)}/api/deployment/agent-submit{query}",
        data=json.dumps(payload).encode("utf-8") if payload is not None else None,
        headers={"Content-Type": "application/json", "X-Deployment-Token": token},
    )
    try:
        with build_opener(ProxyHandler({})).open(request, timeout=5) as response:
            return json.load(response)
    except HTTPError as error:
        raise ValueError(json.load(error).get("detail", "部署接口请求失败")) from None


@server.tool()
def get_publish_result(job_id: str) -> dict:
    """读取当前对话的 SQL 发布结果。发布仍在进行时最多等待 12 秒，之后可用同一编号继续查询。"""
    if not re.fullmatch(r"[a-f0-9]{32}", job_id):
        raise ValueError("提交编号不合法")
    deadline = time.monotonic() + 12
    while True:
        result = request_deploy(job_id=job_id)
        if result.get("status") in ("released", "blocked", "unconfirmed") or time.monotonic() >= deadline:
            return result
        time.sleep(1)


@server.tool()
def publish_sql(
    source: str, paths: list[str], expected_result: str, procedures: list[str],
    evidence: list[str] | None = None,
) -> dict:
    """把本地 SQL 按顺序发布到用户指定的正式或测试环境，无需上传文件。

    参数约定：
    - source：完整的已配置环境名，例如 jiban-mes-test 或 jiban-mes-prod。
      先核对环境和功能，再提交 SQL。
    - paths：按执行顺序排列的 .sql 路径，相对仓库根、位于 tasks/ 下，至少 1 个；回滚脚本放 evidence，不要放进 paths。
    - expected_result：逐文件写预期影响行数和行为。
    - procedures：本次修改的存储过程名；没改存储过程就传 []。
    - evidence：回滚、旧定义或测试记录路径（.sql/.md/.txt/.json）。执行文件含 ALTER 或 CREATE OR ALTER PROCEDURE 时，须附同名过程恢复原定义的回滚 SQL。

    调用后直接写入目标库。只有用户明确要求在目标库执行时才调用。
    返回 id 和 status；仍在执行时，用 id 调用 get_publish_result 直至取得最终状态。
    """
    record = request_deploy(payload={
        "source": source, "paths": paths, "expected_result": expected_result,
        "procedures": procedures, "evidence": evidence or [],
    })
    try:
        return get_publish_result(record["id"])
    except (OSError, ValueError):
        # Submission succeeded. Preserve the ID so a result lookup can be retried.
        return {key: record[key] for key in ("id", "source", "status")}


if __name__ == "__main__":
    server.run(transport="stdio")
