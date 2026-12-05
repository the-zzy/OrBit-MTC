import tempfile
import unittest
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime
from pathlib import Path
from unittest.mock import patch

from fastapi import HTTPException

from server import app


class FunctionIndexTests(unittest.TestCase):
    def test_bundled_indexes_are_readable(self):
        rows = app.read_function_index()

        self.assertEqual(set(rows), {"jiban", "zongzhuang", "tongxin", "guangyuan-mes", "guangyuan-wms", "shuma"})
        self.assertTrue(all(isinstance(items, list) for items in rows.values()))

    def test_write_only_changes_the_selected_plant(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / "jiban.js").write_text("export default []\n", encoding="utf-8")
            (root / "tongxin.js").write_text('export default [{"c":"KEEP"}]\n', encoding="utf-8")
            with patch.object(app, "FUNCTION_INDEX_DIR", root):
                app.write_function_rows("jiban", [{"c": "NEW"}])

                self.assertEqual(app.read_function_rows("jiban"), [{"c": "NEW"}])
                self.assertEqual(app.read_function_rows("tongxin"), [{"c": "KEEP"}])

    def test_invalid_or_unknown_plant_is_not_found(self):
        with self.assertRaises(HTTPException) as raised:
            app.read_function_rows("../secrets")
        self.assertEqual(raised.exception.status_code, 404)

        with self.assertRaises(HTTPException) as raised:
            app.read_function_rows("unknown")
        self.assertEqual(raised.exception.status_code, 404)

    def test_failed_index_replacement_preserves_old_rows_and_cleans_up(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            index = root / "jiban.js"
            index.write_text('export default [{"c":"OLD"}]\n', encoding="utf-8")
            with patch.object(app, "FUNCTION_INDEX_DIR", root):
                with patch.object(Path, "replace", side_effect=PermissionError):
                    with self.assertRaises(PermissionError):
                        app.write_function_rows("jiban", [{"c": "NEW"}])
                self.assertEqual(app.read_function_rows("jiban"), [{"c": "OLD"}])
                self.assertEqual(list(root.iterdir()), [index])

    def test_concurrent_pulls_preserve_each_plants_checkpoint(self):
        pulled_at = datetime(2026, 1, 1)
        plants = ("jiban", "tongxin", "zongzhuang")
        with tempfile.TemporaryDirectory() as folder:
            with patch.object(app, "FUNCTION_PULL_STATE", Path(folder) / "pulls.json"):
                with ThreadPoolExecutor(max_workers=len(plants)) as executor:
                    for result in executor.map(app.save_function_pull, plants, (pulled_at,) * len(plants)):
                        self.assertIsNone(result)
                for plant in plants:
                    self.assertEqual(app.last_function_pull(plant), pulled_at)

    def test_duplicate_pull_is_rejected_and_can_retry_after_failure(self):
        def fail_refresh(plant):
            with self.assertRaises(HTTPException) as raised:
                app.pull_functions(plant)
            self.assertEqual(raised.exception.status_code, 409)
            raise OSError("refresh failed")

        with patch.object(app, "refresh_function_index", side_effect=fail_refresh):
            with self.assertRaisesRegex(OSError, "refresh failed"):
                app.pull_functions("jiban")
        with patch.object(app, "refresh_function_index", return_value={"ok": True}):
            self.assertEqual(app.pull_functions("jiban"), {"ok": True})

    def test_tagged_transactions_must_resolve_to_an_existing_object(self):
        txn_names, txn_descriptions = app.object_name_lookup(
            [
                {"MESTxnObjectName": "ImportExcelBatch", "MESTxnObjectDesc": "导入数据批量"},
                {"MESTxnObjectName": "DC MoreBarcodeCollect", "MESTxnObjectDesc": "多码合一采集"},
                {"MESTxnObjectName": "DC MoreBarcodeCollect Auto", "MESTxnObjectDesc": "多码合一采集"},
            ],
            "MESTxnObjectName", "MESTxnObjectDesc",
        )
        mobile_names, mobile_descriptions = app.object_name_lookup([], "MobileObjectName", "MobileObjectDesc")
        txn_parameters = app.txn_parameter_lookup([
            {"ParameterName": "[MESTXN:批量导入EXCEL][N]", "ParameterValue": "ImportExcelBatch"},
            {"ParameterName": "[MESTXN:多码合一采集][N]", "ParameterValue": "DC MoreBarcodeCollect"},
            {"ParameterName": "[MESTXN:多码][N]", "ParameterValue": "DC MoreBarcodeCollect"},
            {"ParameterName": "[MESTXN:多码][N]", "ParameterValue": "DC MoreBarcodeCollect Auto"},
        ])

        self.assertEqual(app.tagged_object_name(
            "PluginMESStaticTxn.dll", "[MESTXN:ImportExcelBatch]",
            txn_names, txn_descriptions, mobile_names, mobile_descriptions,
        ), "ImportExcelBatch")
        self.assertEqual(app.tagged_object_name(
            "PluginMESStaticTxn.dll", "[MESTXN:批量导入EXCEL][N]",
            txn_names, txn_descriptions, mobile_names, mobile_descriptions,
        ), "")
        self.assertEqual(app.tagged_object_name(
            "PluginMESStaticTxn.dll", "[MESTXN:批量导入EXCEL][N]",
            txn_names, txn_descriptions, mobile_names, mobile_descriptions, txn_parameters,
        ), "ImportExcelBatch")
        self.assertEqual(app.tagged_object_name(
            "PluginMESStaticTxn.dll", "[MESTXN:多码合一采集][N]",
            txn_names, txn_descriptions, mobile_names, mobile_descriptions, txn_parameters,
        ), "DC MoreBarcodeCollect")
        self.assertEqual(app.tagged_object_name(
            "PluginMESStaticTxn.dll", "[MESTXN:多码][N]",
            txn_names, txn_descriptions, mobile_names, mobile_descriptions, txn_parameters,
        ), "DC MoreBarcodeCollect / DC MoreBarcodeCollect Auto")
        self.assertIsNone(app.tagged_object_name(
            "Plugin Standard.dll", "", txn_names, txn_descriptions, mobile_names, mobile_descriptions,
        ))

    def test_mobile_sysparameter_mapping_expands_all_object_names(self):
        mobile_names, mobile_descriptions = app.object_name_lookup(
            [
                {"MobileObjectName": "MobileReceive", "MobileObjectDesc": "移动收货"},
                {"MobileObjectName": "MobileCheck", "MobileObjectDesc": "移动点检"},
            ],
            "MobileObjectName", "MobileObjectDesc",
        )
        parameters = app.txn_parameter_lookup([
            {"ParameterName": "[MOBILETXN:移动收货][N]", "ParameterValue": "MobileReceive"},
            {"ParameterName": "[MOBILETXN:移动收货][N]", "ParameterValue": "移动点检"},
        ])

        self.assertEqual(app.tagged_object_name(
            "PluginMESMobile.dll", "[MOBILETXN:移动收货][N]",
            {}, {}, mobile_names, mobile_descriptions, parameters,
        ), "MobileReceive / MobileCheck")
        parameters["[mobiletxn:移动收货][n]"].append("MissingObject")
        self.assertEqual(app.tagged_object_name(
            "PluginMESMobile.dll", "[MOBILETXN:移动收货][N]",
            {}, {}, mobile_names, mobile_descriptions, parameters,
        ), "MobileReceive / MobileCheck")

    def test_refresh_includes_plugins_missing_from_the_index(self):
        catalog = [
            {"cmd": "ABNOR", "created": datetime(2024, 11, 18, 18, 33, 17)},
            {"cmd": "NEW1", "created": datetime(2026, 11, 24, 15, 0, 0)},
            {"cmd": "KEEP", "created": datetime(2020, 1, 1, 0, 0, 0)},
        ]
        selected = app.commands_to_refresh(
            catalog, {"KEEP"}, datetime(2026, 11, 24, 14, 43, 42), False,
        )
        self.assertEqual(selected, ["ABNOR", "NEW1"])


if __name__ == "__main__":
    unittest.main()
