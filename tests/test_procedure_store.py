import json
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from server import procedure_store


class StoreProcedureTests(unittest.TestCase):
    """同名过程来自不同库源时要分开存，不能把正式库的条目改成测试库的来源。"""

    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        self.root = Path(self.folder.name)
        self.addCleanup(self.folder.cleanup)

    def test_same_name_from_two_sources_keeps_both_entries(self):
        with patch.object(procedure_store, "library_root", return_value=self.root):
            procedure_store.store_procedure("jiban", "jiban-mes-prod", "Demo", "CREATE PROCEDURE dbo.Demo AS SELECT 1")
            procedure_store.store_procedure("jiban", "jiban-mes-test", "Demo", "CREATE PROCEDURE dbo.Demo AS SELECT 2")

            index = procedure_store.load_index("jiban")["procedures"]

        self.assertEqual(index["Demo"]["source"], "jiban-mes-prod")
        self.assertEqual(index["Demo"]["file"], "Demo.sql")
        self.assertEqual(index["Demo__jiban-mes-test"]["source"], "jiban-mes-test")
        self.assertEqual(index["Demo__jiban-mes-test"]["file"], "Demo__jiban-mes-test.sql")
        self.assertTrue((self.root / "jiban" / "_procedures" / "Demo.sql").is_file())
        self.assertTrue((self.root / "jiban" / "_procedures" / "Demo__jiban-mes-test.sql").is_file())

    def test_same_source_replaces_its_own_entry(self):
        with patch.object(procedure_store, "library_root", return_value=self.root):
            procedure_store.store_procedure("jiban", "jiban-mes-prod", "Demo", "CREATE PROCEDURE dbo.Demo AS SELECT 1")
            procedure_store.store_procedure("jiban", "jiban-mes-prod", "Demo", "CREATE PROCEDURE dbo.Demo AS SELECT 2")

            index = procedure_store.load_index("jiban")["procedures"]

        self.assertEqual(sorted(index), ["Demo"])
        self.assertEqual(index["Demo"]["source"], "jiban-mes-prod")


if __name__ == "__main__":
    unittest.main()
