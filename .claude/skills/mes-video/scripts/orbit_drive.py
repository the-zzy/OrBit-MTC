# -*- coding: utf-8 -*-
"""OrBit 客户端驱动：识别环境 + 按固定位置操作控件。

为什么不用缓存句柄：客户端每次重开 hwnd 全变、控件树可能重构，但**界面布局固定**。
所以定位 = 窗口标题正则 + 相对窗口的固定位置，每次重新枚举。

子命令
    env              识别环境：窗口 / 进程 / 模式 / 当前页 / 服务端 / 对应 catalog 库
    find             只定位不操作，打印窗口和命令搜索框的坐标（dry-run）
    search TEXT      在左上角命令搜索框输入 TEXT 并回车（默认 dry-run，加 --apply 才真动）
    filter TEXT      在页面列表左下角的查找框输入 TEXT 并回车
    click TEXT       按控件文字点击按钮（如「插件预览」）
    preview TEXT     查找框过滤 TEXT → 点「插件预览」，并报告弹出的窗口
    open TEXT        一条命令：不在插件管理页就先开 PLUG → 过滤 TEXT → 插件预览

所有操作默认**后台**：纯窗口消息（WM_CHAR / WM_KEYDOWN / WM_LBUTTON*），
不置前、不移动真实鼠标、不抢焦点，前台窗口保持不变。
`--foreground` 才走「置前 + UIA + 真实鼠标」，会切屏，仅作备用。

边界：不连 MES 库、不改配置、不碰凭据。

示例
    .venv/Scripts/python.exe -I .claude/skills/mes-video/scripts/orbit_drive.py env
    .venv/Scripts/python.exe -I .claude/skills/mes-video/scripts/orbit_drive.py find
    .venv/Scripts/python.exe -I .claude/skills/mes-video/scripts/orbit_drive.py search PLUG --apply
    .venv/Scripts/python.exe -I .claude/skills/mes-video/scripts/orbit_drive.py preview ABKS --apply
    .venv/Scripts/python.exe -I .claude/skills/mes-video/scripts/orbit_drive.py open MSOTD --apply
"""
from __future__ import annotations

import argparse
import ctypes
import json
import os
import re
import subprocess
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
try:
    from uia_status import read_status_bar  # noqa: E402
except Exception:  # noqa: BLE001
    def read_status_bar(hwnd, max_elements=8000):  # 降级：读不到就当没有
        return {"text": "", "ip": "", "db": ""}

try:
    sys.stdout.reconfigure(encoding="utf-8")
    sys.stderr.reconfigure(encoding="utf-8")
except Exception:  # noqa: BLE001
    pass

import win32api  # noqa: E402
import win32con  # noqa: E402
import win32gui  # noqa: E402
import win32process  # noqa: E402

WINDOW_RE = r"OrBit Browser"
# 主判据：进程名（小写）。标题正则只做加分/兜底，改名或本地化都不影响识别。
PROC_NAMES = {"browser.exe", "browserpro.exe"}
# 命令搜索框在窗口里的相对位置（实测固定）：left, top, width, height 占窗口的比例
CMDBOX_REL = (8 / 1456, 127 / 868, 139 / 1456, 24 / 868)


# ---------------------------------------------------------------- DPI
def _dpi_aware() -> None:
    """驱动必须 DPI-aware：否则 GetWindowRect 返逻辑坐标、SetCursorPos 收物理坐标，
    200% 缩放下点击会整体错位到窗口外。抓帧那边单独用 unaware 线程。"""
    try:
        if ctypes.windll.user32.SetProcessDpiAwarenessContext(ctypes.c_void_p(-4)):  # PER_MONITOR_AWARE_V2
            return
    except Exception:  # noqa: BLE001
        pass
    try:
        ctypes.windll.shcore.SetProcessDpiAwareness(2)  # PER_MONITOR
    except Exception:  # noqa: BLE001
        pass


# ---------------------------------------------------------------- 窗口
def _proc_name(exe: str) -> str:
    return exe.replace("/", "\\").rsplit("\\", 1)[-1].lower() if exe else ""


def find_windows(pattern: str = WINDOW_RE) -> list:
    """枚举 OrBit 客户端顶层窗口 → [{hwnd,title,rect,pid,exe,procName,titleMatched}]。

    判据：**进程名**属于 PROC_NAMES 即认（硬）。进程路径读不到时退回标题正则。
    标题正则只用于标记 titleMatched 与排序加分，不再是准入门槛。
    """
    rx = re.compile(pattern, re.I)
    hits: list = []

    def cb(hwnd, _):
        if not win32gui.IsWindowVisible(hwnd):
            return True
        title = win32gui.GetWindowText(hwnd)
        pid = win32process.GetWindowThreadProcessId(hwnd)[1]
        exe = _exe_of(pid)
        proc = _proc_name(exe)
        if proc:
            if proc not in PROC_NAMES:
                return True
        elif not rx.search(title):
            return True
        rect = win32gui.GetWindowRect(hwnd)
        hits.append({"hwnd": int(hwnd), "title": title,
                     "rect": list(rect), "pid": int(pid), "exe": exe,
                     "procName": proc, "titleMatched": bool(rx.search(title)),
                     # 标题里的 (XXX-页名) = 已进某个功能页，是真正要驱动的那个
                     "hasPage": bool(re.search(r"\([A-Za-z0-9]+-[^)]+\)", title)),
                     "minimized": bool(win32gui.IsIconic(hwnd))})
        return True

    try:
        win32gui.EnumWindows(cb, 0)
    except Exception:  # noqa: BLE001
        return []
    fg = 0
    try:
        fg = int(win32gui.GetAncestor(win32gui.GetForegroundWindow(), win32con.GA_ROOT))
    except Exception:  # noqa: BLE001
        pass
    # 排序：前台 → 进过功能页 → 非最小化 → 标题命中 → 面积大（主窗口）
    hits.sort(key=lambda x: (1 if x["hwnd"] == fg else 0,
                             1 if x["hasPage"] else 0,
                             0 if x["minimized"] else 1,
                             1 if x["titleMatched"] else 0,
                             (x["rect"][2] - x["rect"][0]) * (x["rect"][3] - x["rect"][1])),
              reverse=True)
    for w in hits:
        w["foreground"] = bool(fg and w["hwnd"] == fg)
    return hits


def _exe_of(pid: int) -> str:
    try:
        h = win32api.OpenProcess(win32con.PROCESS_QUERY_INFORMATION | win32con.PROCESS_VM_READ,
                                 False, pid)
        try:
            return win32process.GetModuleFileNameEx(h, 0)
        finally:
            win32api.CloseHandle(h)
    except Exception:  # noqa: BLE001
        return ""


# ---------------------------------------------------------------- 定位命令搜索框
def _rect_rel(hwnd, wr) -> tuple:
    r = win32gui.GetWindowRect(hwnd)
    return (r[0] - wr[0], r[1] - wr[1], r[2] - wr[0], r[3] - wr[1])


def find_command_box(hwnd: int, wr) -> dict | None:
    """在窗口左上角找命令搜索框（工具栏里那个横向下拉框）。

    判据（与控件树重构无关，只看几何）：
      · 落在窗口左上 15% 宽 × 35% 高 的区域内
      · 宽 40..400，高 12..50，宽高比 ≥ 2.2（排除 25×25 的图标按钮）
    取面积最小的那个（combo 内部的编辑区）。
    """
    w = wr[2] - wr[0]
    h = wr[3] - wr[1]
    if w <= 0 or h <= 0:
        return None
    cands: list = []

    def cb(ch, _):
        try:
            cls = win32gui.GetClassName(ch)
            if not (cls.startswith("WindowsForms10") or cls.lower() in
                    ("edit", "combobox", "comboboxex32")):
                return True
            rl, rt, rr, rb = _rect_rel(ch, wr)
            cw, chh = rr - rl, rb - rt
            if cw < 40 or cw > 400 or chh < 12 or chh > 50:
                return True
            if cw / max(chh, 1) < 2.2:
                return True
            if rl < -4 or rt < 0 or rr > w + 4 or rb > h + 4:
                return True
            if rl > 0.15 * w or rt > 0.35 * h:
                return True
            cands.append({"hwnd": int(ch), "rel": [rl, rt, rr, rb],
                          "size": [cw, chh], "area": cw * chh, "class": cls})
        except Exception:  # noqa: BLE001
            pass
        return True

    try:
        win32gui.EnumChildWindows(hwnd, cb, 0)
    except Exception:  # noqa: BLE001
        return None
    if not cands:
        return None
    cands.sort(key=lambda c: c["area"])
    best = cands[0]
    rl, rt, rr, rb = best["rel"]
    best["screenCenter"] = [wr[0] + (rl + rr) // 2, wr[1] + (rt + rb) // 2]
    best["relCenter"] = [(rl + rr) / 2, (rt + rb) / 2]
    best["found"] = "control"
    return best


def fallback_command_box(wr) -> dict:
    """控件找不到时按固定比例算点击点（布局固定，比例是实测的）。"""
    w = wr[2] - wr[0]
    h = wr[3] - wr[1]
    lx = CMDBOX_REL[0] + CMDBOX_REL[2] / 2
    ly = CMDBOX_REL[1] + CMDBOX_REL[3] / 2
    return {"hwnd": 0, "rel": None, "found": "ratio",
            "relCenter": [lx * w, ly * h],
            "screenCenter": [wr[0] + int(lx * w), wr[1] + int(ly * h)]}


# ---------------------------------------------------------------- 页面内控件（每次重枚举）
def _descendants(hwnd: int) -> list:
    """EnumChildWindows 一次性拿全部后代（它本身是递归的）。"""
    out: list = []

    def cb(ch, _):
        try:
            if win32gui.IsWindowVisible(ch):
                out.append(int(ch))
        except Exception:  # noqa: BLE001
            pass
        return True

    try:
        win32gui.EnumChildWindows(hwnd, cb, 0)
    except Exception:  # noqa: BLE001
        return []
    return out


def find_filter_box(hwnd: int, wr) -> dict | None:
    """列表左下角的查找框：列表下方 toolStrip 里的 COMBOBOX（内嵌 Edit）。

    判据只看几何 + 类名，不看句柄：
      · 可见 COMBOBOX，落在窗口下半（rel top ≥ 0.85）、左半边（rel left ≤ 0.6）
      · 宽 60..500，高 15..45
    取面积最小的那个（列表自己的过滤框）。
    """
    w = wr[2] - wr[0]
    h = wr[3] - wr[1]
    if w <= 0 or h <= 0:
        return None
    cands: list = []
    for ch in _descendants(hwnd):
        try:
            if "COMBOBOX" not in win32gui.GetClassName(ch).upper():
                continue
            rl, rt, rr, rb = _rect_rel(ch, wr)
            cw, chh = rr - rl, rb - rt
            if rt < 0.85 * h or rl > 0.6 * w:
                continue
            # 尺寸随 DPI 缩放（实测 175x31 到 280x50 都出现过），范围放宽
            if cw < 60 or cw > 700 or chh < 15 or chh > 80:
                continue
            edit = 0
            for sub in _descendants(ch):
                if win32gui.GetClassName(sub).lower() == "edit":
                    edit = sub
                    break
            cands.append({"hwnd": edit or ch, "combo": ch,
                          "rel": [rl, rt, rr, rb], "area": cw * chh,
                          "screenCenter": [wr[0] + (rl + rr) // 2, wr[1] + (rt + rb) // 2]})
        except Exception:  # noqa: BLE001
            continue
    if not cands:
        return None
    cands.sort(key=lambda c: c["area"])
    best = cands[0]
    best["found"] = "control"
    return best


def find_control_by_text(hwnd: int, wr, text: str) -> dict | None:
    """按控件文字找可点目标（按钮/WinForms 自绘控件）。

    OrBit 的按钮是 WindowsForms10.Window.*，文字就是 GetWindowText。
    精确匹配优先，其次包含匹配；多个候选取面积最小的（最内层）。
    """
    want = str(text).strip()
    if not want:
        return None
    exact: list = []
    partial: list = []
    for ch in _descendants(hwnd):
        try:
            got = win32gui.GetWindowText(ch).strip()
            if not got:
                continue
            if got == want:
                bucket = exact
            elif want in got:
                bucket = partial
            else:
                continue
            rl, rt, rr, rb = _rect_rel(ch, wr)
            cw, chh = rr - rl, rb - rt
            if cw <= 0 or chh <= 0:
                continue
            bucket.append({"hwnd": ch, "text": got, "class": win32gui.GetClassName(ch),
                           "rel": [rl, rt, rr, rb], "size": [cw, chh], "area": cw * chh,
                           "screenCenter": [wr[0] + (rl + rr) // 2, wr[1] + (rt + rb) // 2],
                           "found": "text"})
        except Exception:  # noqa: BLE001
            continue
    for bucket in (exact, partial):
        if bucket:
            bucket.sort(key=lambda c: c["area"])
            return bucket[0]
    return None


# ---------------------------------------------------------------- 输入
def _key(vk: int, up: bool = False) -> None:
    win32api.keybd_event(vk, 0, win32con.KEYEVENTF_KEYUP if up else 0, 0)


# ---------------------------------------------------------------- UIA：设值 + 展开
PS_UIA = r"""
[Console]::OutputEncoding=[System.Text.Encoding]::UTF8
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
$AE=[System.Windows.Automation.AutomationElement]
$e=$AE::FromHandle([IntPtr]__EDIT__)
$vp=[System.Windows.Automation.ValuePattern]$e.GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern)
$vp.SetValue('__TEXT__')
$combo=[System.Windows.Automation.TreeWalker]::ControlViewWalker.GetParent($e)
$ec=[System.Windows.Automation.ExpandCollapsePattern]$combo.GetCurrentPattern([System.Windows.Automation.ExpandCollapsePattern]::Pattern)
$ec.Expand()
Start-Sleep -Milliseconds 700
$c2=New-Object System.Windows.Automation.PropertyCondition($AE::ControlTypeProperty,[System.Windows.Automation.ControlType]::ListItem)
$items=$combo.FindAll([System.Windows.Automation.TreeScope]::Descendants,$c2)
$i=0;$hit=-1;$names=@()
foreach($it in $items){ $n=$it.Current.Name.Trim(); $names+=$n; if($n -eq '__TEXT__' -and $hit -lt 0){$hit=$i}; $i++ }
Write-Output ('TOTAL=' + $items.Count)
Write-Output ('HIT=' + $hit)
Write-Output ('NAMES=' + ($names -join '|'))
"""


def uia_set_and_expand(edit_hwnd: int, text: str) -> dict:
    """UIA 设置命令框文本并展开下拉，返回过滤后的列表。

    这是唯一可靠的路径：OrBit 的命令执行依赖下拉里选中项，
    纯键盘输入（尤其装了搜狗）既进不去也展不开。
    """
    if not edit_hwnd:
        return {"ok": False, "error": "没有 EDIT 句柄"}
    safe = str(text).replace("'", "''")
    script = PS_UIA.replace("__EDIT__", str(int(edit_hwnd))).replace("__TEXT__", safe)
    try:
        proc = subprocess.run(
            ["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", script],
            capture_output=True, timeout=60,
            creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
    except Exception as err:  # noqa: BLE001
        return {"ok": False, "error": f"调 PowerShell/UIA 失败：{err}"}
    out = (proc.stdout or b"").decode("utf-8-sig", errors="replace")
    err = (proc.stderr or b"").decode("utf-8", errors="replace")
    total, hit, names = 0, -1, []
    for line in out.splitlines():
        if line.startswith("TOTAL="):
            total = int(line[6:].strip() or 0)
        elif line.startswith("HIT="):
            hit = int(line[4:].strip() or -1)
        elif line.startswith("NAMES="):
            names = [n for n in line[6:].split("|") if n]
    if not total:
        return {"ok": False, "error": f"UIA 没读到下拉项（rc={proc.returncode}）：{err[:300]}"}
    return {"ok": True, "total": total, "hit": hit, "names": names}


PS_SET = r"""
[Console]::OutputEncoding=[System.Text.Encoding]::UTF8
Add-Type -AssemblyName UIAutomationClient
$AE=[System.Windows.Automation.AutomationElement]
$e=$AE::FromHandle([IntPtr]__EDIT__)
$vp=[System.Windows.Automation.ValuePattern]$e.GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern)
$vp.SetValue('__TEXT__')
Write-Output ('VALUE=' + $vp.Current.Value)
"""


def uia_set_value(edit_hwnd: int, text: str) -> dict:
    """只给编辑框设值（不展开下拉），用于列表过滤框。"""
    if not edit_hwnd:
        return {"ok": False, "error": "没有 EDIT 句柄"}
    safe = str(text).replace("'", "''")
    script = PS_SET.replace("__EDIT__", str(int(edit_hwnd))).replace("__TEXT__", safe)
    try:
        proc = subprocess.run(
            ["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", script],
            capture_output=True, timeout=60,
            creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
    except Exception as err:  # noqa: BLE001
        return {"ok": False, "error": f"调 PowerShell/UIA 失败：{err}"}
    out = (proc.stdout or b"").decode("utf-8-sig", errors="replace")
    err = (proc.stderr or b"").decode("utf-8", errors="replace")
    value = ""
    for line in out.splitlines():
        if line.startswith("VALUE="):
            value = line[6:]
    # OrBit 的自动完成会给值补空格，按 strip 后比较
    if value.strip() != str(text).strip():
        return {"ok": False, "error": f"设值未生效（读到 {value!r}）：{err[:300]}"}
    return {"ok": True, "value": value}


def set_edit_text(edit_hwnd: int, text: str) -> dict:
    """给编辑框设值：优先 WM_SETTEXT（native Edit 一定支持，并触发 EN_CHANGE），
    UIA ValuePattern 作为后备（部分 WinForms combo 内嵌 Edit 不支持该模式）。"""
    if not edit_hwnd:
        return {"ok": False, "error": "没有 EDIT 句柄"}
    want = str(text)
    try:
        win32gui.SetWindowText(edit_hwnd, want)
        time.sleep(0.1)
        got = win32gui.GetWindowText(edit_hwnd)
        if got == want:
            return {"ok": True, "value": got, "via": "SetWindowText"}
    except Exception:  # noqa: BLE001
        pass
    return uia_set_value(edit_hwnd, text)


def _dropdown_window(pid: int):
    """找 OrBit 的 combo 下拉窗体（类名带 .808.）。"""
    found: list = []

    def cb(h, _):
        try:
            if not win32gui.IsWindowVisible(h):
                return True
            if win32process.GetWindowThreadProcessId(h)[1] != pid:
                return True
            if ".808." in win32gui.GetClassName(h):
                found.append(h)
        except Exception:  # noqa: BLE001
            pass
        return True

    win32gui.EnumWindows(cb, 0)
    return found[-1] if found else 0


def _click_dropdown_row(pid: int, hit: int, total: int) -> bool:
    """点下拉的第一条数据行。

    注意：UIA 枚举到的是底层全量（几十项），但视觉下拉已按输入过滤，
    第一条数据行就是匹配项。表头约占 55%，数据行中心在 0.78 处（实测）。
    """
    h = _dropdown_window(pid)
    if not h:
        return False
    l, t, r, b = win32gui.GetWindowRect(h)
    y = t + int((b - t) * 0.78)
    x = l + int((r - l) * 0.55)
    _click(x, y)
    time.sleep(0.15)
    _click(x, y)
    return True


def _click(x: int, y: int) -> None:
    win32api.SetCursorPos((int(x), int(y)))
    time.sleep(0.12)
    win32api.mouse_event(win32con.MOUSEEVENTF_LEFTDOWN, 0, 0, 0, 0)
    time.sleep(0.05)
    win32api.mouse_event(win32con.MOUSEEVENTF_LEFTUP, 0, 0, 0, 0)


# ---------------------------------------------------------------- 后台原语（纯消息，不碰前台）
def _post_char(hwnd: int, code: int) -> None:
    """把字符直接投递给控件（绕过输入法和前台焦点）。"""
    win32gui.PostMessage(hwnd, win32con.WM_CHAR, int(code), 1)


def _post_key(hwnd: int, vk: int) -> None:
    win32gui.PostMessage(hwnd, win32con.WM_KEYDOWN, int(vk), 0)
    time.sleep(0.03)
    win32gui.PostMessage(hwnd, win32con.WM_KEYUP, int(vk), 0)


def _vk_lparam(vk: int, up: bool = False, alt: bool = False) -> int:
    """构造键盘消息的 lParam（扫描码 + Alt 上下文位）。"""
    scan = win32api.MapVirtualKey(int(vk), 0)
    lp = 1 | ((scan & 0xFF) << 16)
    if alt:
        lp |= 0x20000000          # context code：Alt 按下
    if up:
        lp |= 0xC0000000          # 前一状态 + 转换位
    return lp


def post_alt_q(hwnd: int) -> None:
    """后台按 Alt+Q（退出全部功能页），不碰前台。

    WinForms 的快捷键会用 GetKeyState 读修饰键，纯 PostMessage 改不了这个状态，
    所以必须先把当前线程的 Alt 置为按下（SetKeyboardState），发完立刻还原，
    否则 Alt 会卡住、后续所有输入都带 Alt。
    """
    our = win32api.GetCurrentThreadId()
    their = win32process.GetWindowThreadProcessId(hwnd)[0]
    try:
        win32process.AttachThreadInput(our, their, True)
    except Exception:  # noqa: BLE001
        pass
    buf = ctypes.create_string_buffer(256)
    buf[win32con.VK_MENU] = b"\x80"
    ctypes.windll.user32.SetKeyboardState(buf)
    try:
        time.sleep(0.2)   # 让 Alt 状态先落定，再发键
        win32gui.PostMessage(hwnd, win32con.WM_SYSKEYDOWN, win32con.VK_MENU,
                             _vk_lparam(win32con.VK_MENU, alt=True))
        time.sleep(0.08)
        win32gui.PostMessage(hwnd, win32con.WM_SYSKEYDOWN, ord("Q"),
                             _vk_lparam(ord("Q"), alt=True))
        time.sleep(0.08)
        win32gui.PostMessage(hwnd, win32con.WM_SYSKEYUP, ord("Q"),
                             _vk_lparam(ord("Q"), up=True, alt=True))
        time.sleep(0.08)
        win32gui.PostMessage(hwnd, win32con.WM_SYSKEYUP, win32con.VK_MENU,
                             _vk_lparam(win32con.VK_MENU, up=True))
        time.sleep(0.8)   # 等客户端把页面关完再还原，否则还原太早会失效
    finally:
        ctypes.windll.user32.SetKeyboardState(ctypes.create_string_buffer(256))
        try:
            win32process.AttachThreadInput(our, their, False)
        except Exception:  # noqa: BLE001
            pass


def _post_click(ctrl: int, x: int, y: int, double: bool = False) -> None:
    """给控件投递鼠标消息（用控件客户区坐标，不需要前台）。"""
    lp = (int(x) & 0xFFFF) | ((int(y) & 0xFFFF) << 16)
    win32gui.PostMessage(ctrl, win32con.WM_MOUSEMOVE, 0, lp)
    for _ in range(2 if double else 1):
        win32gui.PostMessage(ctrl, win32con.WM_LBUTTONDOWN, win32con.MK_LBUTTON, lp)
        time.sleep(0.04)
        win32gui.PostMessage(ctrl, win32con.WM_LBUTTONUP, 0, lp)
        time.sleep(0.08)


def _center_of(hwnd: int) -> tuple:
    l, t, r, b = win32gui.GetWindowRect(hwnd)
    return (r - l) // 2, (b - t) // 2


def bg_type(edit_hwnd: int, text: str, clear: int = 10) -> None:
    """后台往编辑框输入：先退格清空，再逐字符 WM_CHAR。"""
    for _ in range(max(0, clear)):
        _post_char(edit_hwnd, 0x08)
        time.sleep(0.05)
    time.sleep(0.2)
    for ch in str(text):
        _post_char(edit_hwnd, ord(ch))
        time.sleep(0.05)


def bg_command(edit_hwnd: int, pid: int, text: str, wait_dropdown: float = 3.0) -> None:
    """后台在命令框输入命令并回车。

    回车要能执行，得等客户端把下拉展开并选中项——这是客户端的时序，
    不打印也不判断结果，只是等一下就发。
    """
    # 用 UIA 直接设值：不依赖键盘输入状态（Alt 卡住、输入法都会影响 WM_CHAR）
    info = uia_set_value(edit_hwnd, text)
    if not info.get("ok"):
        bg_type(edit_hwnd, text)   # 后备：逐字符 WM_CHAR
    deadline = time.time() + wait_dropdown
    while time.time() < deadline:
        time.sleep(0.05)
        if _dropdown_window(pid):
            break
    _post_key(edit_hwnd, win32con.VK_RETURN)


def _focus(hwnd: int) -> bool:
    """尽量把窗口拿到前台。失败也不放弃（用户可能刚点过它）。"""
    try:
        if win32gui.IsIconic(hwnd):
            win32gui.ShowWindow(hwnd, win32con.SW_RESTORE)
        win32gui.SetForegroundWindow(hwnd)
        return True
    except Exception:  # noqa: BLE001
        pass
    try:
        cur = win32api.GetCurrentThreadId()
        fg = win32gui.GetForegroundWindow()
        fg_tid = win32process.GetWindowThreadProcessId(fg)[0]
        ctypes.windll.user32.AttachThreadInput(fg_tid, cur, True)
        win32gui.SetForegroundWindow(hwnd)
        ctypes.windll.user32.AttachThreadInput(fg_tid, cur, False)
        return True
    except Exception:  # noqa: BLE001
        return False


# ---------------------------------------------------------------- 环境识别
# 判库只有一个标准：客户端状态栏右下角的 `IP(库名)`。
# 登录历史 / WCF URL 只作展示，不参与判定（那是安装目录共享文件，双开会串）。
def _read_text(path: Path) -> str:
    try:
        return path.read_text(encoding="utf-8", errors="replace")
    except Exception:  # noqa: BLE001
        return ""


def server_urls(exe_dir: Path) -> list:
    """客户端记录的服务端地址（登录历史 + 当前链接）。"""
    urls: list = []
    hist = _read_text(exe_dir / "OrBitWCFLinkHistory.txt")
    # 格式：[WCFURL]url[WCFURLHostory];url
    for part in re.split(r"[;\r\n]+", hist):
        m = re.search(r"https?://[^\s\[\];]+", part)
        if m:
            urls.append(m.group(0))
    cur = _read_text(exe_dir / "OrBitWCFUrl.txt").strip()
    if cur.startswith("http"):
        urls.append(cur)
    seen: list = []
    for u in urls:
        if u not in seen:
            seen.append(u)
    return seen


def tcp_remote_ips(pid: int) -> list:
    """进程的 ESTABLISHED 远端 IP（netstat 解析，不依赖 psutil）。"""
    try:
        out = subprocess.run(["netstat", "-ano"], capture_output=True, timeout=20,
                             creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
        text = (out.stdout or b"").decode("gb18030", errors="replace")
    except Exception:  # noqa: BLE001
        return []
    ips: list = []
    for line in text.splitlines():
        parts = line.split()
        if len(parts) < 5 or parts[-1] != str(pid):
            continue
        if "ESTABLISHED" not in line.upper():
            continue
        ip = parts[2].rsplit(":", 1)[0].strip("[]")
        if re.match(r"^\d+\.\d+\.\d+\.\d+$", ip) and ip not in ips:
            ips.append(ip)
    return ips


def catalog_directory() -> Path:
    configured = os.environ.get("ORBIT_MES_CATALOG_DIR")
    if configured:
        return Path(configured).expanduser().resolve()
    for parent in Path(__file__).resolve().parents:
        catalog = parent / "db" / "catalog"
        if catalog.is_dir():
            return catalog
    return Path(__file__).resolve().parents[1] / "catalog"


def catalog_info(env: str) -> dict:
    """读 db/catalog/{env} 的展示字段（不含任何凭据）。"""
    if not env or Path(env).name != env:
        return {}
    path = catalog_directory() / env
    if not path.is_file():
        return {}
    out: dict = {}
    for line in _read_text(path).splitlines():
        if "=" not in line:
            continue
        k, v = line.split("=", 1)
        out[k.strip()] = v.strip().strip("'")
    return {k: out.get(k) for k in ("LABEL", "STAGE", "HOST", "DB") if out.get(k)}


def catalog_index() -> list:
    """db/catalog/ 下所有环境的 {env,LABEL,STAGE,HOST,DB}。"""
    d = catalog_directory()
    out: list = []
    if not d.is_dir():
        return out
    for f in sorted(d.iterdir()):
        if not f.is_file():
            continue
        info = catalog_info(f.name)
        if info:
            info["env"] = f.name
            out.append(info)
    return out


def map_by_status(ip: str, db: str) -> tuple:
    """状态栏的 IP(库名) → (catalog 环境名, 置信度, 依据)。

    状态栏是客户端自己显示的当前连接，比登录历史/URL 可靠得多：
    IP 对上 catalog 的 HOST 为凭据；库名也对上则加一档。
    """
    ip = (ip or "").strip()
    db = (db or "").strip()
    if not ip and not db:
        return "", "low", "状态栏没读到 IP(库名)"
    entries = catalog_index()
    exact = [entry for entry in entries
             if entry.get("HOST") == ip and entry.get("DB", "").casefold() == db.casefold()
             and db]
    if len(exact) == 1:
        env = exact[0]["env"]
        return env, "high", f"状态栏 {ip}({db}) → {env}"
    if len(exact) > 1:
        return "", "low", f"状态栏 {ip}({db}) 匹配了多个环境"
    for e in entries:
        if e.get("HOST") == ip:
            return e["env"], "medium", f"状态栏 {ip}({db}) → {e['env']}（库名未核对上）"
    for e in entries:
        if db and e.get("DB", "").lower() == db.lower():
            return e["env"], "medium", f"状态栏库名 {db} → {e['env']}（IP {ip} 不在 catalog）"
    return "", "low", f"状态栏 {ip}({db}) 在 db/catalog 里没有对应 HOST"


def parse_title(title: str) -> dict:
    """标题 → 模式 / 当前命令 / 当前页名。

    两种格式：
      OrBit Browser+ (X86) [MODELING] (PLUG-插件管理)
      OrBit Browser+ (X86) [MODELING] (PLUG-插件管理) - [元对象建模]
    末尾的 - [页面名] 出现时，它才是当前页。
    """
    out = {"raw": title, "mode": "", "command": "", "pageName": ""}
    m = re.search(r"\[([^\]]+)\]", title)
    if m:
        out["mode"] = m.group(1)
    m = re.search(r"\(([A-Za-z0-9_]+)-([^)]*)\)", title)
    if m:
        out["command"] = m.group(1)
        out["pageName"] = m.group(2)
    m = re.search(r"-\s*\[([^\]]+)\]\s*$", title)
    if m:
        out["pageName"] = m.group(1)
        out["pageMarker"] = m.group(1)
    return out


def build_env() -> dict:
    wins = find_windows()
    ctx = {"ok": False, "windows": [], "active": None, "errors": []}
    if not wins:
        ctx["errors"].append(
            f"没找到 OrBit 客户端窗口（进程名 {'/'.join(sorted(PROC_NAMES))}）")
        return ctx
    win = wins[0]
    # 最小化时窗口 rect 是 -40000 这类，控件全算不出来；
    # SW_SHOWNOACTIVATE 能还原位置又不抢前台（实测前台不变）。
    was_minimized = False
    if win32gui.IsIconic(win["hwnd"]):
        try:
            win32gui.ShowWindow(win["hwnd"], win32con.SW_SHOWNOACTIVATE)
            time.sleep(0.3)
            win["rect"] = list(win32gui.GetWindowRect(win["hwnd"]))
            was_minimized = True
        except Exception:  # noqa: BLE001
            pass
    exe_dir = Path(win["exe"]).parent if win["exe"] else None
    meta = parse_title(win["title"])
    urls = server_urls(exe_dir) if exe_dir else []
    # 判库只有一个标准：状态栏 IP(库名)。读不到就是未识别，不再拿 URL 历史凑。
    status = read_status_bar(win["hwnd"])
    env_name, conf, why = map_by_status(status["ip"], status["db"])
    box = find_command_box(win["hwnd"], win["rect"])
    ctx.update({
        "ok": True,
        "windows": [{"hwnd": w["hwnd"], "title": w["title"], "pid": w["pid"],
                     "procName": w["procName"], "titleMatched": w["titleMatched"]}
                    for w in wins],
        "active": {
            "hwnd": win["hwnd"], "title": win["title"], "rect": win["rect"],
            "pid": win["pid"], "exe": win["exe"],
            "procName": win["procName"], "titleMatched": win["titleMatched"],
            "installDir": str(exe_dir) if exe_dir else "",
            "mode": meta["mode"], "command": meta["command"],
            "pageName": meta["pageName"],
            "serverUrls": urls,
            "statusBar": status,
            "remoteIps": tcp_remote_ips(win["pid"]),
            "catalogEnv": env_name, "catalogLabel": catalog_info(env_name).get("LABEL", ""),
            "catalog": catalog_info(env_name),
            "stage": catalog_info(env_name).get("STAGE", ""),
            "confidence": conf, "confidenceNote": why,
            "restoredFromMinimized": was_minimized,
            "commandBox": box or fallback_command_box(win["rect"]),
        },
    })
    return ctx


# ---------------------------------------------------------------- 子命令
def cmd_env(args) -> int:
    ctx = build_env()
    if args.json:
        print(json.dumps(ctx, ensure_ascii=False, indent=2))
        return 0 if ctx.get("ok") else 1
    if not ctx.get("ok"):
        for e in ctx.get("errors") or []:
            print(f"! {e}")
        return 1
    a = ctx["active"]
    print(f"窗口      {a['title']}  hwnd={a['hwnd']} pid={a['pid']} proc={a.get('procName') or '-'}")
    print(f"安装目录  {a['installDir']}")
    print(f"模式      {a['mode'] or '-'}   当前页 {a['command'] or '-'} / {a['pageName'] or '-'}")
    sb = a.get("statusBar") or {}
    print(f"状态栏    {sb.get('text') or '-'}")
    print(f"登录历史  {', '.join(a['serverUrls'][:3]) or '-'}   （仅展示，不参与判库）")
    print(f"远端 IP   {', '.join(a['remoteIps']) or '-'}")
    print(f"对应库    {a['catalogEnv'] or '未识别'}  {a['catalogLabel']}  "
          f"[{a['confidence']}] {a['confidenceNote']}")
    if a.get("catalog"):
        print(f"库信息    {a['catalog']}")
    box = a.get("commandBox") or {}
    print(f"命令框    {box.get('found')} rel={box.get('rel')} "
          f"screenCenter={box.get('screenCenter')}")
    return 0


def cmd_find(args) -> int:
    ctx = build_env()
    if not ctx.get("ok"):
        for e in ctx.get("errors") or []:
            print(f"! {e}")
        return 1
    a = ctx["active"]
    print(f"窗口 {a['hwnd']} rect={a['rect']}  {a['title']}")
    box = a.get("commandBox") or {}
    print(json.dumps(box, ensure_ascii=False, indent=2))
    return 0


def _title_brief(title: str) -> str:
    """标题的短写法：有命令给 `命令-页名`，只有页名给页名，都没有给模式。"""
    m = parse_title(title)
    if m.get("command"):
        return f"{m['command']}-{m['pageName']}" if m.get("pageName") else m["command"]
    if m.get("pageName"):
        return m["pageName"]
    return m.get("mode") or title


def _match_page(meta: dict, expect: tuple | None) -> bool:
    """标题是否已经落到目标页：命令等于 expect[0] 或页名等于 expect[1]。"""
    if not expect or not any(expect):
        return True
    cmd, page = expect
    if cmd and meta.get("command", "").upper() == str(cmd).upper():
        return True
    if page and meta.get("pageName") == page:
        return True
    return False


def bg_search(a: dict, text: str, wait: float = 10.0,
              expect: tuple | None = None) -> dict:
    """后台在命令框执行命令并等标题落到目标页。返回 {ok,before,after,meta}。"""
    hwnd = a["hwnd"]
    box = a.get("commandBox") or fallback_command_box(a["rect"])
    edit = box.get("hwnd") or 0
    if not edit:
        return {"ok": False, "error": "没找到命令框控件（可用 --foreground）"}
    before = win32gui.GetWindowText(hwnd)
    print(f"[drive] 命令框({box.get('found')}) 后台 文本 {text!r}")
    bg_command(edit, a["pid"], text)
    print(f"[drive] 后台输入 {text!r}，已回车")
    want = expect if expect is not None else (text, "")
    ok = False
    printed = False
    now = before
    deadline = time.time() + wait
    while time.time() < deadline:
        time.sleep(0.25)
        now = win32gui.GetWindowText(hwnd)
        if now == before:
            continue
        if not printed:
            printed = True
            print(f"[drive] 标题变化：{_title_brief(before)} → {_title_brief(now)}")
        # 切页有异步加载，标题可能先闪成别的；只有落到目标页才算成功
        if _match_page(parse_title(now), want):
            ok = True
            break
    if not printed:
        print(f"[drive] 标题没变：{_title_brief(now)}")
    already = _match_page(parse_title(before), want)
    return {"ok": ok or already, "before": before, "after": now,
            "meta": parse_title(now)}


def cmd_search(args) -> int:
    text = args.text
    ctx = build_env()
    if not ctx.get("ok"):
        for e in ctx.get("errors") or []:
            print(f"! {e}")
        return 1
    a = ctx["active"]
    hwnd = a["hwnd"]
    wr = a["rect"]
    box = a.get("commandBox") or fallback_command_box(wr)
    x, y = box["screenCenter"]
    if not args.apply or args.foreground:
        mode = "前台" if args.foreground else "后台"
        print(f"[drive] 窗口 {hwnd} 命令框({box.get('found')}) {mode} 文本 {text!r}")

    if not args.apply:
        print("[drive] dry-run：加 --apply 才真正点击并输入")
        return 0

    before = win32gui.GetWindowText(hwnd)
    edit_hwnd = box.get("hwnd") or 0
    if not args.foreground:
        # 后台：纯消息，不置前、不动真实鼠标
        if not edit_hwnd:
            print("[drive] 没找到命令框控件，后台模式无法输入（可用 --foreground）")
            return 1
        if args.no_enter:
            bg_type(edit_hwnd, text)
            print(f"[drive] 后台已输入 {text!r}（--no-enter，不回车）")
            return 0
        r = bg_search(a, text, expect=(text, ""))
        meta = r.get("meta") or {}
        print(f"[drive] 当前页 {meta.get('command') or '-'} / {meta.get('pageName') or '-'}")
        return 0 if r.get("ok") else 1

    _focus(hwnd)

    # 前台备用：设值 → 展开 → 点命中行（会切屏）
    info = uia_set_and_expand(edit_hwnd, text)
    if not info.get("ok"):
        print(f"[drive] UIA 失败：{info.get('error')}")
        return 1
    print(f"[drive] 下拉 {info['total']} 项，命中 {info['hit']}（{text}）")
    if info["hit"] < 0:
        near = [n for n in info["names"] if n.upper().startswith(text.upper()[:2])][:12]
        print(f"[drive] 列表里没有 {text!r}（当前模式可用命令）：{', '.join(near) or '无'}")
        return 1

    if args.no_enter:
        print("[drive] --no-enter：下拉已展开，不点选")
        return 0

    if not _click_dropdown_row(a["pid"], info["hit"], info["total"]):
        print("[drive] 没找到下拉窗体，改用回车")
        _key(win32con.VK_RETURN)
        _key(win32con.VK_RETURN, up=True)

    # 等标题变化（页面打开），最多 10 秒
    changed = False
    for _ in range(40):
        time.sleep(0.25)
        now = win32gui.GetWindowText(hwnd)
        if now != before:
            changed = True
            print(f"[drive] 标题变化：{before!r} → {now!r}")
            break
    now = win32gui.GetWindowText(hwnd)
    meta = parse_title(now)
    if not changed:
        print(f"[drive] 标题没变：{now!r}")
    print(f"[drive] 当前页 {meta['command'] or '-'} / {meta['pageName'] or '-'}")
    # 已经在该页时输入不会改标题，这种情况算成功（幂等）
    already = parse_title(before).get("command", "").upper() == text.strip().upper()
    if changed or already:
        return 0
    return 1


def _enter() -> None:
    _key(win32con.VK_RETURN)
    time.sleep(0.05)
    _key(win32con.VK_RETURN, up=True)


def _proc_windows(pid: int) -> dict:
    """该进程当前的可见顶层窗口 {hwnd: title}。"""
    out: dict = {}

    def cb(h, _):
        try:
            if win32gui.IsWindowVisible(h) and win32process.GetWindowThreadProcessId(h)[1] == pid:
                t = win32gui.GetWindowText(h)
                if t:
                    out[int(h)] = t
        except Exception:  # noqa: BLE001
            pass
        return True

    win32gui.EnumWindows(cb, 0)
    return out


def _filter_box(a: dict) -> dict | None:
    return find_filter_box(a["hwnd"], a["rect"])


def _text_message(hwnd, message, length, buffer):
    result = ctypes.c_size_t()
    send = ctypes.windll.user32.SendMessageTimeoutW
    send.argtypes = [ctypes.c_void_p, ctypes.c_uint, ctypes.c_size_t, ctypes.c_void_p,
                     ctypes.c_uint, ctypes.c_uint, ctypes.POINTER(ctypes.c_size_t)]
    send.restype = ctypes.c_ssize_t
    if send(hwnd, message, length, ctypes.byref(buffer), 2, 1000, ctypes.byref(result)):
        return result.value
    return None


def _set_input_text(hwnd: int, text: str) -> bool:
    buffer = ctypes.create_unicode_buffer(text)
    return bool(_text_message(hwnd, win32con.WM_SETTEXT, 0, buffer))


def _input_text(hwnd: int) -> str:
    buffer = ctypes.create_unicode_buffer(512)
    if _text_message(hwnd, win32con.WM_GETTEXT, len(buffer), buffer) is None:
        return ""
    return buffer.value


def _do_filter(a: dict, text: str, foreground: bool = False, verify: bool = False) -> int:
    """在左下角查找框输入 text 并回车。"""
    # 刚切页时控件树还没建完，重试几次再放弃
    box = None
    for _ in range(12):
        box = _filter_box(a)
        if box:
            break
        time.sleep(0.3)
    if not box:
        print("[drive] 没找到列表左下角的查找框（COMBOBOX）")
        return 1
    edit = box["hwnd"]
    if not foreground:
        print(f"[drive] 后台输入查找框 {edit} 文本 {text!r}")
        if verify:
            if edit == box["combo"]:
                print("[drive] 无法确认查找框的编辑控件")
                return 1
            win32gui.SendMessage(edit, 0xB1, 0, -1)  # EM_SETSEL：替换整段输入
            bg_type(edit, text, clear=0)
        else:
            bg_type(edit, text)
        time.sleep(0.3)
        if verify:
            actual = _input_text(edit) or _input_text(box["combo"])
            if actual.rstrip() != text.rstrip():
                print(f"[drive] 查找框回读不符，实际 {actual!r}，停止回车")
                return 1
        _post_char(edit, 0x0D)
        time.sleep(0.8)
        print(f"[drive] 查找框已输入 {text!r} 并回车")
        return 0
    x, y = box["screenCenter"]
    print(f"[drive] 查找框 {edit} rel={box['rel']} 点击 ({x},{y}) 文本 {text!r}")
    _focus(a["hwnd"])
    _click(x, y)
    info = set_edit_text(edit, text)
    if not info.get("ok"):
        print(f"[drive] 设值失败：{info.get('error')}")
        return 1
    print(f"[drive] 设值方式 {info.get('via')}")
    _enter()
    time.sleep(0.8)
    print(f"[drive] 查找框已输入 {text!r} 并回车")
    return 0


def _do_click(a: dict, text: str, foreground: bool = False) -> int:
    """按控件文字点击。"""
    hit = find_control_by_text(a["hwnd"], a["rect"], text)
    if not hit:
        print(f"[drive] 没找到文字为 {text!r} 的控件")
        return 1
    if not foreground:
        cx, cy = _center_of(hit["hwnd"])
        print(f"[drive] 后台点击控件 {hit['hwnd']} {hit['text']!r} 客户区({cx},{cy})")
        _post_click(hit["hwnd"], cx, cy)
        return 0
    x, y = hit["screenCenter"]
    print(f"[drive] 控件 {hit['hwnd']} {hit['text']!r} rel={hit['rel']} 点击 ({x},{y})")
    _focus(a["hwnd"])
    _click(x, y)
    return 0


def cmd_filter(args) -> int:
    ctx = build_env()
    if not ctx.get("ok"):
        for e in ctx.get("errors") or []:
            print(f"! {e}")
        return 1
    a = ctx["active"]
    if not args.apply:
        box = _filter_box(a)
        if not box:
            print("[drive] 没找到查找框")
            return 1
        print(f"[drive] dry-run 查找框 {box['hwnd']} rel={box['rel']} "
              f"screenCenter={box['screenCenter']} 文本 {args.text!r}")
        return 0
    return _do_filter(a, args.text, args.foreground)


def cmd_click(args) -> int:
    ctx = build_env()
    if not ctx.get("ok"):
        for e in ctx.get("errors") or []:
            print(f"! {e}")
        return 1
    a = ctx["active"]
    if not args.apply:
        hit = find_control_by_text(a["hwnd"], a["rect"], args.text)
        if not hit:
            print(f"[drive] 没找到文字为 {args.text!r} 的控件")
            return 1
        print(f"[drive] dry-run 控件 {hit['hwnd']} {hit['text']!r} "
              f"rel={hit['rel']} screenCenter={hit['screenCenter']}")
        return 0
    return _do_click(a, args.text, args.foreground)


def _pages_closed(title: str) -> bool:
    """标题里没有命令也没有页名 = 所有功能页都关掉了。"""
    m = parse_title(title)
    return not m.get("command") and not m.get("pageName")


def _on_plugin_page(meta: dict, args) -> bool:
    return (meta.get("pageName") == args.page
            or meta.get("command", "").upper() == args.entry.upper())


def cmd_preview(args) -> int:
    """打开插件管理 → 左下角查找 → 点「插件预览」。

    一条命令走完：不在插件管理页就先执行 PLUG 打开，再过滤并点预览。
    全程后台，不切屏。
    """
    ctx = build_env()
    if not ctx.get("ok"):
        for e in ctx.get("errors") or []:
            print(f"! {e}")
        return 1
    a = ctx["active"]
    meta = parse_title(a.get("title") or "")
    if not args.apply:
        need = "，先打开 " + args.entry if not _on_plugin_page(meta, args) else ""
        filt = f"，过滤 {args.text!r}" if args.text else ""
        print(f"[drive] dry-run 当前页 {_title_brief(a['title'])}，ALT+Q 重置页面"
              f"{need}{filt}，点 {args.button!r}")
        return 0

    # 测试前准备：ALT+Q 重置页面（客户端没开时 build_env 已经报错退出）
    post_alt_q(a["hwnd"])
    closed = False
    for _ in range(24):
        time.sleep(0.25)
        if _pages_closed(win32gui.GetWindowText(a["hwnd"])):
            closed = True
            break
    print(f"[drive] ALT+Q 重置页面{'（已关闭全部功能）' if closed else '（页面未关闭）'}")
    ctx = build_env()
    a = ctx["active"]
    meta = parse_title(a.get("title") or "")

    # 3) 确保在插件管理页（不在就先开）
    if not _on_plugin_page(meta, args):
        r = bg_search(a, args.entry, expect=(args.entry, args.page))
        if not r.get("ok"):
            print(f"[drive] 打不开 {args.entry}，中止")
            return 1
        ctx = build_env()
        a = ctx["active"]

    before = _proc_windows(a["pid"])
    if args.text:
        rc = _do_filter(a, args.text, args.foreground)
        if rc:
            return rc
    rc = _do_click(a, args.button, args.foreground)
    if rc:
        return rc
    # 按钮可能弹独立窗口（插件预览），也可能只改主窗口标题，两种都认
    for _ in range(24):
        time.sleep(0.25)
        now = _proc_windows(a["pid"])
        new = {h: t for h, t in now.items() if h not in before}
        if new:
            for h, t in new.items():
                r = win32gui.GetWindowRect(h)
                print(f"[drive] 弹出窗口 {t!r} hwnd={h} {r[2] - r[0]}x{r[3] - r[1]}")
            return 0
        title = now.get(a["hwnd"], "")
        if title and title != before.get(a["hwnd"]):
            print(f"[drive] 标题变化：{before.get(a['hwnd'])!r} → {title!r}")
            return 0
    print("[drive] 已点击按钮，但没有新窗口/标题变化")
    return 1


# ---------------------------------------------------------------- CLI
def _build_parser() -> argparse.ArgumentParser:
    ap = argparse.ArgumentParser(prog="orbit_drive.py",
                                 description="OrBit 客户端驱动：识别环境 + 按固定位置操作")
    sub = ap.add_subparsers(dest="cmd", required=True,
                            metavar="{env,find,search,filter,click,preview,open}")

    p = sub.add_parser("env", help="识别环境")
    p.add_argument("--json", action="store_true")

    p = sub.add_parser("find", help="只定位命令搜索框（dry-run）")

    p = sub.add_parser("search", help="在左上角命令搜索框输入并回车")
    p.add_argument("text", help="要输入的命令，如 PLUG")
    p.add_argument("--apply", action="store_true", help="真正点击并输入（默认 dry-run）")
    p.add_argument("--no-enter", action="store_true",
                   help="只设值并展开下拉，不点选（调试用）")
    p.add_argument("--foreground", action="store_true",
                   help="前台模式：置前 + 真实鼠标（会切屏；默认后台）")

    p = sub.add_parser("filter", help="在列表左下角查找框输入并回车")
    p.add_argument("text", help="要过滤的关键字，如 ABKS")
    p.add_argument("--apply", action="store_true", help="真正操作（默认 dry-run）")
    p.add_argument("--foreground", action="store_true", help="前台模式（会切屏；默认后台）")

    p = sub.add_parser("click", help="按控件文字点击按钮")
    p.add_argument("text", help="控件文字，如 插件预览")
    p.add_argument("--apply", action="store_true", help="真正点击（默认 dry-run）")
    p.add_argument("--foreground", action="store_true", help="前台模式（会切屏；默认后台）")

    p = sub.add_parser("preview", help="查找框过滤插件 → 点「插件预览」")
    p.add_argument("text", nargs="?", default="",
                   help="要在查找框输入的关键字（省略则只点按钮）")
    p.add_argument("--button", default="插件预览", help="按钮文字（默认 插件预览）")
    p.add_argument("--entry", default="PLUG", help="入口命令（默认 PLUG 插件管理）")
    p.add_argument("--page", default="插件管理", help="入口页名（默认 插件管理）")
    p.add_argument("--apply", action="store_true", help="真正操作（默认 dry-run）")
    p.add_argument("--foreground", action="store_true", help="前台模式（会切屏；默认后台）")

    p = sub.add_parser("open", help="一条命令：打开插件管理 → 查找插件 → 插件预览")
    p.add_argument("text", nargs="?", default="", help="插件命令，如 MSOTD")
    p.add_argument("--button", default="插件预览", help="按钮文字（默认 插件预览）")
    p.add_argument("--entry", default="PLUG", help="入口命令（默认 PLUG 插件管理）")
    p.add_argument("--page", default="插件管理", help="入口页名（默认 插件管理）")
    p.add_argument("--apply", action="store_true", help="真正操作（默认 dry-run）")
    p.add_argument("--foreground", action="store_true", help="前台模式（会切屏；默认后台）")
    return ap


def main(argv=None) -> int:
    _dpi_aware()
    args = _build_parser().parse_args(argv)
    if args.cmd == "env":
        return cmd_env(args)
    if args.cmd == "find":
        return cmd_find(args)
    if args.cmd == "filter":
        return cmd_filter(args)
    if args.cmd == "click":
        return cmd_click(args)
    if args.cmd in ("preview", "open"):
        return cmd_preview(args)
    return cmd_search(args)


if __name__ == "__main__":
    raise SystemExit(main())
