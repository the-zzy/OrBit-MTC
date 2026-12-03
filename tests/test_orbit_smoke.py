import importlib.util
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import Mock, call, patch


SCRIPT = (Path(__file__).resolve().parents[1]
          / ".claude/skills/mes-video/scripts/orbit_smoke.py")
SPEC = importlib.util.spec_from_file_location("orbit_smoke", SCRIPT)
smoke = importlib.util.module_from_spec(SPEC)
with patch.object(sys, "path", sys.path.copy()):
    with patch.dict(sys.modules, {"orbit_drive": Mock(), "uia_status": Mock()}):
        SPEC.loader.exec_module(smoke)


class OrbitSmokeTests(unittest.TestCase):
    def test_mobile_runner_pins_the_selected_pc_object_tab(self):
        generator_spec = importlib.util.spec_from_file_location(
            "generate_object_runner", SCRIPT.with_name("generate_object_runner.py"))
        generator = importlib.util.module_from_spec(generator_spec)
        with patch.dict(sys.modules, {"orbit_flow": smoke.orbit_flow}):
            generator_spec.loader.exec_module(generator)
        source = SCRIPT.parents[4] / "library/jiban/CKDYN/object.json"
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / "runner.py"
            with self.assertRaisesRegex(ValueError, "--mobile-object"):
                generator.generate(source, output)
            self.assertFalse(output.exists())
            generator.generate(source, output, mobile_object="MBO10000017T")
            code = output.read_text(encoding="utf-8")
            self.assertIn("plugin='CKDYN'", code)
            self.assertIn("mobile=True, mobile_tab='CKD 装箱（越南）'", code)
            compile(code, str(output), "exec")

    def test_mobile_flow_dispatches_transaction_and_checks_value_in_order(self):
        client, session = Mock(), Mock()
        steps = [
            {"参数类型": "输入框", "参数名称": "工单", "参数值": ""},
            {"按钮类型": "事务按钮", "按钮名称": "核对", "操作": "点击"},
            {"参数类型": "回读", "参数名称": "反馈", "参数值": "请先输入工单号!"},
        ]
        controls = smoke.orbit_flow.parse_map({
            "输入框": {"工单": {"id": "order"}},
            "事务按钮": {"核对": {"id": "verify"}},
            "回读": {"反馈": {"id": "message"}},
        })
        bound = smoke.orbit_flow.bind_parameters(steps, {"工单": "MO123"})
        plan = smoke.orbit_flow.prepare(
            bound, controls, smoke.flow_handlers(client, "SMTK", session, mobile=True))
        smoke.orbit_flow.run(plan, Mock(), Mock(), Mock())
        self.assertEqual(session.call.call_args_list, [
            call(client, "SMTK", "value", {"id": "order"}, "MO123"),
            call(client, "SMTK", "invoke", {"id": "verify"}, None),
            call(client, "SMTK", "assert-value", {"id": "message"}, "请先输入工单号!"),
        ])

    def test_enterprise_map_dispatches_toolbar_actions_and_field_anchors(self):
        examples = SCRIPT.parent.parent / "examples"
        controls = smoke.orbit_flow.read_map(examples / "ente_runner.controls.json")
        steps = smoke.json.loads(
            (examples / "enterprise-steps.json").read_text(encoding="utf-8-sig"))
        client = Mock()
        with patch.object(smoke, "flow_uia") as uia:
            plan = smoke.orbit_flow.prepare(steps, controls, smoke.flow_handlers(client, "ENTE"))
            smoke.orbit_flow.run(plan, Mock(), Mock(), Mock())
        self.assertEqual(uia.call_args_list, [
            call(client, "ENTE", "toolstrip", {"slot": 1, "count": 9}),
            call(client, "ENTE", "value", {"type": "ControlType.Edit", "below": "企业名称"},
                 steps[1]["参数值"]),
            call(client, "ENTE", "value", {"type": "ControlType.Edit", "below": "企业描述"},
                 steps[2]["参数值"]),
            call(client, "ENTE", "toolstrip", {"slot": 4, "count": 9}),
        ])

    def test_json_flow_preserves_step_order_and_supports_registered_types(self):
        client = Mock()
        handlers = smoke.flow_handlers(client, "ENTE")
        select = Mock()
        handlers["下拉框"] = ("参数值", lambda value: isinstance(value, str), select)
        controls = {
            ("元对象按钮", "新增"): {"name": "新增"},
            ("输入框", "企业描述"): {"id": "description"},
            ("下拉框", "企业类型"): {"id": "kind"},
        }
        steps = [
            {"按钮类型": "元对象按钮", "按钮名称": "新增", "操作": "点击"},
            {"参数类型": "下拉框", "参数名称": "企业类型", "参数值": "制造"},
            {"参数类型": "输入框", "参数名称": "企业描述", "参数值": ""},
        ]
        actions = Mock()
        actions.attach_mock(select, "select")
        with patch.object(smoke, "flow_uia", actions.uia):
            plan = smoke.orbit_flow.prepare(steps, controls, handlers)
            smoke.orbit_flow.run(plan, actions.before, actions.after, Mock())
        self.assertEqual(actions.mock_calls, [
            call.before(), call.uia(client, "ENTE", "invoke", {"name": "新增"}), call.after(),
            call.before(), call.select({"id": "kind"}, "制造"), call.after(),
            call.before(), call.uia(client, "ENTE", "value", {"id": "description"}, ""), call.after(),
        ])

    def test_pdrd_parameters_preserve_the_generated_workflow(self):
        examples = SCRIPT.parent.parent / "examples"
        template = smoke.json.loads((examples / "pdrd-steps.json").read_text(encoding="utf-8"))
        keys = {"采集项名称": "itemName", "备注": "remarks"}
        values = {"remarks": "New remark", "itemName": "New item"}
        steps = smoke.orbit_flow.bind_parameters(template, values, keys)
        self.assertEqual([step.get("按钮名称") or step["参数名称"] for step in steps],
                         ["新增", "采集项名称", "备注", "取消"])
        self.assertEqual([steps[1]["参数值"], steps[2]["参数值"]], ["New item", "New remark"])
        self.assertNotEqual(template[1]["参数值"], steps[1]["参数值"])
        with self.assertRaisesRegex(ValueError, "缺少参数 itemName"):
            smoke.orbit_flow.bind_parameters(template, {"remarks": "New remark"}, keys)

    def test_query_parameters_can_use_only_dates_or_only_work_order(self):
        steps = [
            {"参数类型": "日期", "参数名称": "开始日期", "参数值": ""},
            {"参数类型": "日期", "参数名称": "结束日期", "参数值": ""},
            {"参数类型": "输入框", "参数名称": "工单号", "参数值": ""},
        ]
        keys = {"开始日期": "startDate", "结束日期": "endDate", "工单号": "workOrderNumber"}
        for values, expected in [
            ({"startDate": "2026-12-01", "endDate": "2026-12-03"}, ["2026-12-01", "2026-12-03", ""]),
            ({"workOrderNumber": "001011265916"}, ["", "", "001011265916"]),
        ]:
            bound = smoke.orbit_flow.bind_parameters(steps, values, keys, query=True)
            self.assertEqual([step["参数值"] for step in bound], expected)
        for invalid in ({}, {"startDate": "2026-12-01"},
                        {"startDate": "2026-12-03", "endDate": "2026-12-01"}):
            with self.assertRaises(ValueError):
                smoke.orbit_flow.bind_parameters(steps, invalid, keys, query=True)

    def test_site_parameters_reject_values_of_the_wrong_json_type(self):
        handlers = smoke.flow_handlers(Mock(), "SITE")
        controls = {("值列表", "工厂"): {"below": "工厂"},
                    ("布尔", "是否激活"): {"below": "是否激活"}}
        for (kind, name), invalid in zip(controls, ((5050, "", " "), ("false", 0, None))):
            for value in invalid:
                with self.subTest(kind=kind, value=value), self.assertRaises(ValueError):
                    smoke.orbit_flow.prepare(
                        [{"参数类型": kind, "参数名称": name, "参数值": value}],
                        controls, handlers)

    def test_json_flow_rejects_invalid_later_step_before_any_execution(self):
        execute = Mock()
        handlers = {"元对象按钮": ("操作", lambda value: value == "点击", execute)}
        controls = {("元对象按钮", "新增"): {"name": "新增"}}
        step = {"按钮类型": "元对象按钮", "按钮名称": "新增", "操作": "点击"}
        with self.assertRaisesRegex(ValueError, "第 2 步"):
            smoke.orbit_flow.prepare([step, dict(step, 操作="双击")], controls, handlers)
        execute.assert_not_called()

    def test_json_flow_stops_at_failed_step(self):
        execute = Mock(side_effect=RuntimeError("输入值回读不一致"))
        next_step = Mock()
        after = Mock()
        with self.assertRaisesRegex(RuntimeError, "第 1 步「企业描述」失败"):
            smoke.orbit_flow.run([("企业描述", execute, {}, ""), ("保存", next_step, {}, "点击")],
                                 Mock(), after, Mock())
        next_step.assert_not_called()
        after.assert_not_called()

    def test_workcenter_requires_loaded_rows_as_well_as_fields(self):
        names = {
            50035: ("线体", "工作中心", "部门", "运行状态", "工厂"),
            50020: ("线体", "部门", "班次", "线别节拍", "计划产量"),
            50019: ("工作中心_机台", "机台站位", "产线工位", "产线每日计划"),
        }
        items = [{"type": kind, "name": name} for kind, values in names.items()
                 for name in values]
        with self.assertRaisesRegex(smoke.SmokeFailure, "没有读到记录"):
            smoke.check_workcenter_contents(items)
        smoke.check_workcenter_contents([*items, {"type": 50029, "name": "Test row"}])

    def test_commands_are_padded_to_five_characters(self):
        self.assertEqual(smoke.command_text("DSSS"), "DSSS ")
        self.assertEqual(smoke.command_text("PCNQR"), "PCNQR")

    def test_target_page_title_must_have_an_exact_command(self):
        self.assertTrue(smoke.shows_plugin("OrBit Browser (PCNF[MOBILETXN:首件]-PCNF)", "PCNF"))
        self.assertTrue(smoke.shows_plugin("OrBit Browser (PCNF-首件)", "PCNF"))
        self.assertFalse(smoke.shows_plugin("OrBit Browser (PCNF2-首件)", "PCNF"))
        self.assertFalse(smoke.shows_plugin("OrBit Browser (PLUG-插件管理)", "PCNF"))

    def test_all_four_plugin_codes_use_the_same_flow(self):
        for code in smoke.CASE_NAMES:
            with self.subTest(code=code):
                client = Mock()
                client.preview.return_value = 42
                smoke.run_case(client, code)
                self.assertEqual(client.method_calls, [
                    call.reset(), call.open_management(), call.search(code),
                    call.find_exact_result(code), call.preview(), call.confirm_preview(42, code),
                ])

    def test_reset_failure_stops_navigation(self):
        client = Mock()
        client.reset.return_value = False
        with self.assertRaises(smoke.SmokeFailure):
            smoke.run_case(client, "PCNF")
        client.open_management.assert_not_called()

    def test_no_exact_match_stops_before_preview(self):
        client = Mock()
        client.find_exact_result.return_value = False
        with patch.object(smoke, "wait_for", side_effect=lambda observe: observe()):
            with self.assertRaises(smoke.SmokeFailure):
                smoke.run_case(client, "PCNF")
        client.preview.assert_not_called()

    def test_navigation_retries_only_with_an_unchanged_main_window(self):
        for windows, expected_calls in (({1: "OrBit Browser"}, 2),
                                        ({1: "OrBit Browser", 2: "DesktopAlertWindow"}, 2),
                                        ({1: "OrBit Browser", 2: "错误"}, 1)):
            with self.subTest(windows=windows):
                client = smoke.Client({"hwnd": 1, "pid": 2}, "test")
                baseline = {1: "OrBit Browser"}
                with patch.object(client, "validate"), \
                        patch.object(client, "title", return_value="OrBit Browser"), \
                        patch.object(client, "_send_management", side_effect=[False, True]) as send, \
                        patch.object(smoke.drive, "_proc_windows", side_effect=[baseline, windows]):
                    self.assertEqual(client.open_management(), expected_calls == 2)
                    self.assertEqual(send.call_count, expected_calls)

    def test_blocking_modal_prevents_navigation(self):
        client = smoke.Client({"hwnd": 1, "pid": 2}, "test")
        with patch.object(client, "validate"), \
                patch.object(client, "_send_management") as send, \
                patch.object(smoke.drive, "_proc_windows",
                             return_value={1: "OrBit Browser", 2: "OrBit-Browser 发生异常"}):
            with self.assertRaisesRegex(smoke.SmokeFailure, "OrBit-Browser 发生异常"):
                client.open_management()
            send.assert_not_called()

    def test_grid_click_requires_point_inside_current_grid(self):
        client = smoke.Client({"hwnd": 1, "pid": 2}, "test")
        gui = smoke.drive.win32gui
        response = Mock(returncode=0, stdout=b'{"x":1.19,"y":0.56}')
        with patch.object(client, "on_management", return_value=True), \
                patch.object(client, "check_popups"), \
                patch.object(smoke.drive, "_descendants", return_value=[3]), \
                patch.object(smoke.drive, "_post_click") as click, \
                patch.object(gui, "GetWindowText", return_value="ultraGrid1"), \
                patch.object(gui, "GetWindowRect", return_value=(0, 0, 600, 500)), \
                patch.object(smoke.subprocess, "run", return_value=response):
            with self.assertRaisesRegex(smoke.SmokeFailure, "超出"):
                client.find_exact_result("SITE")
            click.assert_not_called()
