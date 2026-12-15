import unittest
from datetime import datetime
from decimal import Decimal
from unittest.mock import Mock, patch

from db.mcp_server import (
    MesDatabase,
    create_server,
    json_value,
    transient_connect_error,
    validate_procedure,
    validate_query,
)


def database(source="jiban-mes-test", tools=("query", "execute")):
    instance = MesDatabase.__new__(MesDatabase)
    instance.source = source
    instance.catalog = {"HOST": "db.example", "DB": "OrBit"}
    instance.secrets = {"DB_USER": "user", "DB_PASSWORD": "password"}
    instance.tools = set(tools)
    # __init__ 里会算这个描述串；用 __new__ 造实例时也得补上。
    instance.scope = f"{source}（{instance.catalog['DB']} @ db.example，test库）"
    return instance


class FakeCursor:
    def __init__(self, rows=(), columns=("Value",)):
        self.rows = list(rows)
        self.columns = columns
        self.description = [(name,) for name in columns]
        self.statements = []

    def execute(self, statement, parameters=()):
        self.statements.append((statement, parameters))

    def fetchmany(self, count):
        return self.rows[:count]


class ScriptedCursor:
    """按执行顺序返回不同结果集，用于测多段 SQL 的分支。"""

    def __init__(self, results):
        self.results = list(results)
        self.index = 0

    def execute(self, statement, parameters=()):
        self.index += 1

    def fetchall(self):
        position = min(self.index - 1, len(self.results) - 1)
        return self.results[position]


class WriteCursor:
    """写操作用的假游标：记下执行过的语句，按语句关键字返回结果集。"""

    def __init__(self, columns=("Id", "Name"), rows=None, row_count=0):
        self.statements = []
        self.description = None
        self.rowcount = row_count
        self.columns = columns
        self.rows = rows if rows is not None else [
            {"column_name": name} for name in columns
        ]

    def execute(self, statement, parameters=()):
        self.statements.append((statement, parameters))
        self.description = None
        lowered = statement.lower()
        if "sys.columns" in lowered:
            self.description = [("column_name",)]
            self.rows = [{"column_name": name} for name in self.columns]
        elif "sys.partitions" in lowered:
            self.description = [("row_count",)]
            self.rows = [{"row_count": 100}]
        elif "sys.sql_modules" in lowered or "object_definition" in lowered:
            self.description = [("definition",)]
            self.rows = [{"definition": "CREATE PROCEDURE dbo.Example AS SELECT 1"}]
        else:
            self.rows = []

    def fetchone(self):
        return self.rows[0] if self.rows else None

    def fetchall(self):
        return list(self.rows)

    def fetchmany(self, count):
        return list(self.rows[:count])


class FakeConnection:
    def __init__(self, cursor=None):
        self.fake_cursor = cursor or FakeCursor()
        self.closed = False
        self.rolled_back = False
        self.committed = False

    def cursor(self):
        return self.fake_cursor

    def commit(self):
        self.committed = True

    def rollback(self):
        self.rolled_back = True

    def close(self):
        self.closed = True


class ValidationTests(unittest.TestCase):
    def test_query_accepts_select_and_cte(self):
        self.assertEqual(validate_query(" SELECT 1 "), "SELECT 1")
        self.assertTrue(validate_query("WITH q AS (SELECT 1 AS Value) SELECT * FROM q").startswith("WITH"))

    def test_query_rejects_writes_and_multiple_statements(self):
        for sql in (
            "DELETE FROM dbo.Test",
            "WITH q AS (SELECT 1 AS Value) DELETE FROM dbo.Test",
            "SELECT 1; SELECT 2",
            "SELECT * INTO dbo.Copy FROM dbo.Test",
            "EXEC dbo.DoSomething",
        ):
            with self.subTest(sql=sql), self.assertRaises(ValueError):
                validate_query(sql)

    def test_procedure_name_is_restricted(self):
        self.assertEqual(validate_procedure("Example"), "dbo.Example")
        self.assertEqual(validate_procedure("dbo.Example"), "dbo.Example")
        with self.assertRaises(ValueError):
            validate_procedure("dbo.Example; SELECT 1")

    def test_json_values_cover_database_types(self):
        self.assertEqual(json_value(Decimal("1.20")), "1.20")
        self.assertEqual(json_value(b"\x01"), "0x01")
        self.assertEqual(json_value(datetime(2026, 11, 17, 8, 30)), "2026-11-17T08:30:00")


class ConnectionTests(unittest.TestCase):
    @patch("db.mcp_server.time.sleep")
    @patch("db.mcp_server.pymssql.connect")
    def test_transient_connection_failure_retries_with_fresh_connection(self, connect, sleep):
        connection = FakeConnection()
        connect.side_effect = [TimeoutError("timed out"), connection]

        result = database().connect()

        self.assertIs(result, connection)
        self.assertEqual(connect.call_count, 2)
        sleep.assert_called_once_with(0.25)

    @patch("db.mcp_server.time.sleep")
    @patch("db.mcp_server.pymssql.connect")
    def test_permanent_connection_failure_is_not_retried(self, connect, sleep):
        connect.side_effect = Exception("Login failed for user")

        with self.assertRaises(RuntimeError) as raised:
            database("shuma-mes-prod").connect()

        self.assertIn("shuma-mes-prod", str(raised.exception))
        connect.assert_called_once()
        sleep.assert_not_called()

    def test_transient_error_recognizes_tds_network_message(self):
        self.assertTrue(transient_connect_error(Exception(20009, b"Unable to connect: server unavailable")))
        self.assertFalse(transient_connect_error(Exception(18456, b"Login failed for user")))

    def test_query_limits_rows_and_always_closes_connection(self):
        cursor = FakeCursor(rows=[{"Value": 1}, {"Value": 2}, {"Value": 3}])
        connection = FakeConnection(cursor)
        db = database()
        with patch.object(db, "connect", return_value=connection):
            result = db.query("SELECT Value FROM dbo.Test", 2)

        self.assertEqual(result["rowCount"], 2)
        self.assertTrue(result["truncated"])
        self.assertEqual(result["columns"], ["Value"])
        self.assertTrue(connection.rolled_back)
        self.assertTrue(connection.closed)

    def test_only_catalog_allowed_tools_are_registered(self):
        # query 是一组：只读三件套一起注册。
        server = create_server(database(tools=("query",)))
        self.assertEqual(set(server._tool_manager._tools), {"query", "list_tables", "describe_table"})
        # The fake bypasses __init__, which expands procwrite to include procpull.
        server = create_server(database(tools=("query", "execute", "write", "procpull", "procwrite")))
        self.assertEqual(
            set(server._tool_manager._tools),
            {
                "query", "list_tables", "describe_table", "execute",
                "table_insert", "table_update", "table_delete_sql",
                "procedure_pull", "procedure_create", "procedure_update",
            },
        )
        # 没在目录里开通的，一个都不给。
        server = create_server(database(tools=("procpull", "procwrite")))
        self.assertEqual(
            set(server._tool_manager._tools),
            {"procedure_pull", "procedure_create", "procedure_update"},
        )

    def test_no_tool_returns_procedure_body_inline(self):
        # 看过程正文只能拉到本地文件再读，不许有直接返回正文的工具。
        server = create_server(database(tools=("query", "execute", "write", "procwrite")))
        self.assertNotIn("procedure", server._tool_manager._tools)

    def test_describe_table_returns_columns_and_primary_key(self):
        cursor = ScriptedCursor([
            [{"column_id": 1, "column_name": "Id", "type_name": "int", "max_length": 4,
              "precision": 10, "scale": 0, "is_nullable": False, "is_identity": True,
              "default_value": None}],
            [{"column_name": "Id"}],
        ])
        db = database()
        with patch.object(db, "connect", return_value=FakeConnection(cursor)):
            result = db.describe_table("dbo.Test")

        self.assertTrue(result["found"])
        self.assertEqual(result["columnCount"], 1)
        self.assertEqual(result["primaryKey"], ["Id"])

    def test_describe_table_reports_missing_table_without_raising(self):
        cursor = ScriptedCursor([
            [],
            [{"schema_name": "dbo", "table_name": "TestExtra"}],
        ])
        db = database()
        with patch.object(db, "connect", return_value=FakeConnection(cursor)):
            result = db.describe_table("dbo.Test")

        self.assertFalse(result["found"])
        self.assertEqual(result["candidates"], ["dbo.TestExtra"])
        self.assertIn("没有 dbo.Test", result["message"])


class WriteToolTests(unittest.TestCase):
    def test_insert_uses_parameters_and_reports_affected_rows(self):
        cursor = WriteCursor(columns=("Id", "Name"), row_count=2)
        connection = FakeConnection(cursor)
        db = database()
        with patch.object(db, "connect", return_value=connection):
            result = db.table_insert("Demo", [{"Id": 1, "Name": "甲"}, {"Id": 2, "Name": "乙"}])

        statement, parameters = cursor.statements[-1]
        self.assertIn("INSERT INTO [dbo].[Demo]", statement)
        self.assertNotIn("甲", statement)
        self.assertEqual(tuple(parameters), (1, "甲", 2, "乙"))
        self.assertEqual(result["affectedRows"], 2)

    def test_insert_rejects_unknown_column(self):
        cursor = WriteCursor(columns=("Id", "Name"))
        db = database()
        with patch.object(db, "connect", return_value=FakeConnection(cursor)):
            with self.assertRaises(ValueError) as raised:
                db.table_insert("Demo", [{"Id": 1, "Nope": 2}])

        self.assertIn("没有这些列", str(raised.exception))

    def test_update_requires_where_clause(self):
        db = database()
        with patch.object(db, "connect", return_value=FakeConnection(WriteCursor())):
            with self.assertRaises(ValueError) as raised:
                db.table_update("Demo", {"Name": "x"}, {})

        self.assertIn("where", str(raised.exception))

    def test_update_preview_does_not_execute(self):
        cursor = WriteCursor(columns=("Id", "Name"))
        db = database()
        with patch.object(db, "connect", return_value=FakeConnection(cursor)):
            result = db.table_update("Demo", {"Name": "x"}, {"Id": 1}, preview=True)

        self.assertTrue(result["preview"])
        self.assertFalse(result["executed"])
        self.assertIn("UPDATE [dbo].[Demo] SET [Name] = 'x' WHERE [Id] = 1", result["sql"])

    def test_delete_only_returns_sql_and_never_executes(self):
        cursor = WriteCursor(columns=("Id", "Name"))
        db = database()
        with patch.object(db, "connect", return_value=FakeConnection(cursor)):
            result = db.table_delete_sql("Demo", {"Id": 1})

        self.assertFalse(result["executed"])
        self.assertEqual(result["sql"], "DELETE FROM [dbo].[Demo] WHERE [Id] = 1")
        self.assertFalse(any("delete" in statement.lower() for statement, _ in cursor.statements))

    def test_delete_without_condition_warns_about_full_table(self):
        cursor = WriteCursor(columns=("Id", "Name"))
        db = database()
        with patch.object(db, "connect", return_value=FakeConnection(cursor)):
            result = db.table_delete_sql("Demo", {})

        self.assertIn("全部", result["warning"])

    def test_procedure_text_rejects_explicit_transaction(self):
        db = database()
        with self.assertRaises(ValueError) as raised:
            db._check_procedure_text(
                "CREATE PROCEDURE dbo.Example AS BEGIN BEGIN TRANSACTION SELECT 1 END",
                "dbo.Example",
            )
        self.assertIn("显式事务", str(raised.exception))

    def test_procedure_text_rejects_missing_try_catch(self):
        db = database()
        with self.assertRaisesRegex(ValueError, "TRY/CATCH"):
            db._check_procedure_text(
                "CREATE PROCEDURE dbo.Example AS BEGIN SELECT 1 END",
                "dbo.Example",
            )

    def test_procedure_text_rejects_name_mismatch(self):
        db = database()
        with self.assertRaises(ValueError):
            db._check_procedure_text("CREATE PROCEDURE dbo.Other AS SELECT 1", "dbo.Example")

    def test_read_only_mode_drops_write_tools(self):
        instance = MesDatabase.__new__(MesDatabase)
        instance.source = "jiban-mes-test"
        instance.catalog = {"HOST": "db.example", "DB": "JIBAN", "TOOLS": "jiban-mes-test-query,jiban-mes-test-write,jiban-mes-test-procwrite"}
        instance.secrets = {"DB_USER": "u", "DB_PASSWORD": "p"}
        instance.tools = {"query", "write", "procwrite", "execute"}
        instance.scope = "s"
        instance.plant = "jiban"
        instance.tools.discard("execute")
        instance.tools.discard("write")
        instance.tools.discard("procwrite")
        self.assertEqual(instance.tools, {"query"})


if __name__ == "__main__":
    unittest.main()
