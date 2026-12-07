"""Submit local SQL paths and return the workbench review verdict to the calling agent."""

import json
import re
import sys
import time
from urllib.error import HTTPError
from urllib.parse import urlencode
from urllib.request import ProxyHandler, Request, build_opener

from mcp.server.fastmcp import FastMCP

server = FastMCP("orbit-deployment", log_level="WARNING")


def request_review(*, payload: dict | None = None, job_id: str = "") -> dict:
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
        raise ValueError(json.load(error).get("detail", "审查接口请求失败")) from None


@server.tool()
def get_sql_review_result(job_id: str) -> dict:
    """读取当前对话提交的 SQL 审查结论。审查仍在进行时最多等待 12 秒，之后可用同一编号继续查询。"""
    if not re.fullmatch(r"[a-f0-9]{32}", job_id):
        raise ValueError("提交编号不合法")
    deadline = time.monotonic() + 12
    while True:
        result = request_review(job_id=job_id)
        if result.get("review") or time.monotonic() >= deadline:
            return result
        time.sleep(1)


@server.tool()
def submit_sql_review(
    source: str, paths: list[str], expected_result: str, procedures: list[str],
    deploy: bool = False, evidence: list[str] | None = None,
) -> dict:
    """提交本地 SQL 路径供后台审查，无需上传文件。paths 按执行顺序排列，procedures 列出修复的过程，未改过程则传 []。
    仅审查时保持 deploy=false。仅在用户明确要求自动发布时传 deploy=true，并提供本地测试、旧定义和回滚证据路径。
    返回 review.status 和 review.summary。仍在排队或审查时，用 id 调用 get_sql_review_result 直至取得结论。
    """
    record = request_review(payload={
        "source": source, "paths": paths, "expected_result": expected_result,
        "procedures": procedures, "deploy": deploy, "evidence": evidence or [],
    })
    try:
        return get_sql_review_result(record["id"])
    except (OSError, ValueError):
        # Submission succeeded. Preserve the ID so a result lookup can be retried.
        return {key: record[key] for key in ("id", "source", "model", "status")}


if __name__ == "__main__":
    server.run(transport="stdio")
