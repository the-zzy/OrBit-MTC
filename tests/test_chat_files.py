import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from fastapi import HTTPException

from server import app


class ChatFileTests(unittest.TestCase):
    def test_decode_accepts_text_file(self):
        name, text = app.decode_chat_file("需求说明.md", "# 标题\r\n把装箱校验说清楚")
        self.assertEqual(name, "需求说明.md")
        self.assertEqual(text, "# 标题\n把装箱校验说清楚")

    def test_decode_accepts_other_text_extensions(self):
        for name in ("需求.sql", "导出.csv", "日志.log", "配置.yaml", "脚本.py"):
            display, _ = app.decode_chat_file(name, "内容")
            self.assertEqual(display, name)

    def test_decode_rejects_binary_like_file(self):
        with self.assertRaises(HTTPException) as caught:
            app.decode_chat_file("安装包.exe", "hello")
        self.assertEqual(caught.exception.status_code, 400)
        self.assertIn("只接受文本文件", caught.exception.detail)

    def test_decode_rejects_a_path(self):
        with self.assertRaises(HTTPException) as caught:
            app.decode_chat_file("../secrets/llm.md", "hello")
        self.assertEqual(caught.exception.status_code, 400)

    def test_save_writes_utf8_and_keeps_extension(self):
        with tempfile.TemporaryDirectory() as folder:
            with patch.object(app, "AI_CONVERSATIONS", Path(folder)):
                saved = app.save_chat_files(
                    "conv-md-0001",
                    [app.AgentFileInput(name="需求.md", text="# 装箱\n说明")],
                )
            target = Path(folder) / "conv-md-0001" / "files" / saved[0]["stored"]
            self.assertTrue(target.is_file())
            self.assertEqual(target.suffix, ".md")
            self.assertEqual(target.read_text(encoding="utf-8"), "# 装箱\n说明")
            self.assertTrue(saved[0]["path"].endswith(saved[0]["stored"]))

    def test_save_keeps_sql_extension(self):
        with tempfile.TemporaryDirectory() as folder:
            with patch.object(app, "AI_CONVERSATIONS", Path(folder)):
                saved = app.save_chat_files(
                    "conv-sql-0001",
                    [app.AgentFileInput(name="查询.sql", text="SELECT 1")],
                )
            target = Path(folder) / "conv-sql-0001" / "files" / saved[0]["stored"]
            self.assertEqual(target.suffix, ".sql")


if __name__ == "__main__":
    unittest.main()
