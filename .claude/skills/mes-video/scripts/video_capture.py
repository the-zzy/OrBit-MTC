#!/usr/bin/env python3
# -*- coding: utf-8 -*-
r"""zhuo-e2e-test 录像阶段：后台把 OrBit 客户端窗口录成 MP4。

用途
    给端到端测试留「看得见的证据」：在 open/ui 阶段旁边起一个采集线程，用
    PrintWindow(PW_RENDERFULLCONTENT) 抓目标窗口的整窗画面，编码成 H.264 MP4，
    并抽一帧存 poster。全程不切前台、不抢焦点、不动鼠标 —— 本文件只「读」
    前台句柄做取证（GetForegroundWindow），没有任何前台/焦点 API，
    `scripts/tools/ui_tools.py --audit` 会做静态审计。

为什么不用 gdigrab / 屏幕抓取
    屏幕抓取以前台可见为前提：会把遮挡在前的别的窗口（例如 DSH 主界面）录进去，
    还诱使脚本去切前台。PrintWindow 让目标窗口自己渲染，窗口在后台/被遮挡也能出画。
    DPI 踩坑：抓帧线程必须 SetThreadDpiAwarenessContext(DPI_AWARENESS_CONTEXT_UNAWARE)，
    否则 Per-Monitor aware 进程看 DPI-unaware 的 WinForms 客户端时矩形是物理像素
    （2912x1736），PrintWindow 只画左上 1/4、其余全黑（ui_run.py 已实测）。

用法（解释器：装了 pillow 的那个 python，例如工作区 venv）
    # 自检：列出匹配窗口 + 解析 ffmpeg + 试抓一帧验证 PrintWindow（不写任何文件）
    python video_capture.py probe --window-re "OrBit Browser.*"
    python video_capture.py probe --hwnd 123456 --json

    # 单开录像：一条命令录 N 秒后自动停（不需要 run_all、不需要 stop-file）
    python video_capture.py record --seconds 10
    python video_capture.py record --out-dir out\video --seconds 30 --fps 10
    # 不给 --out-dir 时默认落 <runsDir>/<时间戳>-video/

    # 录制：--out-dir 固定为 <run>/video（run 根 = out-dir.parent，file/poster 相对它）
    python video_capture.py record --out-dir <run>/video --window-re "OrBit Browser.*" \
        --fps 8 --max-width 1280 --max-seconds 600
    # 裁剪：auto=由 run_all 按 SysPlugIn.PluginFileName 解析成 mobile/top 后传入
    #       （移动事务裁左侧 1/4 宽 + 去顶部工具栏；其余只去顶部）；单开时 auto=top。
    #       off=整窗；top=只去顶部；mobile=强制移动事务裁剪
    python video_capture.py record --out-dir <run>/video --crop mobile
    # run_all 的收尾方式：别人写好 --stop-file 指定的文件，本脚本 0.2s 内优雅收尾
    python video_capture.py record --out-dir <run>/video --stop-file <run>/video/.stop

    产物：<out>/recording.mp4、<out>/poster.png、<out>/video-result.json、
          <out>/record.log、<out>/.ready（首帧抓到后写，JSON：hwnd/title/width/height/ffmpeg）
          <out>/frames/f%06d.jpg（默认编码后删除，--keep-frames 保留）

退出码
    0 = PASS（录像成功、收尾正常）
    1 = FAIL/ERROR，或能力缺失的 SKIP：没窗口、首帧超时、抓帧连续失败（≥10）、
        编码失败、窗口中途消失/最小化；缺 pillow / 缺 ffmpeg / 非 Windows 时
        video-result.json 的 status 写 SKIP（见文件内说明），便于报告区分
        「环境没能力」和「录像失败」。
    2 = 用法错（参数非法、--window-re 正则非法）

硬约束（不改）
    1) 抓帧只有 PrintWindow(flags=2 优先，0 退化)——照 ui_run.py 的 _grab_via_printwindow；
    2) 不做任何前台/焦点动作，不移动鼠标、不按键；
    3) 代码里不写机器级绝对路径：窗口靠正则/hwnd，输出目录由调用方给，
       ffmpeg 解析顺序 = skill_config.ffmpeg_exe() > ZHUO_E2E_FFMPEG > PATH > imageio-ffmpeg；
    4) 只用标准库 + Pillow（pywin32 无需 import，直接 ctypes 调 user32/gdi32）。
"""
from __future__ import annotations

import argparse
import ctypes
import ctypes.wintypes as wt
import json
import os
import re
import shutil
import signal
import subprocess
import sys
import threading
import time
import traceback
from pathlib import Path

SCRIPTS_DIR = Path(__file__).resolve().parent
if str(SCRIPTS_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPTS_DIR))

# 抓帧/编码依赖。Pillow 缺失时不让模块 import 就炸：probe/record 会给出 SKIP 原因。
try:
    from PIL import Image  # noqa: E402
except Exception:  # noqa: BLE001
    Image = None

# Pillow 10+ 把重采样常量挪到了 Image.Resampling；两代都兼容
_RESAMPLE = getattr(getattr(Image, "Resampling", Image), "LANCZOS", 1)

DEFAULT_WINDOW_RE = "OrBit Browser.*"
# 主判据：进程名（小写）。标题正则只做兜底，客户端改名/本地化都不影响识别。
ORBIT_PROC_NAMES = {"browser.exe", "browserpro.exe"}
PW_RENDERFULLCONTENT = 2          # PrintWindow 的旗标：让 UWP/WinForms 走完整渲染
DPI_AWARENESS_CONTEXT_UNAWARE = -1
SW_SHOWNOACTIVATE = 4             # 还原最小化窗口但不激活、不切前台
JPEG_QUALITY = 80
POSTER_MAX_WIDTH = 960
# 录像裁剪：顶部菜单/工具栏高度约占整窗 17%；移动事务页只有左侧约 1/4 宽有内容。
DEFAULT_CROP_TOP_FRAC = 0.17
DEFAULT_CROP_MOBILE_RIGHT_FRAC = 0.25
CROP_MODES = ("auto", "top", "mobile", "off")
MAX_CONSECUTIVE_FAILURES = 10     # 连续抓帧失败这么多次就收尾并 FAIL
POLL_INTERVAL = 0.2               # stop-file / 最大时长 / 日志的轮询间隔（秒）
LOG_INTERVAL = 2.0                # record.log 每 2 秒一行
ENCODE_TIMEOUT = 900              # ffmpeg 编码超时（秒）

IS_WINDOWS = os.name == "nt"
if IS_WINDOWS:
    _USER32 = ctypes.windll.user32
    _GDI32 = ctypes.windll.gdi32
    _KERNEL32 = ctypes.windll.kernel32
else:  # 非 Windows：只给出可读的 SKIP 原因，不在 import 阶段崩
    _USER32 = None
    _GDI32 = None
    _KERNEL32 = None


# ---------------------------------------------------------------- 公共小工具
def _iso_now() -> str:
    return time.strftime("%Y-%m-%dT%H:%M:%S%z", time.localtime())


def _save_json_obj(path, obj) -> None:
    """原子写 JSON：临时文件 + replace。"""
    p = Path(path)
    p.parent.mkdir(parents=True, exist_ok=True)
    tmp = p.with_name(p.name + ".tmp")
    tmp.write_text(json.dumps(obj, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    os.replace(tmp, p)


def _rel_path(path, base) -> str:
    """相对 run 根、正斜杠；算不出来就退回绝对路径（不抛异常）。"""
    try:
        return Path(path).resolve().relative_to(Path(base).resolve()).as_posix()
    except Exception:  # noqa: BLE001
        try:
            return os.path.relpath(str(path), str(base)).replace("\\", "/")
        except Exception:  # noqa: BLE001
            return Path(path).as_posix()


def _decode_bytes(data: bytes) -> str:
    if not data:
        return ""
    for enc in ("utf-8-sig", "utf-8", "gb18030"):
        try:
            return data.decode(enc)
        except Exception:  # noqa: BLE001
            continue
    return data.decode("utf-8", "replace")


def _merge_notes(*lists) -> list:
    """合并 notes 并去重（保持出现顺序）。"""
    out: list = []
    seen = set()
    for lst in lists:
        for item in lst or []:
            text = str(item).strip()
            if text and text not in seen:
                seen.add(text)
                out.append(text)
    return out


def _compile_re(pattern):
    """窗口标题正则；空串 = 不匹配过滤（返回 None）。非法正则由调用方转成用法错。"""
    if not pattern:
        return None
    return re.compile(pattern, re.IGNORECASE)


def _load_site_context(path) -> dict:
    """读现场数据（site-context.json）。读不到就当没有，不影响录像。"""
    if not path:
        return {}
    p = Path(str(path)).expanduser()
    try:
        data = json.loads(p.read_text(encoding="utf-8-sig"))
    except Exception as err:  # noqa: BLE001
        print(f"[video] 读现场数据失败（忽略）：{p}：{err}", file=sys.stderr, flush=True)
        return {}
    return data if isinstance(data, dict) else {}


def _run_narration(out_dir: Path, script: str, site_ctx: dict, log: _Log,
                   no_voice: bool = False) -> dict:
    """录完自动做配音/字幕/高亮。失败只降级：录像结果照样算 PASS。

    现场数据会先落到 <out>/site-context.json，配音脚本从那里取片头文案与控件清单。
    """
    if site_ctx:
        try:
            _save_json_obj(out_dir / "site-context.json", site_ctx)
        except Exception as err:  # noqa: BLE001
            log(f"写 site-context.json 失败：{err}")
    try:
        import video_narrate as _vn  # noqa: PLC0415
    except Exception as err:  # noqa: BLE001
        return {"status": "SKIP", "reason": f"video_narrate 不可用：{err}"}
    argv = ["--video-dir", str(out_dir), "--script", str(script)]
    if no_voice:
        argv.append("--no-voice")
    try:
        _vn.main(argv)
    except Exception as err:  # noqa: BLE001
        return {"status": "SKIP", "reason": f"配音脚本异常：{err}"}
    res_path = out_dir / "narration-result.json"
    try:
        return json.loads(res_path.read_text(encoding="utf-8-sig"))
    except Exception as err:  # noqa: BLE001
        return {"status": "SKIP", "reason": f"没拿到 narration-result.json：{err}"}


def _usage_error(msg: str) -> int:
    print(f"[video] 用法错：{msg}", file=sys.stderr, flush=True)
    return 2


class _Log:
    """同时写 stdout 与 <out>/record.log，供 run_all 收集。【线程安全】"""

    def __init__(self, path: Path):
        self.path = path
        self.lines: list = []
        self._lock = threading.Lock()
        self._fh = None
        try:
            path.parent.mkdir(parents=True, exist_ok=True)
            self._fh = open(path, "w", encoding="utf-8")
        except Exception:  # noqa: BLE001
            self._fh = None

    def __call__(self, msg: str) -> None:
        line = f"[{time.strftime('%H:%M:%S')}] {msg}"
        with self._lock:
            self.lines.append(line)
            if len(self.lines) > 5000:
                del self.lines[:1000]
            print(line, flush=True)
            if self._fh is not None:
                try:
                    self._fh.write(line + "\n")
                    self._fh.flush()
                except Exception:  # noqa: BLE001
                    pass

    def close(self) -> None:
        with self._lock:
            if self._fh is not None:
                try:
                    self._fh.close()
                except Exception:  # noqa: BLE001
                    pass
                self._fh = None


# ---------------------------------------------------------------- Win32 绑定 / DPI
def _bind(fn, argtypes=None, restype=None) -> None:
    try:
        if argtypes is not None:
            fn.argtypes = argtypes
        if restype is not None:
            fn.restype = restype
    except Exception:  # noqa: BLE001
        pass


class _BitmapInfoHeader(ctypes.Structure):
    _fields_ = [
        ("biSize", wt.DWORD), ("biWidth", wt.LONG), ("biHeight", wt.LONG),
        ("biPlanes", wt.WORD), ("biBitCount", wt.WORD), ("biCompression", wt.DWORD),
        ("biSizeImage", wt.DWORD), ("biXPelsPerMeter", wt.LONG),
        ("biYPelsPerMeter", wt.LONG), ("biClrUsed", wt.DWORD), ("biClrImportant", wt.DWORD),
    ]


def _bind_win32() -> None:
    """显式声明句柄/指针类型：句柄是 64 位，不声明 restype 会被 ctypes 截成 int32。"""
    if not IS_WINDOWS:
        return
    _bind(_USER32.GetWindowDC, [wt.HWND], ctypes.c_void_p)
    _bind(_USER32.GetWindowRect, [wt.HWND, ctypes.POINTER(wt.RECT)], wt.BOOL)
    _bind(_USER32.GetWindowTextLengthW, [wt.HWND], ctypes.c_int)
    _bind(_USER32.GetWindowTextW, [wt.HWND, wt.LPWSTR, ctypes.c_int], ctypes.c_int)
    _bind(_USER32.GetForegroundWindow, [], wt.HWND)
    _bind(_USER32.GetWindowThreadProcessId, [wt.HWND, ctypes.POINTER(wt.DWORD)], wt.DWORD)
    _bind(_USER32.IsWindow, [wt.HWND], wt.BOOL)
    _bind(_USER32.IsWindowVisible, [wt.HWND], wt.BOOL)
    _bind(_USER32.IsIconic, [wt.HWND], wt.BOOL)
    _bind(_USER32.ShowWindow, [wt.HWND, ctypes.c_int], wt.BOOL)
    _bind(_USER32.PrintWindow, [wt.HWND, ctypes.c_void_p, wt.UINT], wt.BOOL)
    _bind(_USER32.ReleaseDC, [wt.HWND, ctypes.c_void_p], ctypes.c_int)
    _bind(_GDI32.CreateCompatibleDC, [ctypes.c_void_p], ctypes.c_void_p)
    _bind(_GDI32.CreateCompatibleBitmap, [ctypes.c_void_p, ctypes.c_int, ctypes.c_int],
          ctypes.c_void_p)
    _bind(_GDI32.SelectObject, [ctypes.c_void_p, ctypes.c_void_p], ctypes.c_void_p)
    _bind(_GDI32.DeleteObject, [ctypes.c_void_p], wt.BOOL)
    _bind(_GDI32.DeleteDC, [ctypes.c_void_p], wt.BOOL)
    _bind(_GDI32.GetDIBits,
          [ctypes.c_void_p, ctypes.c_void_p, wt.UINT, wt.UINT, ctypes.c_void_p,
           ctypes.POINTER(_BitmapInfoHeader), wt.UINT], ctypes.c_int)
    _bind(_KERNEL32.OpenProcess, [wt.DWORD, wt.BOOL, wt.DWORD], ctypes.c_void_p)
    _bind(_KERNEL32.QueryFullProcessImageNameW,
          [ctypes.c_void_p, wt.DWORD, wt.LPWSTR, ctypes.POINTER(wt.DWORD)], wt.BOOL)
    _bind(_KERNEL32.CloseHandle, [ctypes.c_void_p], wt.BOOL)


_bind_win32()


def _set_thread_dpi_unaware():
    """抓帧线程切 DPI_UNAWARE，返回原 context（API 不存在时返回 None）。

    抓帧线程必须自己调：新线程继承进程默认 awareness，不继承父线程的 context。
    """
    if not IS_WINDOWS:
        return None
    func = getattr(_USER32, "SetThreadDpiAwarenessContext", None)
    if func is None:
        return None
    try:
        func.argtypes = [ctypes.c_void_p]
        func.restype = ctypes.c_void_p
        return func(ctypes.c_void_p(DPI_AWARENESS_CONTEXT_UNAWARE))
    except Exception:  # noqa: BLE001
        return None


def _restore_thread_dpi(prev) -> None:
    if prev is None or not IS_WINDOWS:
        return
    try:
        _USER32.SetThreadDpiAwarenessContext(ctypes.c_void_p(prev))
    except Exception:  # noqa: BLE001
        pass


def _foreground_title() -> str:
    """只读当前前台窗口标题（取证用，不做任何前台操作）。"""
    return _foreground_info().get("title") or ""


def _foreground_info() -> dict:
    """只读当前前台窗口的 hwnd + 标题（不写前台，仅取证）。"""
    if not IS_WINDOWS:
        return {"hwnd": 0, "title": ""}
    try:
        hwnd = int(_USER32.GetForegroundWindow() or 0)
        return {"hwnd": hwnd, "title": _window_title(hwnd) if hwnd else ""}
    except Exception:  # noqa: BLE001
        return {"hwnd": 0, "title": ""}


# ---------------------------------------------------------------- 窗口枚举 / 选择
def _window_title(hwnd: int) -> str:
    try:
        n = int(_USER32.GetWindowTextLengthW(hwnd))
        if n <= 0:
            return ""
        buf = ctypes.create_unicode_buffer(n + 1)
        _USER32.GetWindowTextW(hwnd, buf, n + 1)
        return buf.value or ""
    except Exception:  # noqa: BLE001
        return ""


def _window_pid(hwnd: int) -> int:
    pid = wt.DWORD(0)
    try:
        _USER32.GetWindowThreadProcessId(hwnd, ctypes.byref(pid))
    except Exception:  # noqa: BLE001
        return 0
    return int(pid.value)


def _process_name(pid: int) -> str:
    """进程镜像文件名（小写）。取不到返回空串。"""
    if not IS_WINDOWS or not pid:
        return ""
    PROCESS_QUERY_LIMITED_INFORMATION = 0x1000
    try:
        h = _KERNEL32.OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, False, int(pid))
        if not h:
            return ""
        try:
            size = wt.DWORD(1024)
            buf = ctypes.create_unicode_buffer(1024)
            if not _KERNEL32.QueryFullProcessImageNameW(h, 0, buf, ctypes.byref(size)):
                return ""
            return buf.value.replace("/", "\\").rsplit("\\", 1)[-1].lower()
        finally:
            _KERNEL32.CloseHandle(h)
    except Exception:  # noqa: BLE001
        return ""


def _window_rect(hwnd: int):
    rect = wt.RECT()
    try:
        if not _USER32.GetWindowRect(hwnd, ctypes.byref(rect)):
            return None
    except Exception:  # noqa: BLE001
        return None
    return (int(rect.left), int(rect.top), int(rect.right), int(rect.bottom))


def _is_minimized(hwnd: int) -> bool:
    try:
        return bool(_USER32.IsIconic(hwnd))
    except Exception:  # noqa: BLE001
        return False


def _enum_top_windows(rx=None, proc_names=None, any_proc=False) -> list:
    """枚举可见顶层窗口。

    判据：进程名属于 proc_names（默认 ORBIT_PROC_NAMES）即认；进程名读不到时退回标题 rx。
    any_proc=True 时不按进程过滤（给 --hwnd 兜底查找用）。
    返回 dict 列表，按「进过功能页 → 非最小化 → 面积大」排序。
    """
    out: list = []
    if not IS_WINDOWS:
        return out
    allow = ORBIT_PROC_NAMES if proc_names is None else proc_names

    @ctypes.WINFUNCTYPE(ctypes.c_bool, ctypes.c_void_p, ctypes.c_void_p)
    def _cb(hwnd, _lparam):
        try:
            h = int(hwnd or 0)
            if not h or not _USER32.IsWindowVisible(h):
                return True
            title = _window_title(h)
            if not title:
                return True
            pid = _window_pid(h)
            proc = _process_name(pid)
            if not any_proc:
                if proc:
                    if proc not in allow:
                        return True
                elif rx is not None and not rx.search(title):
                    return True
            rect = _window_rect(h)
            rect_list = list(rect) if rect else [0, 0, 0, 0]
            out.append({
                "hwnd": h,
                "title": title,
                "rect": rect_list,
                "width": max(0, rect_list[2] - rect_list[0]),
                "height": max(0, rect_list[3] - rect_list[1]),
                "minimized": _is_minimized(h),
                "pid": pid,
                "procName": proc,
                # 标题里的 (XXX-页名) = 已进某个功能页，是真正要录的那个
                "hasPage": bool(re.search(r"\([A-Za-z0-9]+-[^)]+\)", title)),
            })
        except Exception:  # noqa: BLE001
            pass
        return True

    try:
        _USER32.EnumWindows(_cb, 0)
    except Exception:  # noqa: BLE001
        return out
    # 多开时同尺寸堆叠，只能靠「有没有进功能页」区分；面积兜底
    out.sort(key=lambda w: (1 if w["hasPage"] else 0,
                            0 if w["minimized"] else 1,
                            w["width"] * w["height"]),
             reverse=True)
    return out


def _pick_window(windows: list, index: int):
    if not windows:
        return None
    try:
        return windows[int(index)]
    except (IndexError, ValueError, TypeError):
        return None


def _select_window(matched: list, hwnd, found_index: int):
    """--hwnd 优先（可不在正则命中列表里），否则按 --found-index 取（支持负数）。"""
    if hwnd:
        target = int(hwnd)
        for win in matched:
            if win["hwnd"] == target:
                return win
        for win in _enum_top_windows(None, any_proc=True):
            if win["hwnd"] == target:
                return win
        return None
    return _pick_window(matched, found_index)


# ---------------------------------------------------------------- 抓帧（PrintWindow）
def _grab_window(hwnd: int):
    """PrintWindow 抓整窗（含标题栏），不受遮挡影响。返回 (PIL.Image, flags, rect)。

    照 ui_run.py 的 _grab_via_printwindow：GetWindowRect → GetWindowDC →
    CreateCompatibleBitmap → PrintWindow(2 优先、0 退化) → GetDIBits(32bpp, 负高度)
    → PIL BGRX；结果全黑判失败。DPI 由调用线程在进入时切 UNAWARE。
    """
    if Image is None:
        raise RuntimeError("缺 pillow，无法抓帧")
    if not IS_WINDOWS:
        raise RuntimeError("非 Windows 平台，PrintWindow 不可用")

    rect = _window_rect(hwnd)
    if rect is None:
        raise RuntimeError("GetWindowRect 失败")
    left, top, right, bottom = rect
    width, height = right - left, bottom - top
    if width <= 0 or height <= 0:
        raise RuntimeError(f"窗口矩形无效 {width}x{height}（窗口可能已最小化）")

    hwnd_dc = _USER32.GetWindowDC(hwnd)
    if not hwnd_dc:
        raise RuntimeError("GetWindowDC 失败")
    mem_dc = _GDI32.CreateCompatibleDC(hwnd_dc)
    if not mem_dc:
        _USER32.ReleaseDC(hwnd, hwnd_dc)
        raise RuntimeError("CreateCompatibleDC 失败")
    bmp = _GDI32.CreateCompatibleBitmap(hwnd_dc, width, height)
    if not bmp:
        _GDI32.DeleteDC(mem_dc)
        _USER32.ReleaseDC(hwnd, hwnd_dc)
        raise RuntimeError("CreateCompatibleBitmap 失败")
    old_obj = _GDI32.SelectObject(mem_dc, bmp)
    try:
        used_flags = None
        for flags in (PW_RENDERFULLCONTENT, 0):  # 先要完整内容，不行再退普通 PrintWindow
            try:
                if _USER32.PrintWindow(hwnd, mem_dc, flags):
                    used_flags = flags
                    break
            except Exception:  # noqa: BLE001
                continue
        if used_flags is None:
            raise RuntimeError("PrintWindow 返回 0（窗口不响应窗口渲染）")

        bmi = _BitmapInfoHeader()
        bmi.biSize = ctypes.sizeof(_BitmapInfoHeader)
        bmi.biWidth = width
        bmi.biHeight = -height  # 负数 = 自上而下
        bmi.biPlanes = 1
        bmi.biBitCount = 32
        bmi.biCompression = 0
        buf = ctypes.create_string_buffer(width * height * 4)
        rows = _GDI32.GetDIBits(
            mem_dc, bmp, 0, height, ctypes.cast(buf, ctypes.c_void_p),
            ctypes.byref(bmi), 0,
        )
        if rows != height:
            raise RuntimeError(f"GetDIBits 返回 {rows} 行（期望 {height}）")

        img = Image.frombytes("RGB", (width, height), buf, "raw", "BGRX", 0, 1)
        if img.convert("L").getextrema() == (0, 0):
            raise RuntimeError("PrintWindow 结果全黑")
        return img, used_flags, rect
    finally:
        try:
            _GDI32.SelectObject(mem_dc, old_obj)
        except Exception:  # noqa: BLE001
            pass
        try:
            _GDI32.DeleteObject(bmp)
        except Exception:  # noqa: BLE001
            pass
        try:
            _GDI32.DeleteDC(mem_dc)
        except Exception:  # noqa: BLE001
            pass
        try:
            _USER32.ReleaseDC(hwnd, hwnd_dc)
        except Exception:  # noqa: BLE001
            pass


def _even(n: int) -> int:
    """yuv420p 要求宽高都是偶数：向下取偶（最小 2）。"""
    n = int(n)
    if n <= 2:
        return 2
    return n if n % 2 == 0 else n - 1


def _fit_image(img, max_width: int):
    """等比缩到最大宽（只缩不放），并把宽高取偶，返回新图。"""
    w, h = img.size
    if w > max_width:
        ratio = float(max_width) / float(w)
        w = int(max_width)
        h = max(2, int(round(h * ratio)))
    w, h = _even(w), _even(h)
    if (w, h) == img.size:
        return img
    return img.resize((w, h), _RESAMPLE)


def _parse_crop_spec(raw) -> dict:
    """解析 --crop：auto / off / top / mobile / JSON（分数坐标）。

    auto：run_all 会先按 SysPlugIn.PluginFileName 解析成 mobile/top 再传进来；
          单开本脚本且未解析时按 top（不猜窗口标题）。移动事务裁左侧 1/4 宽，
          其他页面只裁掉顶部菜单/工具栏。所有裁剪都保留底部状态栏。
    """
    if isinstance(raw, dict):
        doc = dict(raw)
        mode = str(doc.pop("mode", "custom") or "custom").lower()
    else:
        text = str(raw if raw is not None else "auto").strip()
        mode = text.lower() or "auto"
        if mode in ("", "auto", "top", "mobile") or mode in ("off", "none", "false", "0"):
            doc = {}
        else:
            try:
                parsed = json.loads(text)
            except Exception as err:
                raise ValueError(
                    "--crop 只支持 auto/off/top/mobile 或 JSON "
                    f'{{"left":0,"top":0.17,"right":0.25,"bottom":1}}：{err}'
                )
            if not isinstance(parsed, dict):
                raise ValueError("--crop JSON 必须是对象")
            doc = parsed
            mode = str(doc.pop("mode", "custom") or "custom").lower()

    if mode in ("", "auto"):
        mode = "top"
    if mode in ("off", "none", "false", "0"):
        return {"mode": "off", "left": 0.0, "top": 0.0, "right": 1.0, "bottom": 1.0}

    if mode == "mobile":
        defaults = {"left": 0.0, "top": DEFAULT_CROP_TOP_FRAC,
                    "right": DEFAULT_CROP_MOBILE_RIGHT_FRAC, "bottom": 1.0}
    elif mode == "top":
        defaults = {"left": 0.0, "top": DEFAULT_CROP_TOP_FRAC,
                    "right": 1.0, "bottom": 1.0}
    elif mode == "custom":
        defaults = {"left": 0.0, "top": DEFAULT_CROP_TOP_FRAC,
                    "right": 1.0, "bottom": 1.0}
    else:
        raise ValueError(f"--crop 模式 {mode!r} 不支持（auto/off/top/mobile/JSON）")

    spec = {"mode": mode}
    for key in ("left", "top", "right", "bottom"):
        try:
            value = float(doc.get(key, defaults[key]))
        except (TypeError, ValueError):
            raise ValueError(f"--crop.{key} 必须是 0..1 的数字")
        spec[key] = min(1.0, max(0.0, value))
    if spec["right"] - spec["left"] < 0.05:
        raise ValueError("--crop 横向区域太小（right-left < 0.05）")
    if spec["bottom"] - spec["top"] < 0.05:
        raise ValueError("--crop 纵向区域太小（bottom-top < 0.05）")
    return spec


def _crop_box(size, spec: dict) -> tuple:
    """把分数裁剪换算成像素框（left, top, right, bottom）。"""
    w, h = int(size[0]), int(size[1])
    left = int(round(w * float(spec.get("left", 0.0))))
    right = int(round(w * float(spec.get("right", 1.0))))
    top = int(round(h * float(spec.get("top", 0.0))))
    bottom = int(round(h * float(spec.get("bottom", 1.0))))
    left = max(0, min(w - 2, left))
    right = max(left + 2, min(w, right))
    top = max(0, min(h - 2, top))
    bottom = max(top + 2, min(h, bottom))
    return (left, top, right, bottom)


def _crop_image(img, spec: dict):
    """按分数坐标裁掉顶部工具栏/移动事务右侧空白；裁完仍是 PIL.Image。"""
    if not spec or spec.get("mode") == "off":
        return img
    box = _crop_box(img.size, spec)
    if box == (0, 0, img.width, img.height):
        return img
    return img.crop(box)


# ---------------------------------------------------------------- ffmpeg 解析
def _ffmpeg_version(exe: str) -> str:
    try:
        proc = subprocess.run(
            [exe, "-version"], capture_output=True, timeout=20,
            creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
        )
        first = _decode_bytes(proc.stdout).strip().splitlines()
        return first[0][:160] if first else ""
    except Exception as err:  # noqa: BLE001
        return f"（调用失败：{err}）"


def _ffmpeg_info() -> dict:
    """解析 ffmpeg：skill_config.ffmpeg_exe() 优先，然后 env → PATH → imageio-ffmpeg。

    返回 {"exe", "source", "version", "ok"}；找不到时 exe 为空、ok=False。
    """
    info = {"exe": "", "source": "", "version": "", "ok": False}
    # 1) 技能配置层：主用 ffmpeg_exe()；ffmpeg_info() 只用来补 source/version（同一解析链）。
    try:
        import skill_config as _sc  # noqa: PLC0415

        exe = ""
        fn = getattr(_sc, "ffmpeg_exe", None)
        if callable(fn):
            exe = str(fn() or "")
        if not exe:
            # 老版本 skill_config 只有 ffmpeg_info()
            fn2 = getattr(_sc, "ffmpeg_info", None)
            if callable(fn2):
                exe = str((fn2() or {}).get("exe") or "")
        if exe and Path(exe).is_file():
            source, version = "", ""
            fn3 = getattr(_sc, "ffmpeg_info", None)
            if callable(fn3):
                try:
                    got = fn3() or {}
                    source = str(got.get("source") or "")
                    version = str(got.get("version") or "")
                except Exception:  # noqa: BLE001
                    pass
            return {
                "exe": exe,
                "source": source or "skill_config",
                "version": version or _ffmpeg_version(exe),
                "ok": True,
            }
    except Exception:  # noqa: BLE001
        pass
    # 2) 本模块内的降级链
    env_exe = os.environ.get("ZHUO_E2E_FFMPEG")
    if env_exe:
        try:
            if Path(env_exe).expanduser().is_file():
                info.update({"exe": str(Path(env_exe).expanduser()),
                             "source": "环境变量 ZHUO_E2E_FFMPEG"})
        except OSError:
            pass
    if not info["exe"]:
        hit = shutil.which("ffmpeg")
        if hit:
            info.update({"exe": hit, "source": "PATH"})
    if not info["exe"]:
        try:
            import imageio_ffmpeg  # noqa: PLC0415

            cand = str(imageio_ffmpeg.get_ffmpeg_exe())
            if Path(cand).is_file():
                info.update({"exe": cand, "source": "imageio-ffmpeg"})
        except Exception:  # noqa: BLE001
            pass
    if info["exe"]:
        info["version"] = _ffmpeg_version(info["exe"])
        info["ok"] = True
    return info


# ---------------------------------------------------------------- 抓帧线程
class _CaptureState:
    """抓帧线程与主线程的共享状态（Event 做信号，计数用锁保护）。"""

    def __init__(self) -> None:
        self.lock = threading.Lock()
        self.stop = threading.Event()
        self.finished = threading.Event()
        self.first_frame = threading.Event()
        self.stop_reason = ""
        self.stop_detail = ""
        self.last_error = ""
        self.frames = 0
        self.failures = 0
        self.consecutive_failures = 0
        self.frame_times: list = []
        self.frame_epochs: list = []
        self.first_frame_epoch = 0.0
        self.size = None
        self.orig_size = None
        self.first_rect = None
        self.first_flags = None
        self.crop_rect = None
        self.notes: list = []
        self._note_keys = set()

    def request_stop(self, reason: str, detail: str = "") -> None:
        with self.lock:
            if not self.stop.is_set():
                self.stop_reason = reason
                self.stop_detail = detail
            self.stop.set()

    def note(self, msg: str) -> None:
        with self.lock:
            self.notes.append(str(msg))

    def note_once(self, key: str, msg: str) -> None:
        with self.lock:
            if key in self._note_keys:
                return
            self._note_keys.add(key)
            self.notes.append(str(msg))


def _capture_loop(hwnd: int, frames_dir: Path, fps: int, max_width: int,
                  state: _CaptureState, log: _Log, crop_spec: dict | None = None) -> None:
    """抓帧线程：按目标帧率抓帧写 JPEG；失败/窗口异常时请求收尾。"""
    prev_dpi = _set_thread_dpi_unaware()  # 抓帧线程必须自己切 UNAWARE
    interval = 1.0 / float(fps)
    index = 0
    size = None
    next_due = time.monotonic()
    try:
        while not state.stop.is_set():
            now = time.monotonic()
            if next_due > now:
                if state.stop.wait(min(next_due - now, 0.5)):
                    break
                continue
            next_due += interval
            if next_due < time.monotonic():
                next_due = time.monotonic()  # 抓帧比目标帧率慢：不追帧，立即下一帧
            if not _USER32.IsWindow(hwnd):
                state.request_stop("window-lost", "目标窗口已消失")
                break
            if _is_minimized(hwnd):
                state.request_stop("window-lost", "目标窗口被最小化")
                break
            try:
                img, flags, rect = _grab_window(hwnd)
            except Exception as err:  # noqa: BLE001
                state.failures += 1
                state.consecutive_failures += 1
                state.last_error = str(err)
                if state.consecutive_failures >= MAX_CONSECUTIVE_FAILURES:
                    state.request_stop(
                        "error",
                        f"连续 {state.consecutive_failures} 次抓帧失败：{err}",
                    )
                    break
                state.stop.wait(0.05)
                continue
            try:
                if crop_spec and crop_spec.get("mode") != "off":
                    before = img.size
                    box = _crop_box(img.size, crop_spec)
                    img = _crop_image(img, crop_spec)
                    if size is None:
                        state.crop_rect = list(box)
                        state.note(
                            f"录像裁剪：{crop_spec.get('mode')}，"
                            f"{before[0]}x{before[1]} -> {img.width}x{img.height}"
                            f"（box={box}）"
                        )
                if size is None:
                    # 首帧锁定编码尺寸；之后所有帧严格同尺寸（ffmpeg image2 要求一致）
                    state.first_rect = rect
                    state.first_flags = flags
                    state.orig_size = img.size
                    img = _fit_image(img, max_width)
                    size = img.size
                    state.size = size
                else:
                    if img.size != state.orig_size:
                        state.note_once(
                            "resize",
                            f"窗口尺寸变化 {state.orig_size} -> {img.size}；"
                            f"后续帧统一缩放到 {size[0]}x{size[1]} 保证编码尺寸一致",
                        )
                        state.orig_size = img.size
                    if img.size != size:
                        img = img.resize(size, _RESAMPLE)
                index += 1
                img.save(frames_dir / f"f{index:06d}.jpg", "JPEG", quality=JPEG_QUALITY)
                state.frames = index
                state.frame_times.append(time.monotonic())
                epoch = time.time()
                state.frame_epochs.append(epoch)
                if not state.first_frame_epoch:
                    state.first_frame_epoch = epoch
                state.consecutive_failures = 0
                if not state.first_frame.is_set():
                    state.first_frame.set()
            except Exception as err:  # noqa: BLE001
                state.failures += 1
                state.consecutive_failures += 1
                state.last_error = f"写帧失败：{err}"
                if state.consecutive_failures >= MAX_CONSECUTIVE_FAILURES:
                    state.request_stop(
                        "error", f"连续 {state.consecutive_failures} 次失败：{err}")
                    break
                state.stop.wait(0.05)
    except Exception as err:  # noqa: BLE001
        state.last_error = str(err)
        state.request_stop("error", f"抓帧线程异常：{err}")
        try:
            log(f"抓帧线程异常：{err}\n{traceback.format_exc()}")
        except Exception:  # noqa: BLE001
            pass
    finally:
        _restore_thread_dpi(prev_dpi)
        state.finished.set()


# ---------------------------------------------------------------- 编码 / poster
def _encode_video(ffmpeg: str, frames_dir: Path, out_mp4: Path, rate: float,
                  log: _Log):
    """把 frames/f%06d.jpg 按 rate 帧率编码成 H.264 MP4。返回 (ok, detail)。"""
    cmd = [
        ffmpeg, "-y", "-hide_banner", "-loglevel", "error", "-nostdin",
        "-framerate", f"{rate:.6f}", "-start_number", "1",
        "-i", str(frames_dir / "f%06d.jpg"),
        # JPEG 帧是全范围（yuvj420p），显式转成受限范围的 yuv420p，否则 ffmpeg 会把
        # 输出标成 yuvj420p(pc)；电视范围更接近播放器预期。
        "-vf", "format=yuv420p",
        "-c:v", "libx264", "-preset", "veryfast", "-crf", "23",
        "-pix_fmt", "yuv420p", "-color_range", "tv", "-movflags", "+faststart",
        str(out_mp4),
    ]
    log("ffmpeg " + " ".join(cmd))
    try:
        proc = subprocess.run(
            cmd, capture_output=True, timeout=ENCODE_TIMEOUT,
            creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
        )
    except subprocess.TimeoutExpired:
        return False, f"编码超时（>{ENCODE_TIMEOUT}s）"
    except Exception as err:  # noqa: BLE001
        return False, f"无法启动 ffmpeg：{err}"
    stderr = _decode_bytes(proc.stderr).strip()
    if proc.returncode != 0:
        return False, f"ffmpeg 退出码 {proc.returncode}：{stderr[-800:]}"
    try:
        size = out_mp4.stat().st_size
    except OSError as err:
        return False, f"读 recording.mp4 失败：{err}"
    if size <= 0:
        return False, "ffmpeg 未产出有效 MP4（大小 0）"
    log(f"编码完成：{out_mp4.name} {size} bytes")
    return True, ""


def _make_poster(frame_path: Path, poster_path: Path):
    """从中间帧生成 poster.png（宽 ≤ POSTER_MAX_WIDTH）。返回 (ok, detail)。"""
    if Image is None:
        return False, "缺 pillow"
    try:
        with Image.open(frame_path) as im:
            img = im.convert("RGB")
        if img.width > POSTER_MAX_WIDTH:
            ratio = POSTER_MAX_WIDTH / float(img.width)
            img = img.resize(
                (_even(POSTER_MAX_WIDTH), _even(max(2, int(round(img.height * ratio))))),
                _RESAMPLE,
            )
        img.save(poster_path, "PNG")
        if not poster_path.is_file() or poster_path.stat().st_size <= 0:
            return False, "poster.png 为空"
        return True, ""
    except Exception as err:  # noqa: BLE001
        return False, str(err)


# ---------------------------------------------------------------- 结果 / 汇总
def _base_result(args) -> dict:
    """video-result.json 契约骨架（字段名不许改，report_build / run_all 都读）。"""
    return {
        "phase": "video",
        "status": "FAIL",
        "startedAt": _iso_now(),
        "firstFrameAt": "",
        "firstFrameEpoch": 0.0,
        "finishedAt": "",
        "durationMs": 0,
        "frames": 0,
        "fpsTarget": int(args.fps),
        "fpsEffective": 0.0,
        "width": 0,
        "height": 0,
        "videoPath": "",
        "posterPath": "",
        "file": "",
        "poster": "",
        "bytes": 0,
        "captureMethod": "PrintWindow(flags=2)",
        "window": {},
        "ffmpeg": "",
        "stopReason": "",
        "notes": [],
        "logs": [],
    }


def _summary_line(res: dict) -> str:
    return (
        f"[video] {res.get('status')} frames={res.get('frames')} "
        f"durationMs={res.get('durationMs')} fps={res.get('fpsEffective')} "
        f"{res.get('width')}x{res.get('height')} bytes={res.get('bytes')} "
        f"stopReason={res.get('stopReason') or '-'}"
    )


def _install_signal_handlers(handler) -> None:
    if threading.current_thread() is not threading.main_thread():
        return
    for name in ("SIGINT", "SIGTERM", "SIGBREAK"):
        sig = getattr(signal, name, None)
        if sig is None:
            continue
        try:
            signal.signal(sig, handler)
        except (OSError, ValueError):
            pass


# ---------------------------------------------------------------- probe
def cmd_probe(args) -> int:
    """自检：窗口列表 + ffmpeg + 试抓一帧。成功 0，不可用 1（输出 JSON）。"""
    _set_thread_dpi_unaware()
    rx = _compile_re(args.window_re)
    matched = _enum_top_windows(rx) if rx is not None else _enum_top_windows(None)
    selected = _select_window(matched, args.hwnd, 0)

    ff = _ffmpeg_info()
    reasons: list = []
    capture = None
    if Image is None:
        reasons.append(f"缺 pillow（解释器 {sys.executable} 里没有 PIL），无法抓帧/出 poster")
    if not IS_WINDOWS:
        reasons.append("非 Windows 平台：PrintWindow 不可用")
    if selected is None:
        reasons.append(f"没有匹配窗口（--window-re {args.window_re!r} 命中 {len(matched)} 个）")
    if not ff["ok"]:
        reasons.append(
            "没有可用 ffmpeg：装 imageio-ffmpeg（pip install imageio-ffmpeg），"
            "或用环境变量 ZHUO_E2E_FFMPEG / skill.config.json 的 video.ffmpeg 指定"
        )
    if selected is not None and IS_WINDOWS and Image is not None:
        if selected["minimized"]:
            capture = {"ok": None, "skipped": "窗口最小化，未做抓帧检查（record 会先用 "
                                              "SW_SHOWNOACTIVATE 还原再抓）"}
        else:
            try:
                img, flags, rect = _grab_window(selected["hwnd"])
                capture = {
                    "ok": True,
                    "captureMethod": f"PrintWindow(flags={flags})",
                    "rect": list(rect),
                    "width": img.width,
                    "height": img.height,
                }
            except Exception as err:  # noqa: BLE001
                capture = {"ok": False, "error": str(err)}
                reasons.append(f"PrintWindow 抓帧失败：{err}")
    payload = {
        "ok": not reasons,
        "reason": "；".join(reasons),
        "checkedAt": _iso_now(),
        "windowRe": args.window_re,
        "matched": len(matched),
        "windows": matched,
        "selected": selected,
        "captureCheck": capture,
        "ffmpeg": {k: ff[k] for k in ("exe", "source", "version", "ok")},
        "python": sys.executable,
        "platform": sys.platform,
    }
    print(json.dumps(payload, ensure_ascii=False, indent=None if args.json else 2))
    return 0 if payload["ok"] else 1


# ---------------------------------------------------------------- record
def cmd_record(args) -> int:
    """录一段：抓帧线程 + 主线程控制收尾 + ffmpeg 编码 + poster + video-result.json。"""
    script_start = _iso_now()
    _set_thread_dpi_unaware()  # 主线程也统一 DPI，保证日志里的矩形与帧一致
    raw_out = getattr(args, "out_dir", None)
    if not raw_out:
        # 单开（不配 --out-dir）时默认落到 <runsDir>/<时间戳>-video，不污染当前目录
        try:
            import skill_config as _sc
            base = _sc.runs_dir()
        except Exception:  # noqa: BLE001
            base = Path.cwd()
        raw_out = str(Path(base) / (time.strftime("%Y%m%d-%H%M%S") + "-video"))
    out_dir = Path(raw_out).expanduser()
    try:
        out_dir = out_dir.resolve()
    except Exception:  # noqa: BLE001
        pass
    run_root = out_dir.parent
    frames_dir = out_dir / "frames"
    res = _base_result(args)
    res["startedAt"] = script_start
    notes: list = []
    state: _CaptureState = None

    # 现场数据（site-context.json）：决定裁剪模式 + 片头解说文案；读不到就当没有。
    site_ctx = _load_site_context(getattr(args, "site_context", ""))
    if site_ctx:
        res["siteContext"] = {
            key: site_ctx.get(key)
            for key in ("env", "pluginCommand", "pluginName", "kind", "kindLabel", "cropMode")
            if site_ctx.get(key)
        }

    try:
        out_dir.mkdir(parents=True, exist_ok=True)
    except Exception as err:  # noqa: BLE001
        print(f"[video] 无法创建输出目录 {out_dir}：{err}", file=sys.stderr, flush=True)
        res["finishedAt"] = _iso_now()
        res["notes"] = [f"无法创建输出目录：{err}"]
        return 1

    log = _Log(out_dir / "record.log")
    state = _CaptureState()
    fg_before = _foreground_info()
    if site_ctx:
        log(f"现场数据：{res['siteContext']}")

    def finish(status: str, stop_reason: str = "", code: int = 1) -> int:
        """收尾：补前台取证、写 video-result.json、关日志、打印摘要。"""
        res["status"] = status
        res["stopReason"] = stop_reason or ""
        if state.size and not res["width"]:
            res["width"], res["height"] = int(state.size[0]), int(state.size[1])
        # 早退路径（首帧超时等）也要把已抓到的帧数写进结果，避免 JSON 与实际不符
        early_frames = len(state.frame_times)
        if early_frames and not res["frames"]:
            res["frames"] = early_frames
            span = ((state.frame_times[early_frames - 1] - state.frame_times[0])
                    if early_frames >= 2 else 0.0)
            res["durationMs"] = int(round(span * 1000))
            res["fpsEffective"] = round(early_frames / span, 2) if span > 0 else 0.0
        if state.frames > 0:
            fg_after = _foreground_info()
            before = f"hwnd={fg_before.get('hwnd')} title={fg_before.get('title')!r}"
            after = f"hwnd={fg_after.get('hwnd')} title={fg_after.get('title')!r}"
            if fg_after == fg_before:
                notes.append(f"前台窗口未变化（录制前=录制后）：{after}")
            else:
                notes.append(
                    f"前台窗口/标题有变化：录制前 {before} → 录制后 {after}"
                    "（本脚本只读前台句柄，不做任何前台/聚焦操作）")
        if state.crop_rect:
            res["cropPixels"] = [int(v) for v in state.crop_rect]
        if state.first_frame_epoch:
            res["firstFrameEpoch"] = round(float(state.first_frame_epoch), 3)
            res["firstFrameAt"] = time.strftime(
                "%Y-%m-%dT%H:%M:%S%z", time.localtime(state.first_frame_epoch)
            )
        res["notes"] = _merge_notes(notes, state.notes)
        res["finishedAt"] = _iso_now()
        log(f"结束：status={status} stopReason={res['stopReason']} "
            f"frames={res['frames']} durationMs={res['durationMs']}")
        # 录完自动增强（配音/字幕/高亮）：解说稿由调用方给，失败只降级，不影响录像结果。
        # 必须先把 video-result.json 落盘 —— 配音脚本要读里面的尺寸、时长、裁剪、窗口矩形。
        narrate_script = str(getattr(args, "narrate_script", "") or "")
        if narrate_script:
            try:
                _save_json_obj(out_dir / "video-result.json", res)
            except Exception as err:  # noqa: BLE001
                notes.append(f"配音前写 video-result.json 失败：{err}")
            narration = _run_narration(out_dir, narrate_script, site_ctx, log,
                                       no_voice=bool(getattr(args, "no_voice", False)))
            res["narration"] = narration
            if narration.get("status") in ("PASS", "WARN"):
                log(f"增强完成：{narration.get('outputFile') or '-'}")
            else:
                notes.append(f"配音/字幕未生成：{narration.get('reason') or narration.get('status')}")
            res["notes"] = _merge_notes(notes, state.notes)
        res["logs"] = list(log.lines)
        try:
            _save_json_obj(out_dir / "video-result.json", res)
            log(f"已写 {out_dir / 'video-result.json'}")
        except Exception as err:  # noqa: BLE001
            print(f"[video] 写 video-result.json 失败：{err}", file=sys.stderr, flush=True)
        log.close()
        print(_summary_line(res), flush=True)
        return code

    log("录像开始：out-dir=" + str(out_dir))
    log(f"前台窗口（录制前）：hwnd={fg_before.get('hwnd')} "
        f"title={fg_before.get('title')!r}")

    # 清掉可能残留的上一轮产物（.ready 必须清，否则 run_all 会误以为已就绪）
    for stale in (out_dir / ".ready",):
        try:
            stale.unlink(missing_ok=True)
        except Exception:  # noqa: BLE001
            pass
    if frames_dir.exists():
        shutil.rmtree(frames_dir, ignore_errors=True)
        log("已清理上次残留的 frames 目录")

    # 依赖检查：缺 pillow / 非 Windows / 缺 ffmpeg 都是「环境没能力」→ SKIP
    if Image is None:
        notes.append(f"缺 pillow：解释器 {sys.executable} 里没有 PIL，无法抓帧/出 poster")
        return finish("SKIP", "", 1)
    if not IS_WINDOWS:
        notes.append("非 Windows 平台：PrintWindow 不可用")
        return finish("SKIP", "", 1)

    ff = _ffmpeg_info()
    res["ffmpeg"] = ff.get("exe") or ""
    log(f"ffmpeg：{ff.get('exe') or '（未找到）'} [{ff.get('source') or '-'}] "
        f"{ff.get('version') or ''}")
    if not ff["ok"]:
        notes.append(
            "没有可用 ffmpeg：装 imageio-ffmpeg（pip install imageio-ffmpeg），"
            "或用环境变量 ZHUO_E2E_FFMPEG / skill.config.json 的 video.ffmpeg 指定")
        return finish("SKIP", "", 1)

    # 目标窗口
    try:
        rx = _compile_re(args.window_re)
    except re.error as err:  # 主入口已校验，这里是双保险
        notes.append(f"--window-re 正则非法：{err}")
        return finish("FAIL", "error", 1)
    matched = _enum_top_windows(rx) if rx is not None else _enum_top_windows(None)
    selected = _select_window(matched, args.hwnd, args.found_index)
    if selected is None:
        notes.append(
            f"没有匹配窗口：--window-re {args.window_re!r} 命中 {len(matched)} 个，"
            f"--hwnd={args.hwnd}；客户端是否已启动？")
        log(f"没有匹配窗口（命中 {len(matched)} 个）")
        return finish("FAIL", "error", 1)

    hwnd = int(selected["hwnd"])
    title = str(selected["title"])
    res["window"] = {"hwnd": hwnd, "title": title, "rect": list(selected["rect"])}
    log(f"目标窗口：hwnd={hwnd} title={title!r} rect={selected['rect']} "
        f"minimized={selected['minimized']} pid={selected['pid']}")
    if len(matched) > 1:
        log(f"正则命中 {len(matched)} 个窗口，取 found-index={args.found_index}：{title!r}")

    # 裁剪：auto 时优先看现场数据的功能类型（移动事务裁左侧 1/4，其余只去顶部）；
    # 没有现场数据就按 top。也可显式 off/top/mobile/JSON。
    crop_raw = getattr(args, "crop", "auto")
    if str(crop_raw).strip().lower() == "auto" and site_ctx.get("cropMode"):
        crop_raw = str(site_ctx.get("cropMode"))
        notes.append(f"按现场功能类型（{site_ctx.get('kindLabel') or site_ctx.get('kind') or '-'}）"
                     f"选择裁剪 {crop_raw}")
    try:
        crop_spec = _parse_crop_spec(crop_raw)
    except ValueError as err:
        notes.append(str(err))
        log(f"录像裁剪参数非法：{err}")
        return finish("FAIL", "error", 1)
    res["crop"] = dict(crop_spec)
    log(f"录像裁剪：mode={crop_spec.get('mode')} "
        f"left={crop_spec.get('left')} top={crop_spec.get('top')} "
        f"right={crop_spec.get('right')} bottom={crop_spec.get('bottom')}")

    if selected["minimized"]:
        notes.append("录制开始时目标窗口已最小化：用 SW_SHOWNOACTIVATE 还原"
                     "（不激活、不切前台，PrintWindow 需要窗口真实渲染）")
        log("窗口最小化：SW_SHOWNOACTIVATE 还原（不激活）")
        try:
            _USER32.ShowWindow(hwnd, SW_SHOWNOACTIVATE)
        except Exception as err:  # noqa: BLE001
            log(f"还原窗口失败：{err}")
        deadline = time.time() + 2.0
        while time.time() < deadline and _is_minimized(hwnd):
            time.sleep(0.05)
        if _is_minimized(hwnd):
            notes.append("窗口仍处于最小化，无法后台抓帧")
            return finish("FAIL", "window-lost", 1)

    # 启动抓帧线程
    frames_dir.mkdir(parents=True, exist_ok=True)

    def _on_signal(signum, _frame):
        # 信号处理器在别处可能持锁，这里只做无锁赋值（Event 本身线程安全）
        if not state.stop.is_set():
            state.stop_reason = "interrupt"
            state.stop_detail = f"收到信号 {signum}"
            state.stop.set()

    _install_signal_handlers(_on_signal)
    # 开录信号：ui_run 在数据/UI/试用填写都通过后写 <run>/video/.start。
    # 在信号出现前不抓帧，避免把页面加载、容器解析、试用填写录进正式视频。
    start_file = Path(args.start_file) if getattr(args, "start_file", "") else None
    stop_file = Path(args.stop_file) if getattr(args, "stop_file", "") else None
    if start_file is not None:
        wait_sec = max(0.1, float(getattr(args, "ready_timeout", 300) or 300))
        wait_started = time.time()
        log(f"等待 UI 开录信号：{start_file}（≤{wait_sec:.0f}s；数据/UI/试用填写通过后才写）")
        while not start_file.exists():
            if state.stop.is_set():
                notes.append("等待开录信号期间收到停止信号：未抓帧，录像跳过")
                return finish("SKIP", "stop-before-start", 0)
            if stop_file is not None and stop_file.exists():
                notes.append("UI 未发出开录信号（已收到停止信号）：录像跳过")
                return finish("SKIP", "stop-before-start", 0)
            if time.time() >= wait_started + wait_sec:
                notes.append(
                    f"等待开录信号超时（{wait_sec:.0f}s）：数据/UI/试用填写未就绪，未抓帧")
                return finish("SKIP", "start-timeout", 0)
            time.sleep(0.1)
        res["startWaitedMs"] = int((time.time() - wait_started) * 1000)
        log(f"收到开录信号：开始抓帧（等待 {res['startWaitedMs']}ms）")
    started_wall = time.time()
    thread = threading.Thread(
        target=_capture_loop,
        args=(hwnd, frames_dir, args.fps, args.max_width, state, log, crop_spec),
        name="video-capture",
        daemon=True,
    )
    thread.start()
    log(f"抓帧线程启动：目标 {args.fps}fps、max-width={args.max_width}、"
        f"首帧等待 ≤{args.start_timeout}s")

    deadline = time.time() + max(0.1, float(args.start_timeout))
    while time.time() < deadline:
        if state.first_frame.is_set():
            break
        if state.stop.is_set() or state.finished.is_set():
            break
        time.sleep(0.05)
    if not state.first_frame.is_set():
        detail = state.stop_detail or state.last_error or "首帧未抓到"
        notes.append(f"首帧超时/失败（≤{args.start_timeout}s）：{detail}")
        state.request_stop(state.stop_reason or "error", detail)
        thread.join(15)
        return finish("FAIL", state.stop_reason or "error", 1)

    # .ready：首帧抓到后写，run_all 靠它知道录像已在出画
    ready = {
        "hwnd": hwnd,
        "title": title,
        "width": int(state.size[0]),
        "height": int(state.size[1]),
        "ffmpeg": ff.get("exe") or "",
        "startedAt": res["startedAt"],
        "firstFrameAt": res.get("firstFrameAt") or "",
        "firstFrameEpoch": res.get("firstFrameEpoch") or 0.0,
        "pid": os.getpid(),
        "fps": int(args.fps),
        "crop": dict(crop_spec),
        "cropPixels": list(state.crop_rect) if state.crop_rect else [],
    }
    try:
        _save_json_obj(out_dir / ".ready", ready)
        log(f"已写 .ready：{ready['width']}x{ready['height']} hwnd={hwnd}")
    except Exception as err:  # noqa: BLE001
        notes.append(f"写 .ready 失败：{err}")
        state.request_stop("error", "写 .ready 失败")
        thread.join(15)
        return finish("FAIL", "error", 1)

    # 主线程控制：stop-file / 最大时长 / 线程异常 / 信号
    stop_file = Path(args.stop_file) if args.stop_file else None
    reason = ""
    last_log_t = time.monotonic()
    last_frames = state.frames
    try:
        while True:
            if state.stop.is_set():
                reason = state.stop_reason or "error"
                break
            if stop_file is not None and stop_file.exists():
                reason = "stop-file"
                break
            if time.time() - started_wall >= float(args.max_seconds):
                reason = "max-seconds"
                break
            if state.finished.is_set():
                reason = state.stop_reason or "error"
                break
            now = time.monotonic()
            if now - last_log_t >= LOG_INTERVAL:
                elapsed = max(1e-6, now - last_log_t)
                inst = (state.frames - last_frames) / elapsed
                log(f"progress frame={state.frames} instFps={inst:.2f} "
                    f"fail={state.failures} elapsed={time.time() - started_wall:.1f}s")
                last_log_t = now
                last_frames = state.frames
            time.sleep(POLL_INTERVAL)
    except KeyboardInterrupt:
        reason = "interrupt"
        state.request_stop("interrupt", "KeyboardInterrupt")
    state.request_stop(reason or "error")
    thread.join(20)
    if thread.is_alive():
        notes.append("抓帧线程 20s 内未退出（daemon 线程，进程退出时一并结束）")
    log(f"停止抓帧：stopReason={reason}")
    if state.stop_detail and state.stop_detail not in notes:
        notes.append(state.stop_detail)

    # 统计：帧数 / 真实时长（首帧到末帧）
    times = list(state.frame_times)
    frames = len(times)
    span = (times[-1] - times[0]) if frames >= 2 else 0.0
    res["frames"] = frames
    res["durationMs"] = int(round(span * 1000))
    res["fpsEffective"] = round(frames / span, 2) if span > 0 else 0.0
    if state.size:
        res["width"], res["height"] = int(state.size[0]), int(state.size[1])
    if state.first_flags is not None:
        res["captureMethod"] = f"PrintWindow(flags={state.first_flags})"
    if frames == 0:
        notes.append("没有抓到任何帧")
        return finish("FAIL", reason or "error", 1)

    # 编码：-framerate = frames / 真实时长，保证播放时长 ≈ 真实时长
    rate = frames / span if span > 0 else float(args.fps)
    rate = max(0.1, min(60.0, rate))
    out_mp4 = out_dir / "recording.mp4"
    log(f"编码：frames={frames} 真实时长={span:.3f}s -> -framerate {rate:.3f}"
        f"（播放时长≈{frames / rate:.2f}s）")
    ok, detail = _encode_video(ff["exe"], frames_dir, out_mp4, rate, log)
    if not ok:
        notes.append(f"ffmpeg 编码失败：{detail}")
        return finish("FAIL", "error", 1)
    try:
        size_bytes = out_mp4.stat().st_size
    except OSError:
        size_bytes = 0
    res["bytes"] = size_bytes
    res["videoPath"] = str(out_mp4)
    res["file"] = _rel_path(out_mp4, run_root)

    # poster：中间帧，宽 ≤ 960
    poster_path = out_dir / "poster.png"
    mid = max(1, frames // 2)
    p_ok, p_detail = _make_poster(frames_dir / f"f{mid:06d}.jpg", poster_path)
    if not p_ok:
        notes.append(f"poster 生成失败：{p_detail}")
        return finish("FAIL", "error", 1)
    res["posterPath"] = str(poster_path)
    res["poster"] = _rel_path(poster_path, run_root)
    log(f"poster：{poster_path.name}（来自第 {mid} 帧）")

    # 帧目录默认删掉，--keep-frames 保留
    if args.keep_frames:
        notes.append(f"帧目录已保留：{frames_dir}")
    else:
        shutil.rmtree(frames_dir, ignore_errors=True)

    # 录完自动增强在 finish() 里做（要先落盘 video-result.json 供配音脚本读尺寸/时长）。

    if reason in ("error", "window-lost", "interrupt"):
        notes.append(f"录像未完整结束：stopReason={reason}")
        return finish("FAIL", reason, 1)
    return finish("PASS", reason, 0)


def cmd_snapshot(args) -> int:
    """将已核验测试客户端中的一个窗口保存为 PNG。"""
    import io
    import orbit_smoke as smoke

    candidates = [(window, env) for window, env, confidence, stage in smoke.test_windows()
                  if env == args.env and stage == "test" and confidence == "high"
                  and (args.main_hwnd is None or window["hwnd"] == args.main_hwnd)]
    if len(candidates) != 1:
        print(f"[FAIL] 截图需要唯一可核验的测试主窗，当前匹配 {len(candidates)} 个")
        return 1
    client = smoke.Client(*candidates[0])
    hwnd = args.hwnd or client.hwnd
    try:
        client.validate()
        if hwnd not in smoke.drive._proc_windows(client.pid):
            raise RuntimeError("截图窗口不属于已核验测试客户端，或当前不可见")
        previous = _set_thread_dpi_unaware()
        try:
            img, _, _ = _grab_window(hwnd)
        finally:
            _restore_thread_dpi(previous)
        out = Path(args.out).resolve()
        if out.suffix.lower() != ".png":
            raise ValueError("截图路径必须以 .png 结尾")
        buf = io.BytesIO()
        img.save(buf, format="PNG")
        out.parent.mkdir(parents=True, exist_ok=True)
        with out.open("xb") as f:
            f.write(buf.getvalue())
    except (OSError, RuntimeError, ValueError) as error:
        print(f"[FAIL] 截图失败：{error}")
        return 1
    print(f"[OK] 截图 {img.width}x{img.height} {out}")
    return 0


# ---------------------------------------------------------------- CLI
def _build_parser() -> argparse.ArgumentParser:
    ap = argparse.ArgumentParser(
        prog="video_capture.py",
        description="zhuo-e2e-test 录像阶段：后台 PrintWindow 抓帧 + ffmpeg 编码 MP4（不切前台）",
        formatter_class=argparse.RawDescriptionHelpFormatter,
    )
    sub = ap.add_subparsers(dest="cmd", required=True, metavar="{probe,record,snapshot}")

    p = sub.add_parser("probe", help="自检：窗口列表 / ffmpeg / PrintWindow 抓帧；输出 JSON")
    p.add_argument("--window-re", default=DEFAULT_WINDOW_RE,
                   help=f"窗口标题正则（默认 {DEFAULT_WINDOW_RE!r}）")
    p.add_argument("--hwnd", type=int, default=None, help="直接指定窗口句柄")
    p.add_argument("--json", action="store_true", help="输出单行 JSON（便于管道/脚本读取）")

    snap = sub.add_parser("snapshot", help="核验测试环境后后台保存 PNG 截图")
    snap.add_argument("--env", required=True, help="测试环境名称")
    snap.add_argument("--out", required=True, help="新建 PNG 文件的路径")
    snap.add_argument("--main-hwnd", type=int, help="多开时指定测试主窗口句柄")
    snap.add_argument("--hwnd", type=int, help="默认主窗口，也可指定同进程的可见弹窗")

    r = sub.add_parser("record", help="后台录一段 MP4（PrintWindow 抓帧，不切前台）")
    r.add_argument("--window-re", default=DEFAULT_WINDOW_RE,
                   help=f"窗口标题正则（默认 {DEFAULT_WINDOW_RE!r}）")
    r.add_argument("--hwnd", type=int, default=None, help="直接指定窗口句柄（优先于 --window-re）")
    r.add_argument("--found-index", type=int, default=0,
                   help="正则命中多个窗口时取第几个（默认 0，支持负数从后往前）")
    r.add_argument("--out-dir", default=None,
                   help="输出目录，约定 <run>/video；单开时可省略（默认 <runsDir>/<时间戳>-video）")
    r.add_argument("--fps", type=int, default=8, help="目标帧率 1..30（默认 8）")
    r.add_argument("--seconds", type=float, default=None,
                   help="单开录像：录多少秒后自动停（= --max-seconds 的简写）")
    r.add_argument("--max-seconds", type=float, default=600, help="最长录制秒数（默认 600）")
    r.add_argument("--max-width", type=int, default=1280,
                   help="帧等比缩到这个宽度（只缩不放，默认 1280）")
    r.add_argument("--crop", default="auto",
                   help="裁剪：auto（默认；run_all 按 PluginFileName 判类型，单开时等于 top）"
                        " / off / top（只去顶部工具栏）/ mobile / "
                        'JSON {"left":0,"top":0.17,"right":0.25,"bottom":1}（分数坐标）')
    r.add_argument("--stop-file", default="",
                   help="每 0.2s 轮询，文件出现即优雅收尾（run_all 用这个收）")
    r.add_argument("--start-file", default="",
                   help="等待该文件出现后再开始抓帧（ui_run 数据/UI/试用填写都通过后写）")
    r.add_argument("--ready-timeout", type=float, default=300,
                   help="等待开录信号的最长秒数（默认 300）；超时判 SKIP，不抓帧")
    r.add_argument("--keep-frames", action="store_true", help="编码后保留 frames 目录")
    r.add_argument("--start-timeout", type=float, default=20,
                   help="首帧最多等多久（秒，默认 20），等不到就 FAIL")
    r.add_argument("--site-context", default="",
                   help="现场数据 site-context.json：按功能类型决定裁剪、供片头解说")
    r.add_argument("--narrate-script", default="",
                   help="解说稿 json：录完自动做配音/字幕/高亮，出 recording-narrated.mp4")
    r.add_argument("--no-voice", action="store_true",
                   help="配合 --narrate-script：只出字幕，不做中文配音")
    return ap


def _validate_args(args) -> int:
    """参数范围校验：返回 0 通过，否则 2。正则非法同样算用法错。"""
    if args.cmd == "snapshot":
        return 0
    try:
        _compile_re(args.window_re)
    except re.error as err:
        return _usage_error(f"--window-re 不是合法正则：{err}")
    if args.cmd == "probe":
        return 0
    if not 1 <= int(args.fps) <= 30:
        return _usage_error("--fps 必须在 1..30")
    if getattr(args, "seconds", None) is not None and float(args.seconds) <= 0:
        return _usage_error("--seconds 必须 > 0")
    if int(args.max_width) < 16:
        return _usage_error("--max-width 至少 16")
    if float(args.max_seconds) <= 0:
        return _usage_error("--max-seconds 必须 > 0")
    if float(args.start_timeout) < 0:
        return _usage_error("--start-timeout 必须 >= 0")
    if float(getattr(args, "ready_timeout", 0) or 0) < 0:
        return _usage_error("--ready-timeout 必须 >= 0")
    try:
        _parse_crop_spec(getattr(args, "crop", "auto"))
    except ValueError as err:
        return _usage_error(str(err))
    return 0


def main(argv=None) -> int:
    try:  # Windows 控制台默认 GBK，中文/特殊符号会 UnicodeEncodeError
        sys.stdout.reconfigure(encoding="utf-8")
        sys.stderr.reconfigure(encoding="utf-8")
    except Exception:  # noqa: BLE001
        pass
    args = _build_parser().parse_args(argv)
    bad = _validate_args(args)
    if bad:
        return bad
    if args.cmd == "probe":
        return cmd_probe(args)
    if args.cmd == "snapshot":
        return cmd_snapshot(args)
    if getattr(args, "seconds", None) is not None:
        args.max_seconds = float(args.seconds)   # 单开录像：--seconds 是 --max-seconds 的简写
    return cmd_record(args)


if __name__ == "__main__":
    raise SystemExit(main())
