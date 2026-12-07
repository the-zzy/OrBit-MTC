"""Read-only access to image attachments from the current conversation."""

import json
from pathlib import Path
import re
import sys

from mcp.server.fastmcp import FastMCP
from mcp.server.fastmcp.utilities.types import Image
from mcp.types import ToolAnnotations


ROOT = Path(__file__).resolve().parents[1] / "super-agent" / "conversations"
IMAGE_NAME = re.compile(r"[a-f0-9]{16}\.(?:png|jpg|gif|webp)")
READ_ONLY = ToolAnnotations(readOnlyHint=True, openWorldHint=False)
server = FastMCP("orbit-screenshots", log_level="WARNING")


def attachments():
    prefix = f"/api/agent/conversations/{conversation_id}/images/"
    archive = ROOT / f"{conversation_id}.jsonl"
    if not archive.is_file():
        return
    with archive.open(encoding="utf-8") as records:
        for line in records:
            try:
                turn = json.loads(line)
            except json.JSONDecodeError:
                continue
            if turn.get("mode") != mode or turn.get("source", "") != source:
                continue
            context = "\n".join([
                turn.get("user") or "",
                *(item.get("text") or "" for item in (turn.get("timeline") or [])
                  if item.get("kind") == "text"),
            ])
            for attachment in turn.get("images") or []:
                url = attachment.get("url") or ""
                name = url.removeprefix(prefix)
                if url.startswith(prefix) and IMAGE_NAME.fullmatch(name):
                    yield name, url, turn.get("timestamp", ""), context


@server.tool(annotations=READ_ONLY)
def search_screenshots(keyword: str) -> list[dict[str, str]]:
    """按关键词搜索本对话历史图片附件。匹配文件名和图片所在轮的对话文字。"""
    keyword = keyword.strip().casefold()
    if not keyword:
        raise ValueError("请输入截图搜索关键词")
    matches = []
    for name, url, timestamp, context in attachments():
        if keyword in name.casefold() or keyword in context.casefold():
            matches.append({"name": name, "url": url, "timestamp": timestamp})
    return matches[-12:][::-1]


@server.tool(annotations=READ_ONLY)
def open_screenshot(name: str) -> Image:
    """查看 search_screenshots 返回的图片，以便核对图片中的文字和内容。"""
    if not IMAGE_NAME.fullmatch(name) or not any(item[0] == name for item in attachments()):
        raise ValueError("找不到这张历史截图")
    folder = ROOT / conversation_id / "images"
    target = (folder / name).resolve()
    if target.parent != folder or not target.is_file():
        raise ValueError("截图文件不存在")
    return Image(path=target)


if __name__ == "__main__":
    conversation_id, mode, source = sys.argv[1:]
    if not re.fullmatch(r"[A-Za-z0-9-]{8,64}", conversation_id):
        raise ValueError("无效的对话 ID")
    server.run()
