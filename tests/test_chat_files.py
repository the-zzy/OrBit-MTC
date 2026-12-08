import base64
import io
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from fastapi import HTTPException
from openpyxl import Workbook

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

    def test_save_excel_preserves_original_and_extracts_cells(self):
        workbook = Workbook()
        workbook.active.title = "接口字段"
        workbook.active.append(["字段名", None, "必填"])
        workbook.active.append(["资产编号", 7, True])
        workbook.create_sheet("字典").append(["状态", "启用"])
        stream = io.BytesIO()
        workbook.save(stream)
        workbook.close()
        original = stream.getvalue()
        attachment = app.AgentFileInput(name="接口.XLSX", data=base64.b64encode(original).decode("ascii"))
        with tempfile.TemporaryDirectory() as folder, patch.object(app, "AI_CONVERSATIONS", Path(folder)):
            saved, = app.save_chat_files("conv-xlsx-0001", [attachment])
            target = Path(folder) / "conv-xlsx-0001" / "files" / saved["stored"]
            self.assertEqual(target.suffix, ".xlsx")
            self.assertEqual(target.read_bytes(), original)
            self.assertIn('1: ["字段名", null, "必填"]', saved["excerpt"])
            self.assertIn('2: ["资产编号", 7, true]', saved["excerpt"])
            self.assertIn("工作表：字典", saved["excerpt"])

    def test_rejects_invalid_excel_before_saving_attachments(self):
        attachments = [
            app.AgentFileInput(name="说明.txt", text="说明"),
            app.AgentFileInput(name="无效.xlsx", data="dGV4dA=="),
        ]
        with tempfile.TemporaryDirectory() as folder, patch.object(app, "AI_CONVERSATIONS", Path(folder)):
            with self.assertRaises(HTTPException) as caught:
                app.save_chat_files("conv-xlsx-0001", attachments)
            self.assertEqual(caught.exception.status_code, 400)
            self.assertFalse(list(Path(folder).iterdir()))


if __name__ == "__main__":
    unittest.main()
