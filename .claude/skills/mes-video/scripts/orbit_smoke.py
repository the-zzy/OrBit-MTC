"""OrBit 测试客户端的插件导航与预览冒烟测试。"""
from __future__ import annotations

import argparse
import base64
import json
import queue
import re
import subprocess
import sys
import threading
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import orbit_drive as drive
import orbit_flow
from uia_status import _Uia


CASE_NAMES = {
    "PCNF": "移动事务",
    "WKCT": "元对象",
    "PCNQR": "查询元对象",
    "DSSS": "事务对象（工单清尾二手ic）",
}

EXTRA_CASES = ("SITE", "PQPN", "SMTK")

GRID_ROW = r"""
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName UIAutomationClient
$e = [System.Windows.Automation.AutomationElement]
$root = $e::FromHandle([IntPtr]__HWND__)
$name = New-Object System.Windows.Automation.PropertyCondition($e::ControlTypeProperty,[System.Windows.Automation.ControlType]::DataItem)
$items = $root.FindAll([System.Windows.Automation.TreeScope]::Descendants, $name)
$hits = @($items | Where-Object { $_.Current.Name.Trim() -ceq '__KEY__' -and -not $_.Current.IsOffscreen })
if ($hits.Count -ne 1) { exit 2 }
$rect = $hits[0].Current.BoundingRectangle
if ($rect.IsEmpty -or $rect.Width -le 0 -or $rect.Height -le 0) { exit 2 }
$bounds = $root.Current.BoundingRectangle
if ($bounds.IsEmpty -or $bounds.Width -le 0 -or $bounds.Height -le 0) { exit 2 }
@{ x = ($rect.X + $rect.Width / 2 - $bounds.X) / $bounds.Width
   y = ($rect.Y + $rect.Height / 2 - $bounds.Y) / $bounds.Height } | ConvertTo-Json -Compress
"""


def wait_for(observe, timeout=8):
    deadline = time.monotonic() + timeout
    while True:
        result = observe()
        if result or time.monotonic() >= deadline:
            return result
        time.sleep(0.25)


def shows_plugin(title, key):
    return bool(re.search(r"\(" + re.escape(key) + r"(?:\[|[-)])", title, re.IGNORECASE))


def command_text(key):
    return key.ljust(5)


class SmokeFailure(RuntimeError):
    pass


def read_client_status(hwnd):
    strips = [child for child in drive._descendants(hwnd)
              if drive.win32gui.IsWindowVisible(child)
              and drive.win32gui.GetWindowText(child) == "StatusStrip"]
    if len(strips) == 1:
        status = drive.read_status_bar(strips[0])
        if status["ip"] and status["db"]:
            return status
    return drive.read_status_bar(hwnd)


def test_windows():
    for window in drive.find_windows():
        if not window["titleMatched"] or window["minimized"]:
            continue
        status = read_client_status(window["hwnd"])
        env, confidence, _ = drive.map_by_status(status["ip"], status["db"])
        stage = drive.catalog_info(env).get("STAGE")
        yield window, env, confidence, stage


class Client:
    def __init__(self, window, env):
        self.window = window
        self.hwnd = window["hwnd"]
        self.pid = window["pid"]
        self.env = env

    def validate(self):
        if (not drive.win32gui.IsWindow(self.hwnd)
                or drive.win32process.GetWindowThreadProcessId(self.hwnd)[1] != self.pid):
            raise SmokeFailure("已绑定的测试窗口失效")
        status = read_client_status(self.hwnd)
        env, confidence, _ = drive.map_by_status(status["ip"], status["db"])
        if (env != self.env or confidence != "high"
                or drive.catalog_info(env).get("STAGE") != "test"):
            raise SmokeFailure("当前窗口状态栏与绑定的测试环境不符")

    def title(self):
        return drive.win32gui.GetWindowText(self.hwnd)

    def check_popups(self, allowed=None):
        for hwnd, title in drive._proc_windows(self.pid).items():
            if hwnd != self.hwnd and hwnd != allowed and title != "DesktopAlertWindow":
                raise SmokeFailure(f"客户端出现意外窗口「{title}」，当前页面 {self.title()!r}")

    def acknowledge_feedback(self, expected):
        gui = drive.win32gui

        def find_dialog():
            for hwnd in drive._proc_windows(self.pid):
                if hwnd == self.hwnd:
                    continue
                children = drive._descendants(hwnd)
                if any(gui.GetClassName(h) == "Static" and gui.GetWindowText(h) == expected
                       for h in children):
                    buttons = [h for h in children if gui.GetClassName(h) == "Button"
                               and gui.IsWindowEnabled(h) and gui.GetWindowText(h) == "确定"]
                    if len(buttons) == 1:
                        return hwnd, buttons[0]
            return None

        matched = wait_for(find_dialog, timeout=8)
        if matched is None:
            self.check_popups()
            raise SmokeFailure(f"未收到预期反馈「{expected}」")
        hwnd, button = matched
        self.check_popups(allowed=hwnd)
        gui.PostMessage(hwnd, drive.win32con.WM_COMMAND, gui.GetDlgCtrlID(button), button)
        if not wait_for(lambda: hwnd not in drive._proc_windows(self.pid), timeout=4):
            raise SmokeFailure("预期反馈窗口未关闭")
        print(f"[OK] 客户端反馈 {expected}")

    def can_retry(self, title):
        windows = {hwnd: name for hwnd, name in drive._proc_windows(self.pid).items()
                   if name != "DesktopAlertWindow"}
        return drive.win32gui.IsWindowEnabled(self.hwnd) and windows == {self.hwnd: title}

    def reset(self):
        self.validate()
        self.check_popups()
        # 扩展标题里可能有方括号和冒号，不能用解析不到功能命令作为复位成功的依据。
        base_title = r"OrBit Browser[^\[(]*(?:\([^)]*\))?\s*(?:\[[^\]]+\])?"
        before = self.title()
        drive.post_alt_q(self.hwnd)
        def is_reset():
            self.check_popups()
            return re.fullmatch(base_title, self.title(), re.IGNORECASE)
        if wait_for(is_reset):
            return True
        # 页面保持原样且没有额外窗口时，允许重发一次快捷键。
        if self.can_retry(before):
            self.validate()
            drive.post_alt_q(self.hwnd)
            if wait_for(is_reset):
                return True
        raise SmokeFailure(f"Alt+Q 初始化页面失败，当前标题 {self.title()!r}")

    def open_management(self):
        self.validate()
        self.check_popups()
        before = self.title()
        if self._send_management(expand=True):
            return True
        if self.can_retry(before):
            self.validate()
            return self._send_management()
        return False

    def _send_management(self, expand=False):
        self.window["rect"] = list(drive.win32gui.GetWindowRect(self.hwnd))
        box = drive.find_command_box(self.hwnd, self.window["rect"])
        if not box or not box.get("hwnd"):
            return False
        self.window["commandBox"] = box
        if expand:
            dropdown = drive.uia_set_and_expand(box["hwnd"], command_text("PLUG"))
            if (not dropdown.get("ok") or dropdown["names"].count("PLUG") != 1
                    or not drive._dropdown_window(self.pid)):
                return False
            drive._post_key(box["hwnd"], drive.win32con.VK_RETURN)
            return wait_for(self.management_ready, timeout=25)
        # 复位后命令框有时还保留 PLUG，清空可让再次输入触发 TextChanged。
        drive.uia_set_value(box["hwnd"], "")
        result = drive.bg_search(self.window, command_text("PLUG"),
                                 expect=("PLUG", "插件管理"), wait=25)
        return result["ok"] and self.management_ready()

    def management_ready(self):
        self.check_popups()
        return self.on_management()

    def on_management(self):
        page = drive.parse_title(self.title())
        return page["pageName"] == "插件管理" or page["command"].upper() == "PLUG"

    def search(self, key):
        self.validate()
        self.check_popups()
        if not self.on_management():
            raise SmokeFailure("当前页面已离开插件管理")
        return drive._do_filter(self.window, command_text(key), verify=True) == 0

    def find_exact_result(self, key):
        # 搜索可以命中其他列。只在当前页面的网格中选精确命令行。
        self.check_popups()
        if not self.on_management() or not re.fullmatch("[A-Z0-9]{1,5}", key):
            raise SmokeFailure("页面或插件命令已变化")
        grids = [w for w in drive._descendants(self.hwnd)
                 if drive.win32gui.GetWindowText(w) == "ultraGrid1"]
        if len(grids) != 1:
            raise SmokeFailure(f"需要唯一可见的 PLUG 网格，当前找到 {len(grids)} 个")
        grid = grids[0]
        script = GRID_ROW.replace("__HWND__", str(grid)).replace("__KEY__", key)
        encoded = base64.b64encode(script.encode("utf-16-le")).decode("ascii")
        try:
            result = subprocess.run(
                ["powershell", "-NoProfile", "-EncodedCommand", encoded],
                capture_output=True, timeout=12,
                creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
            )
        except subprocess.TimeoutExpired as error:
            raise SmokeFailure("PLUG 精确定位超时") from error
        if result.returncode == 2:
            return False
        if result.returncode:
            raise SmokeFailure("无法读取 PLUG 网格中的精确命令行")
        point = json.loads(result.stdout.decode("utf-8-sig"))
        left, top, right, bottom = drive.win32gui.GetWindowRect(grid)
        self.check_popups()
        if (not self.on_management() or not drive.win32gui.IsWindowVisible(grid)
                or right <= left or bottom <= top
                or not (0 <= point["x"] < 1 and 0 <= point["y"] < 1)):
            raise SmokeFailure("命令行坐标超出当前 PLUG 网格")
        pos = left + int(point["x"] * (right - left)), top + int(point["y"] * (bottom - top))
        drive._post_click(grid, *drive.win32gui.ScreenToClient(grid, pos))
        time.sleep(0.35)
        return True

    def preview(self):
        self.validate()
        self.check_popups()
        if not self.on_management():
            raise SmokeFailure("当前页面已离开插件管理")
        before = drive._proc_windows(self.pid)
        if "插件预览" in before.values():
            raise SmokeFailure("已有插件预览窗口，请先关闭")
        if drive._do_click(self.window, "插件预览"):
            return None

        def opened():
            return next((hwnd for hwnd, title in drive._proc_windows(self.pid).items()
                         if hwnd not in before and title.strip() == "插件预览"), None)

        return wait_for(opened)

    def confirm_preview(self, hwnd, key):
        self.validate()
        self.check_popups(allowed=hwnd)
        if drive._proc_windows(self.pid).get(hwnd) != "插件预览":
            return False
        items = _Uia(hwnd).find_all()
        names = {item["name"].strip() for item in items}
        if "启动预览插件" not in names or key not in names:
            raise SmokeFailure("预览弹窗未显示预期的插件命令")
        buttons = [
            child for child in drive._descendants(hwnd)
            if drive.win32gui.IsWindowEnabled(child)
            and drive.win32gui.GetWindowText(child).strip() == "执行"
        ]
        if len(buttons) != 1:
            raise SmokeFailure("插件预览弹窗中未找到唯一可用的确认按钮")
        button = buttons[0]
        drive._post_click(button, *drive._center_of(button))
        def loaded():
            self.check_popups(allowed=hwnd)
            return hwnd not in drive._proc_windows(self.pid) and shows_plugin(self.title(), key)

        return wait_for(loaded, timeout=45)


def run_case(client, key, from_management=False):
    prepare = (("Alt+Q 初始化页面", client.reset), ("进入 PLUG 插件管理", client.open_management))
    if from_management:
        client.validate()
        if not client.management_ready():
            raise SmokeFailure("续跑要求当前已在 PLUG 插件管理且无阻塞窗口")
        prepare = ()
    for label, action in (*prepare,
        ("提交精确搜索", lambda: client.search(key)),
        ("选中唯一精确匹配的插件行", lambda: wait_for(lambda: client.find_exact_result(key))),
    ):
        if not action():
            raise SmokeFailure(f"{key}：{label}失败")
        print(f"[OK] {key} {label}")
    modal = client.preview()
    if not modal:
        raise SmokeFailure(f"{key}：未打开插件预览弹窗")
    print(f"[OK] {key} 打开插件预览")
    if not client.confirm_preview(modal, key):
        raise SmokeFailure(f"{key}：执行后未观察到目标插件页面")
    print(f"[OK] {key} 已进入目标插件页面")


def check_workcenter_contents(items):
    names_by_type = {}
    for item in items:
        name = item["name"].strip()
        if name:
            names_by_type.setdefault(item["type"], set()).add(name)
    for label, control_type, expected in (
        ("列表列", 50035, {"线体", "工作中心", "部门", "运行状态", "工厂"}),
        ("详情字段", 50020, {"线体", "部门", "班次", "线别节拍", "计划产量"}),
        ("明细页签", 50019, {"工作中心_机台", "机台站位", "产线工位", "产线每日计划"}),
    ):
        missing = expected - names_by_type.get(control_type, set())
        if missing:
            raise SmokeFailure(f"WKCT 缺少{label}：{'、'.join(sorted(missing))}")
        print(f"[OK] WKCT {label}齐全")
    rows = sum(item["type"] == 50029 and bool(item["name"].strip()) for item in items)
    if rows == 0:
        raise SmokeFailure("WKCT 工作中心列表没有读到记录")
    print(f"[OK] WKCT 工作中心列表读取到 {rows} 条数据项")


def run_workcenter_read(client):
    client.validate()
    if not client.can_retry(client.title()):
        raise SmokeFailure("测试窗口有阻塞弹窗或页面正在切换")
    if not shows_plugin(client.title(), "WKCT"):
        run_case(client, "WKCT")
    client.validate()
    pages = [hwnd for hwnd in drive._descendants(client.hwnd)
             if drive.win32gui.GetWindowText(hwnd) == "WKCT"]
    if len(pages) != 1:
        raise SmokeFailure(f"需要唯一可见的 WKCT 页面，当前找到 {len(pages)} 个")
    # 只采集 WKCT 页面；PLUG 页仍可能挂在主窗口下。
    items = _Uia(pages[0]).find_all()
    if not shows_plugin(client.title(), "WKCT") or not drive.win32gui.IsWindowVisible(pages[0]):
        raise SmokeFailure("采集期间 WKCT 页面已切换")
    check_workcenter_contents(items)


def flow_page(client, key, *, verify_environment=True):
    if verify_environment:
        client.validate()
    client.check_popups()
    if not shows_plugin(client.title(), key):
        raise SmokeFailure(f"当前页面不是 {key}")
    pages = [hwnd for hwnd in drive._descendants(client.hwnd)
             if drive.win32gui.IsWindowVisible(hwnd)
             and drive.win32gui.GetWindowText(hwnd) == key]
    if len(pages) != 1:
        raise SmokeFailure(f"需要唯一可见的 {key} 页面，当前找到 {len(pages)} 个")
    return pages[0]


def flow_payload(client, key, action, selector=None, value=None, *, page=None, mobile_tab=None):
    if page is None:
        page = flow_page(client, key)
    payload = dict(hwnd=page, pid=client.pid, title=key,
                   action=action, selector=selector, value=value)
    if mobile_tab is not None:
        payload["mobileTab"] = mobile_tab
    below = (selector or {}).get("below")
    if action == "toolstrip" or below:
        gui = drive.win32gui
        visible = [child for child in drive._descendants(page) if gui.IsWindowVisible(child)]
        if action == "toolstrip":
            payload["toolbarHandles"] = [h for h in visible if gui.GetWindowText(h) == "toolStrip2"]
        elif below:
            labels = [h for h in visible if gui.GetWindowText(h) == below
                      and ".STATIC." in gui.GetClassName(h)]
            if len(labels) == 1:
                left, _, _, bottom = gui.GetWindowRect(labels[0])
                fields = []
                for hwnd in visible:
                    x, y, right, lower = gui.GetWindowRect(hwnd)
                    if abs(x - left) <= 4 and abs(y - bottom) <= 4 and right > x and lower > y:
                        fields.append(hwnd)
                if fields:
                    payload.update(labelHandle=labels[0], fieldHandles=fields)
    return base64.b64encode(json.dumps(payload).encode("utf-8")).decode("ascii")


def flow_uia(client, key, action, selector=None, value=None):
    encoded = flow_payload(client, key, action, selector, value)
    try:
        result = subprocess.run(
            ["powershell", "-NoProfile", "-NonInteractive", "-File",
             str(Path(__file__).with_name("orbit_flow_uia.ps1")), "-Payload", encoded],
            capture_output=True, encoding="utf-8-sig", errors="replace", timeout=20,
            creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
        )
    except subprocess.TimeoutExpired as error:
        raise SmokeFailure("控件操作超时，请先核对当前页面状态") from error
    if result.returncode:
        raise SmokeFailure(result.stderr.strip() or "UIA 操作失败")
    return result.stdout


class FlowSession:
    def __init__(self, client, key, mobile_tab=None):
        self.client = client
        self.key = key
        self.mobile_tab = mobile_tab

    def __enter__(self):
        self.page = flow_page(self.client, self.key)
        self.process = subprocess.Popen(
            ["powershell", "-NoProfile", "-NonInteractive", "-File",
             str(Path(__file__).with_name("orbit_flow_uia.ps1")), "-Session"],
            stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
            encoding="utf-8", errors="replace",
            creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
        )
        self.replies = queue.Queue()
        self.reader = threading.Thread(target=self.read_replies, daemon=True)
        self.reader.start()
        return self

    def read_replies(self):
        for line in self.process.stdout:
            self.replies.put(line)
        self.replies.put(None)

    def __exit__(self, *_):
        if self.process.poll() is None:
            self.process.kill()
        self.process.wait()
        self.reader.join()
        try:
            self.process.stdin.close()
        except BrokenPipeError:
            pass
        self.process.stdout.close()

    def call(self, client, key, action, selector=None, value=None):
        self.check_page()
        payload = flow_payload(client, key, action, selector, value, page=self.page,
                               mobile_tab=self.mobile_tab)
        try:
            self.process.stdin.write(payload + "\n")
            self.process.stdin.flush()
            line = self.replies.get(timeout=20)
        except queue.Empty as error:
            raise SmokeFailure("控件操作超时，请先核对当前页面状态") from error
        except BrokenPipeError as error:
            raise SmokeFailure("UIA 进程已退出") from error
        if line is None:
            raise SmokeFailure("UIA 进程已退出")
        try:
            reply = json.loads(line)
        except ValueError as error:
            raise SmokeFailure(line.strip()) from error
        if not reply["ok"]:
            raise SmokeFailure(reply["error"])
        return reply["output"]

    def check_page(self):
        if flow_page(self.client, self.key, verify_environment=False) != self.page:
            raise SmokeFailure("用例执行期间插件页面已重开")


def flow_handlers(client, key, session=None, *, mobile=False):
    def dispatch(action, selector, value=None):
        if session is not None:
            return session.call(client, key, action, selector, value)
        if value is None:
            return flow_uia(client, key, action, selector)
        return flow_uia(client, key, action, selector, value)

    def write_input(selector, value):
        if not mobile or selector.get("type") != "ControlType.Pane":
            dispatch("value", selector, value)
            return
        handle = int(dispatch("native-edit", selector))
        if not drive._set_input_text(handle, value) or drive._input_text(handle) != value:
            raise SmokeFailure("输入值回读不一致")

    def click_mobile(selector, _):
        if selector.get("type") != "ControlType.Pane":
            dispatch("invoke", selector)
            return
        handle = int(dispatch("native-button", selector))
        drive._post_click(handle, *drive._center_of(handle))

    def click_object(selector, _):
        if "feedback" in selector:
            handle = int(dispatch("native-query-button", selector))
            drive._post_click(handle, *drive._center_of(handle))
            client.acknowledge_feedback(selector["feedback"])
        else:
            dispatch("toolstrip" if "slot" in selector else "invoke", selector)

    handlers = {
        "元对象按钮": ("操作", lambda value: value == "点击", click_object),
        "输入框": ("参数值", lambda value: isinstance(value, str), write_input),
        "日期": ("参数值", orbit_flow.is_query_date,
                lambda selector, value: dispatch("date", selector, value)),
        "值列表": ("参数值", lambda value: isinstance(value, str) and bool(value.strip()),
                lambda selector, value: dispatch("select", selector, value)),
        "布尔": ("参数值", lambda value: isinstance(value, bool),
               lambda selector, value: dispatch("toggle", selector, value)),
        "保存后校验": ("参数值", lambda value: isinstance(value, str),
                    lambda selector, value: dispatch("assert-saved", selector, value)),
        "查询结果": ("参数值", lambda value: value == "读取",
                   lambda selector, value: print(dispatch("query-results", selector).strip())),
    }
    if mobile:
        del handlers["元对象按钮"]
        handlers["事务按钮"] = ("操作", lambda value: value == "点击", click_mobile)
        handlers["回读"] = ("参数值", lambda value: isinstance(value, str),
                          lambda selector, value: dispatch("assert-value", selector, value))
    return handlers


def main(argv=None, *, plugin=None, description=None, default_controls=None, default_env=None,
         control_map=None, smoke_steps=None, parameter_keys=None, mobile=False, mobile_tab=None,
         query=False, require_date_range=False):
    parser = argparse.ArgumentParser(description=description or __doc__)
    if plugin is None:
        parser.add_argument("case", nargs="?")
    else:
        parser.set_defaults(case=plugin)
    parser.add_argument("--env", default=default_env, help="指定 db/catalog 中的测试环境")
    parser.add_argument("--from-plug", action="store_true", help="当前已在 PLUG，直接运行单个插件")
    inputs = parser.add_mutually_exclusive_group(required=plugin is not None)
    if require_date_range:
        parser.set_defaults(steps=None, steps_file=None, controls=None)
    else:
        inputs.add_argument("--steps", help="有序 JSON 字符串")
        inputs.add_argument("--steps-file", type=Path, help="UTF-8 用例 JSON 文件")
        parser.add_argument("--controls", type=Path, help="首次接入时建立的控件映射 JSON")
    inputs.add_argument("--inspect-controls", action="store_true", help="输出页面的 UIA 控件定位信息")
    if smoke_steps is not None:
        inputs.add_argument("--smoke", action="store_true", help="运行此功能内置的表单验证用例")
        fields = orbit_flow.parameter_fields(smoke_steps)
        keys = list(parameter_keys.values()) if parameter_keys is not None else fields
        inputs.add_argument("--params", help="运行内置流程所需的业务参数 JSON，字段为 " + "、".join(keys))
        inputs.add_argument("--params-file", type=Path, help="UTF-8 业务参数 JSON 文件")
    args = parser.parse_args(argv)
    use_smoke = getattr(args, "smoke", False)
    params = getattr(args, "params", None)
    params_file = getattr(args, "params_file", None)
    use_params = params is not None or params_file is not None
    run_flow = args.steps is not None or args.steps_file is not None or use_smoke or use_params
    controls_path = args.controls or (default_controls if control_map is None else None)
    if run_flow or args.inspect_controls:
        if not re.fullmatch("[A-Z0-9]{1,5}", args.case or ""):
            parser.error("JSON 测试和控件采集需要单个插件命令")
    elif args.case not in (None, *CASE_NAMES, *EXTRA_CASES, "all", "WKCT-read"):
        parser.error("未知冒烟用例")
    if (run_flow and controls_path is None and control_map is None
            or not run_flow and args.controls is not None):
        parser.error("JSON 测试需要同时提供 --controls 和步骤")
    if args.from_plug and not (run_flow or args.inspect_controls
                              or args.case in (*CASE_NAMES, *EXTRA_CASES)):
        parser.error("--from-plug 只适用于单个插件")
    if use_params:
        try:
            text = params_file.read_text(encoding="utf-8-sig") if params_file else params
            parameter_steps = orbit_flow.bind_parameters(
                smoke_steps, json.loads(text), parameter_keys, query=query)
            if require_date_range:
                orbit_flow.require_date_bounds(parameter_steps)
        except (OSError, ValueError) as error:
            parser.error(str(error))
    drive._dpi_aware()
    windows = list(test_windows())
    if args.case is None:
        for window, env, confidence, stage in windows:
            print(f"hwnd={window['hwnd']} pid={window['pid']} "
                  f"env={env or 'unknown'} stage={stage or 'unknown'} confidence={confidence}")
        return 0 if windows else 1
    candidates = [(window, env) for window, env, confidence, stage in windows
                  if stage == "test" and confidence == "high" and (not args.env or env == args.env)]
    if len(candidates) != 1:
        print(f"[FAIL] 需要唯一可核验的测试窗口，当前匹配 {len(candidates)} 个")
        return 1
    try:
        client = Client(*candidates[0])
        if run_flow or args.inspect_controls:
            key = args.case
            if run_flow:
                session = FlowSession(client, key, mobile_tab)
                if use_params:
                    steps = parameter_steps
                elif use_smoke:
                    steps = smoke_steps
                    if require_date_range:
                        orbit_flow.require_date_bounds(steps)
                else:
                    source = (args.steps_file.read_text(encoding="utf-8-sig")
                              if args.steps_file else args.steps)
                    steps = json.loads(source)
                controls = (orbit_flow.read_map(controls_path) if controls_path
                            else orbit_flow.parse_map(control_map))
                plan = orbit_flow.prepare(steps, controls,
                                          flow_handlers(client, key, session, mobile=mobile))
            if args.from_plug or not shows_plugin(client.title(), key):
                run_case(client, key, from_management=args.from_plug)
            if args.inspect_controls and mobile_tab is None:
                print(flow_uia(client, key, "inspect"), end="")
            else:
                if args.inspect_controls:
                    session = FlowSession(client, key, mobile_tab)
                with session:
                    if mobile_tab is not None:
                        session.call(client, key, "open-tab")
                    if args.inspect_controls:
                        print(session.call(client, key, "inspect"))
                    else:
                        if query:
                            blank_dates = [step["参数名称"] for step in steps
                                           if step.get("参数类型") == "日期" and step["参数值"] == ""]
                            if any(json.loads(session.call(client, key, "read", controls["日期", name]))
                                   for name in blank_dates):
                                run_case(client, key)
                                session.page = flow_page(client, key)
                        orbit_flow.run(plan, before=lambda: None, after=session.check_page)
                    client.validate()
        elif args.case == "WKCT-read":
            run_workcenter_read(client)
        else:
            for key in CASE_NAMES if args.case == "all" else (args.case,):
                run_case(client, key, from_management=args.from_plug)
    except (RuntimeError, ValueError, OSError) as error:
        print(f"[FAIL] {error}")
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
