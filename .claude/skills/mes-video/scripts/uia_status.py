# -*- coding: utf-8 -*-
"""UIA 读 OrBit 客户端状态栏右下角的「IP(库名)」。

为什么走 UIA：状态栏是 WinForms `StatusStrip`，里面的项是 `ToolStripStatusLabel`，
纯绘制、没有子 HWND —— `WM_GETTEXT` 只回控件名 `StatusStrip`，MSAA 也只暴露 1 个无名 child。
UIA 的 `CurrentName` 才拿得到真实文本，是唯一准确的「这个窗口连哪个库」。

实现：ctypes 直调 `UIAutomationCore.dll`，不依赖 comtypes / pywin32 / .NET。

命令行
    python -I uia_status.py <hwnd>          # 打印 {"text","ip","db"}
    python -I uia_status.py <hwnd> --dump   # 顺便打印同窗口文本类控件的候选名
"""
from __future__ import annotations

import ctypes
import json
import re
import sys
from ctypes import POINTER, Structure, byref, c_int, c_long, c_ulong, c_void_p, WINFUNCTYPE

CLSID_CUIAutomation = (0xFF48DBA4, 0x60EF, 0x4201, (0xAA, 0x87, 0x54, 0x10, 0x3E, 0xEF, 0x59, 0x4E))
IID_IUIAutomation = (0x30CBE57D, 0xD9D0, 0x452A, (0xAB, 0x13, 0x7A, 0xC5, 0xAC, 0x48, 0x25, 0xEE))

TREE_SCOPE_DESCENDANTS = 4
UIA_TEXT_CONTROL_TYPE = 50020

STATUS_RE = re.compile(r"^\s*(\d{1,3}(?:\.\d{1,3}){3})\s*\(([^)]+)\)\s*$")
IP_ANY_RE = re.compile(r"\d{1,3}(?:\.\d{1,3}){3}")

# IUIAutomation / IUIAutomationElement / IUIAutomationElementArray 的 vtable 序号
# （IUnknown 占 0..2）
VT_UIA_ELEMENT_FROM_HANDLE = 6
VT_UIA_CREATE_TRUE_CONDITION = 21
VT_ELEM_FIND_ALL = 6
VT_ELEM_GET_CONTROL_TYPE = 21
VT_ELEM_GET_NAME = 23
VT_ARR_GET_LENGTH = 3
VT_ARR_GET_ELEMENT = 4


class GUID(Structure):
    _fields_ = [("Data1", c_ulong), ("Data2", ctypes.c_ushort),
                ("Data3", ctypes.c_ushort), ("Data4", ctypes.c_ubyte * 8)]

    def __init__(self, spec):
        a, b, c, d = spec
        super().__init__(a, b, c)
        for i, v in enumerate(d):
            self.Data4[i] = v


def _vtable(p):
    return ctypes.cast(p, POINTER(POINTER(c_void_p)))[0]


def _call(p, idx, restype, argtypes, *args):
    fn = WINFUNCTYPE(restype, c_void_p, *argtypes)(_vtable(p)[idx])
    return fn(p, *args)


def _bstr(p):
    if not p or not p.value:
        return ""
    try:
        return ctypes.wstring_at(p.value)
    finally:
        ctypes.oledll.oleaut32.SysFreeString(p)


class _Uia:
    """一次 UIA 会话：CoCreateInstance + ElementFromHandle。"""

    def __init__(self, hwnd: int):
        ole32 = ctypes.oledll.ole32
        oleaut32 = ctypes.oledll.oleaut32
        ole32.CoInitializeEx.argtypes = [c_void_p, c_ulong]
        ole32.CoInitializeEx.restype = c_long
        ole32.CoCreateInstance.argtypes = [POINTER(GUID), c_void_p, c_ulong,
                                           POINTER(GUID), POINTER(c_void_p)]
        ole32.CoCreateInstance.restype = c_long
        oleaut32.SysFreeString.argtypes = [c_void_p]
        oleaut32.SysFreeString.restype = None

        ole32.CoInitializeEx(None, 0x0)  # MTA
        self.p_uia = c_void_p()
        hr = ole32.CoCreateInstance(byref(GUID(CLSID_CUIAutomation)), None, 1,
                                    byref(GUID(IID_IUIAutomation)), byref(self.p_uia))
        if hr != 0 or not self.p_uia.value:
            raise OSError(f"CoCreateInstance(CUIAutomation) hr=0x{hr & 0xFFFFFFFF:08X}")
        self.elem = c_void_p()
        hr = _call(self.p_uia, VT_UIA_ELEMENT_FROM_HANDLE, c_long,
                   [ctypes.c_void_p, POINTER(c_void_p)], c_void_p(int(hwnd)), byref(self.elem))
        if hr != 0 or not self.elem.value:
            raise OSError(f"ElementFromHandle({hwnd}) hr=0x{hr & 0xFFFFFFFF:08X}")

    def find_all(self) -> list:
        cond = c_void_p()
        _call(self.p_uia, VT_UIA_CREATE_TRUE_CONDITION, c_long, [POINTER(c_void_p)], byref(cond))
        arr = c_void_p()
        hr = _call(self.elem, VT_ELEM_FIND_ALL, c_long,
                   [c_int, c_void_p, POINTER(c_void_p)], TREE_SCOPE_DESCENDANTS, cond, byref(arr))
        if hr != 0 or not arr.value:
            return []
        n = c_int(0)
        _call(arr, VT_ARR_GET_LENGTH, c_long, [POINTER(c_int)], byref(n))
        out = []
        for i in range(max(0, n.value)):
            e = c_void_p()
            if _call(arr, VT_ARR_GET_ELEMENT, c_long, [c_int, POINTER(c_void_p)],
                     i, byref(e)) != 0 or not e.value:
                continue
            name = c_void_p()
            if _call(e, VT_ELEM_GET_NAME, c_long, [POINTER(c_void_p)], byref(name)) != 0:
                continue
            txt = _bstr(name)
            if not txt:
                continue
            ctype = c_int(0)
            _call(e, VT_ELEM_GET_CONTROL_TYPE, c_long, [POINTER(c_int)], byref(ctype))
            out.append({"name": txt, "type": ctype.value})
        return out


def read_status_bar(hwnd: int, max_elements: int = 8000) -> dict:
    """读窗口状态栏的 `IP(库名)`。

    返回 {"text","ip","db"}；读不到返回空值（不抛异常，调用方决定怎么降级）。
    """
    empty = {"text": "", "ip": "", "db": ""}
    try:
        ui = _Uia(hwnd)
        items = ui.find_all()
    except Exception:  # noqa: BLE001
        return empty
    for it in items[:max_elements]:
        m = STATUS_RE.match(it["name"])
        if not m:
            continue
        if it["type"] not in (UIA_TEXT_CONTROL_TYPE, 0):
            continue
        return {"text": it["name"].strip(), "ip": m.group(1), "db": m.group(2).strip()}
    return empty


def dump_texts(hwnd: int, max_elements: int = 8000) -> list:
    try:
        items = _Uia(hwnd).find_all()
    except Exception:  # noqa: BLE001
        return []
    return [it["name"] for it in items[:max_elements] if it["type"] == UIA_TEXT_CONTROL_TYPE]


def main(argv: list) -> int:
    try:
        sys.stdout.reconfigure(encoding="utf-8")
    except Exception:  # noqa: BLE001
        pass
    if len(argv) < 2:
        print(__doc__)
        return 2
    hwnd = int(argv[1], 0)
    out = read_status_bar(hwnd)
    if "--dump" in argv:
        out["texts"] = dump_texts(hwnd)[:60]
    print(json.dumps(out, ensure_ascii=False))
    return 0 if out["ip"] else 1


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
