import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from fastapi import HTTPException

from server import app


class ChatMarkdownTests(unittest.TestCase):
    def test_decode_accepts_markdown(self):
        name, text = app.decode_chat_markdown("需求说明.md", "# 标题\r\n把装箱校验说清楚")
        self.assertEqual(name, "需求说明.md")
        self.assertEqual(text, "# 标题\n把装箱校验说清楚")

    def test_decode_rejects_other_files(self):
        with self.assertRaises(HTTPException) as caught:
            app.decode_chat_markdown("notes.txt", "hello")
        self.assertEqual(caught.exception.status_code, 400)
        self.assertIn("Markdown", caught.exception.detail)

    def test_decode_rejects_a_path(self):
        with self.assertRaises(HTTPException) as caught:
            app.decode_chat_markdown("../secrets/llm.md", "hello")
        self.assertEqual(caught.exception.status_code, 400)

    def test_save_writes_utf8_markdown(self):
        with tempfile.TemporaryDirectory() as folder:
            with patch.object(app, "AI_CONVERSATIONS", Path(folder)):
                saved = app.save_chat_markdown(
                    "conv-md-0001",
                    [app.AgentMarkdownInput(name="需求.md", text="# 装箱\n说明")],
                )
            target = Path(folder) / "conv-md-0001" / "files" / saved[0]["stored"]
            self.assertTrue(target.is_file())
            self.assertEqual(target.read_text(encoding="utf-8"), "# 装箱\n说明")
            self.assertTrue(saved[0]["path"].endswith(saved[0]["stored"]))


if __name__ == "__main__":
    unittest.main()
