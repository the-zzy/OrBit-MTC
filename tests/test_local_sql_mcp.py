import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from agent import local_sql_mcp as local


class LocalSqlTests(unittest.TestCase):
    def test_rejects_other_database_and_outside_file(self):
        with self.assertRaises(ValueError):
            local.run_sql("SELECT 1", "master2")
        with self.assertRaises(ValueError):
            local.read_procedure("../outside.sql")
        with self.assertRaisesRegex(ValueError, "当前仓库内"):
            local.source_file(str(local.ROOT.parent / "library/jiban/_procedures/Example.sql"))

    def test_connection_is_local_and_client_commands_disabled(self):
        with patch.object(local.subprocess, "run", return_value=subprocess.CompletedProcess([], 0, b"ok", b"")) as run:
            self.assertEqual(local.run_sql("SELECT 1"), "ok")
        command = run.call_args.args[0]
        self.assertIn("lpc:.", command)
        self.assertIn("-X1", command)
        self.assertIn("-x", command)

    def test_sqlcmd_diagnostics_keep_utf8_and_windows_codepage_output(self):
        completed = subprocess.CompletedProcess(
            [], 1, "已读取\n".encode("utf-8"), "消息 102，语法错误".encode("gbk"),
        )
        with patch.object(local.locale, "getencoding", return_value="cp936"), patch.object(
            local.subprocess, "run", return_value=completed,
        ):
            with self.assertRaisesRegex(RuntimeError, "已读取\n消息 102，语法错误"):
                local.run_sql("SELECT 1")
            with self.assertRaisesRegex(ValueError, "消息 102，语法错误"):
                local.database_definition("Example")
    def test_repository_definition_parses_without_executing(self):
        name, body, _ = local.read_procedure("library/jiban/_procedures/CustomerSaveData.sql")
        self.assertEqual(name, "CustomerSaveData")
        self.assertIn("CREATE PROCEDURE", body)

    def test_refuses_other_batches(self):
        with self.assertRaises(ValueError):
            local.read_procedure("library/jiban/_procedures/MESTxnObjectScriptDoMethod.sql")

    def test_procedure_violations_stop_before_opening_local_database(self):
        sql = "CREATE PROCEDURE dbo.Example AS SELECT 1"
        with (patch.object(local, "read_procedure", return_value=("Example", sql, sql.encode())),
              patch.object(local, "run_sql") as execute,
              patch.object(local, "database_definition") as read_existing):
            for operation in (local.create_local_procedure, local.update_local_procedure):
                with self.subTest(operation=operation), self.assertRaisesRegex(ValueError, "TRY/CATCH"):
                    operation("test.sql")
            execute.assert_not_called()
            read_existing.assert_not_called()

    def test_add_and_edit_source_in_place(self):
        with tempfile.TemporaryDirectory() as folder, patch.object(local, "ROOT", Path(folder)):
            path = "library/jiban/_procedures/Example.sql"
            file = local.ROOT / path
            file.parent.mkdir(parents=True)
            sql = "-- Existing header\r\nCREATE PROCEDURE dbo.Example AS\r\nSELECT 1;\r\n"
            self.assertFalse(local.add_procedure_source(path, sql)["saved"])
            self.assertFalse(file.exists())
            self.assertTrue(local.add_procedure_source(path, sql, apply=True)["saved"])
            with self.assertRaises(ValueError):
                local.add_procedure_source(path, sql, apply=True)
            preview = local.edit_procedure_source(str(file), "SELECT 1;", "SELECT 2;")
            self.assertIn("-SELECT 1;\n+SELECT 2;", preview["diff"])
            self.assertEqual(file.read_bytes(), sql.encode())
            self.assertTrue(local.edit_procedure_source(path, "SELECT 1;", "SELECT 2;", apply=True)["saved"])
            self.assertEqual(file.read_bytes(), sql.replace("SELECT 1;", "SELECT 2;").encode())
            self.assertEqual(list(file.parent.iterdir()), [file])
            with self.assertRaises(ValueError):
                local.edit_procedure_source(path, "SELECT 1;", "SELECT 3;", apply=True)


if __name__ == "__main__":
    unittest.main()
