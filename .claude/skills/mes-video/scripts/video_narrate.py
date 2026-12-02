# -*- coding: utf-8 -*-
"""给录像加：控件高亮 + 字幕 + 中文配音。

两种输入，可同时给（同时给时两路字幕合并，按时间轴去重）：

1) **手写解说稿**（OrBitMES 的主用法）
       --script notes.json
   解说稿是自己写的，字段少、格式松：
       {
         "title": "CKD装箱扫描 操作演示",
         "intro": "正在演示：CKD装箱扫描(越南)（移动事务）",
         "outro": "演示结束。",
         "cues": [
           {"text": "扫描包装条码", "voice": "扫描包装条码", "at": 1.0,
            "duration": 3.0, "highlight": [0.05, 0.30, 0.45, 0.40]}
         ]
       }
   - at/duration 缺省就自动排：首条 0.5 秒起，每条按 duration 往后接；
   - highlight 是 0..1 的比例坐标（相对裁剪后的画面），缺省不高亮；
   - voice 缺省念 text，写空串表示这条只上字幕不出声。

2) **e2e 计划产物**（上游 wxbot 的用法，本仓库没有这条流水线，保留兼容）
       --run <runDir>
   需要 run 目录里的 video/video-result.json、ui/steps-progress.jsonl、
   ui/ui-result.json、plan.effective.json。

现场数据（site-context.json，放在录像目录里）提供片头文案和控件清单，
由 site_context.py 从 MES 元数据查出来。

输出（录像目录下）：
    recording-narrated.mp4       成片（原始 recording.mp4 不动）
    narration.ass                字幕 + 高亮框（libass）
    narration.srt                外挂字幕
    narration.wav                配音（SAPI 可用时）
    narration-result.json        本次增强的结果/降级原因
    step-timeline.json           时间轴与控件矩形（取证）

用法：
    python video_narrate.py --video-dir var/video/20261130-114233-video --script notes.json
    python video_narrate.py --run <runDir> --no-voice

设计原则：
- 失败只降级，不让录像失败：没有 SAPI 就只出字幕/高亮；没有 libass 就不烧字幕。
- 不覆盖原始录像；产物与原始录像并列。
- 高亮用 ASS 矢量绘图而不是上百个 drawbox，避免 Windows 命令行长度限制。
"""
from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
import tempfile
import wave
from datetime import datetime
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import skill_config as SC  # noqa: E402

VIDEO_DIR = "video"
SR = 16000
OUTRO_PAD = 3.0
MIN_HIGHLIGHT = 1.0
# 配音只讲“人看得懂的动作”，截图/等待/重建索引属于内部动作，不进字幕也不进语音。
INTERNAL_ACTIONS = {"screenshot", "wait", "refresh_index"}
# 同一时刻既有动作字幕又有断言结果时，保留信息量更大的结果字幕。
MIN_CUE = 0.6
# 控件 aid → 人读的中文名。高亮框/字幕只显示这里认识的控件；
# 查不到就退回「动作」本身，绝不把 txt_/btn_/cbo_ 这类英文 aid 暴露到画面里。
TARGET_LABELS = {
    # 裸字段名（部分计划的 target 不带前缀）
    "AID_PARAM": "参数",
    "BeginDate": "开始日期",
    "BurnDeviceNo": "烧录设备号",
    "BurnResult": "烧录结果",
    "EndDate": "结束日期",
    "ItemValue": "输入值",
    "LotSN": "批次号",
    "MLotSN": "物料批号",
    "MOName": "工单号",
    "MOQtyRequired": "需求数量",
    "NGReason": "不良原因",
    "Operator": "操作员",
    "OrderName": "订单号",
    "PersonNumber": "工号",
    "PositionNumber": "工位",
    "ProductName": "产品",
    "ScanSN": "扫描条码",
    "SecondHandICSN": "二手 IC 条码",
    "Side": "面别",
    "WorkcenterName": "线体",
    "txtMessagebox": "日志",
    # txt_
    "txt_MOName": "工单号",
    "txt_Operator": "操作员",
    "txt_PositionNumber": "工位",
    "txt_PersonNumber": "工号",
    "txt_MLotSN": "物料批号",
    "txt_MLotQty": "物料批数量",
    "txt_ProductName": "产品",
    "txt_MOQtyquired": "需求数量",
    "txt_OperatorMode": "操作模式",
    "txt_WorkCentername": "线体",
    "txt_Qnty": "入库数量",
    "txt_CheckQty": "检验数量",
    "txt_CombineLotSN": "合并批号",
    "txt_DeliveryNote": "送货单号",
    "txt_ExpectDeliveryQty": "预计送货数量",
    "txt_InputNumber": "输入数量",
    "txt_SplitLotSN": "拆分批号",
    "txt_SplitQty": "拆分数量",
    "txt_XMDeliveryOrderOrZLHH": "送货单/指令号",
    # cbo_
    "cbo_CheckDefect": "检验不良",
    "cbo_CheckObj": "检验对象",
    "cbo_CheckResult": "检验结果",
    "cbo_PCNChange": "PCN 变更",
    "cbo_WorkShop": "车间",
    "cbo_WorkcenterName": "线体",
    # btn_ / 其它
    "btn_AlreadyCancelSN": "取消按钮",
    "btn_BtnClear": "清除按钮",
    "btn_DIPInStock": "入库按钮",
    "btn_MLotSplit": "拆批按钮",
    "ultraButtonClose": "关闭按钮",
    "uGrid0": "表格",
}
ACTION_VERBS = {
    "set": "输入",
    "select": "选择",
    "press_enter": "回车确认",
    "assert_log": "校验日志",
    "assert_value": "校验",
    "assert_text": "校验",
    "assert_grid": "校验表格",
    "invoke": "点击",
    "wait": "等待",
}
# 页面日志常带 "17:52:38：" 前缀；念出来没意义，字幕里也占宽度。
_TS_PREFIX = re.compile(
    r"^\s*(?:\d{4}-\d{2}-\d{2}[ T])?\d{1,2}:\d{2}:\d{2}(?:[.,]\d+)?\s*[：:]\s*")


# ---------------------------------------------------------------- 基础 IO
def _load_json(path: Path):
    try:
        return json.loads(path.read_text(encoding="utf-8-sig"))
    except Exception:
        return None


def _save_json(path: Path, data) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding="utf-8")


def _parse_ts(text: str):
    value = str(text or "").strip()
    if not value:
        return None
    try:
        return datetime.fromisoformat(value)
    except Exception:
        try:
            return datetime.strptime(value, "%Y-%m-%d %H:%M:%S")
        except Exception:
            return None


def _epoch(text: str):
    dt = _parse_ts(text)
    return dt.timestamp() if dt else None


# ---------------------------------------------------------------- 纯函数
def ass_time(sec: float) -> str:
    """秒 → ASS 时间 H:MM:SS.cc。"""
    total = max(0.0, float(sec))
    hours = int(total // 3600)
    minutes = int((total % 3600) // 60)
    seconds = total % 60
    centis = int(round((seconds - int(seconds)) * 100))
    if centis >= 100:
        centis = 99
    return f"{hours}:{minutes:02d}:{int(seconds):02d}.{centis:02d}"


def srt_time(sec: float) -> str:
    total = max(0.0, float(sec))
    hours = int(total // 3600)
    minutes = int((total % 3600) // 60)
    seconds = int(total % 60)
    millis = int(round((total - int(total)) * 1000))
    if millis >= 1000:
        millis = 999
    return f"{hours:02d}:{minutes:02d}:{seconds:02d},{millis:03d}"


def escape_ass(text: str) -> str:
    """ASS 文本转义：花括号/反斜杠不能进正文，换行用 \\N。"""
    value = str(text or "")
    value = value.replace("\\", "／")
    value = value.replace("{", "（").replace("}", "）")
    value = value.replace("\r\n", "\n").replace("\r", "\n")
    value = value.replace("\n", "\\N")
    return value.strip()


def _smart_truncate(text: str, limit: int = 58) -> str:
    """按自然边界截断：优先在标点/右括号处收口，避免把批次号、控件名切一半。"""
    value = re.sub(r"\s+", " ", str(text or "")).strip()
    if len(value) <= limit:
        return value
    head = value[: max(1, limit - 1)]
    for sep in ("；", "。", "，", "]", "）", ")", " "):
        pos = head.rfind(sep)
        if pos >= max(8, limit // 2):
            head = head[:pos] if sep == " " else head[:pos + 1]
            break
    return head.rstrip() + "…"


def _truncate(text: str, limit: int = 58) -> str:
    return _smart_truncate(text, limit)


def map_rect_to_frame(target_rect, window_rect, crop: dict, video_w: int, video_h: int):
    """屏幕坐标 → 视频帧坐标。

    - targetRect/windowRect 都来自 ui_run 同一进程（物理像素），所以用「占窗口比例」
      换算，不需要单独 DPI 系数；
    - crop 是 0..1 的分数（video.crop / cropPixels 推导），先归一化再乘视频尺寸；
    - 越界或太小的框返回 None（宁可不高亮，也不画错位置）。
    """
    if not (isinstance(target_rect, (list, tuple)) and len(target_rect) >= 4):
        return None
    if not (isinstance(window_rect, (list, tuple)) and len(window_rect) >= 4):
        return None
    try:
        left, top, right, bottom = [float(v) for v in target_rect[:4]]
        wl, wt, wr, wb = [float(v) for v in window_rect[:4]]
    except (TypeError, ValueError):
        return None
    win_w = max(1.0, wr - wl)
    win_h = max(1.0, wb - wt)
    fx1 = (left - wl) / win_w
    fy1 = (top - wt) / win_h
    fx2 = (right - wl) / win_w
    fy2 = (bottom - wt) / win_h
    crop = crop if isinstance(crop, dict) else {}
    cl = float(crop.get("left", 0.0) or 0.0)
    ct = float(crop.get("top", 0.0) or 0.0)
    cr = float(crop.get("right", 1.0) or 1.0)
    cb = float(crop.get("bottom", 1.0) or 1.0)
    span_x = max(1e-6, cr - cl)
    span_y = max(1e-6, cb - ct)
    x1 = int(round((fx1 - cl) / span_x * video_w))
    y1 = int(round((fy1 - ct) / span_y * video_h))
    x2 = int(round((fx2 - cl) / span_x * video_w))
    y2 = int(round((fy2 - ct) / span_y * video_h))
    x1 = max(0, min(video_w, x1))
    x2 = max(0, min(video_w, x2))
    y1 = max(0, min(video_h, y1))
    y2 = max(0, min(video_h, y2))
    if x2 - x1 < 4 or y2 - y1 < 4:
        return None
    return [x1, y1, x2, y2]


def _ratio_rect_to_frame(rect, video_w: int, video_h: int):
    """手写稿里的比例高亮框（0..1）→ 帧像素坐标。给的不是 0..1 就判无效。"""
    if not (isinstance(rect, (list, tuple)) and len(rect) >= 4):
        return None
    try:
        vals = [float(v) for v in rect[:4]]
    except (TypeError, ValueError):
        return None
    if any(v < 0.0 or v > 1.0 for v in vals):
        return None
    x1, y1, x2, y2 = vals
    if x2 <= x1 or y2 <= y1:
        return None
    return [int(round(x1 * video_w)), int(round(y1 * video_h)),
            int(round(x2 * video_w)), int(round(y2 * video_h))]


def _action_of(step: dict) -> str:
    return str((step or {}).get("action") or "").strip().lower()


def _is_internal(step: dict) -> bool:
    """截图/等待/重建索引是流水线内部动作，不是用户能理解的测试步骤。"""
    return _action_of(step) in INTERNAL_ACTIONS


def _target_label(step: dict) -> str:
    """控件的人读中文名；认不出就返回空串，不把英文 aid 带进字幕/高亮。"""
    for key in ("aid", "target", "name"):
        raw = str((step or {}).get(key) or "").strip()
        if not raw:
            continue
        if raw in TARGET_LABELS:
            return TARGET_LABELS[raw]
        # plan 里也见过 "invoke btn_DIPInStock" 这种 name 形式
        for part in raw.split():
            if part in TARGET_LABELS:
                return TARGET_LABELS[part]
        return ""
    return ""


def _action_verb(step: dict) -> str:
    """动作的中文说法；未知动作也不要漏英文到画面里。"""
    action = _action_of(step)
    if action == "set" and step.get("clear"):
        return "清空"
    verb = ACTION_VERBS.get(action)
    if verb:
        return verb
    return action if re.search(r"[一-鿿]", action) else "操作"


def _step_label(index: int, step: dict) -> str:
    """把人看的步骤翻成人话；内部动作由调用方跳过，不在这里念。"""
    step = step or {}
    note = str(step.get("note") or "").strip()
    if note:
        return note
    action = _action_of(step)
    target = _target_label(step)
    value = str(step.get("value") or "").strip()
    if action in ("set", "select"):
        verb = _action_verb(step)
        text = f"{verb}{target}" if target else verb
        return f"{text} {value}".strip() if value else text
    if action == "press_enter":
        return f"回车确认{target}" if target else "回车确认"
    if action == "assert_log":
        return "校验日志"
    if action in ("assert_value", "assert_text", "assert_grid"):
        return f"校验{target}" if target else "校验页面值"
    if action == "invoke":
        return f"点击{target}" if target else "点击按钮"
    verb = _action_verb(step)
    return f"{verb} {target}".strip() if target else verb


def _highlight_label(index: int, step: dict) -> str:
    """高亮框上方的小标签：中文动作 + 中文控件名，说明「这一步在动哪里」。

    只显示人能读懂的文案；控件名认不出来就只写动作（如「点击」），
    不出现 `invoke btn_DIPInStock` 这类英文内部标识。
    """
    note = str(step.get("note") or "").strip()
    action = _action_of(step)
    target = _target_label(step)
    if action == "assert_log":
        base = "校验日志"
    else:
        verb = _action_verb(step)
        base = f"{verb}{target}" if target else verb
    if note:
        return f"{note} · {base}" if base else note
    return base or f"第 {index} 步"


# ---------------------------------------------------------------- e2e 计划产物（上游兼容）
def group_cues(plan_steps: list, timeline: dict) -> list:
    """按 note 分组；没有 note 时按「到 assert_log 为止」分批。

    timeline: {index: {"start": sec, "end": sec, "status": ..., "actual": ...}}
    """
    steps = [s for s in (plan_steps or []) if isinstance(s, dict)]
    if not steps:
        return []
    has_note = any(str(s.get("note") or "").strip() for s in steps)
    groups = []
    current = None
    for index, step in enumerate(steps, 1):
        if index not in timeline:
            continue
        note = str(step.get("note") or "").strip()
        action = str(step.get("action") or "").strip().lower()
        start_new = current is None
        if not start_new and has_note and note and note != current["note"]:
            start_new = True
        if not start_new and not has_note and action == "assert_log":
            # 断言归入当前组，然后收口
            pass
        if start_new:
            current = {"note": note, "steps": [], "start": timeline[index]["start"],
                       "end": timeline[index]["end"]}
            groups.append(current)
        current["steps"].append(index)
        current["end"] = max(current["end"], timeline[index]["end"])
        if not has_note and action == "assert_log":
            current = None
    return groups


def _trivial_group(group: dict, plan_steps: list) -> bool:
    """只包含截图/等待/重建索引的组不值得单独配音。"""
    actions = set()
    for index in group.get("steps") or []:
        step = plan_steps[index - 1] if 0 < index <= len(plan_steps) else {}
        actions.add(_action_of(step))
    return bool(actions) and actions <= INTERNAL_ACTIONS


def _first_meaningful_step(group: dict, plan_steps: list):
    """组内第一个真正的人可读动作；跳过截图/等待/重建索引。"""
    for index in group.get("steps") or []:
        step = plan_steps[index - 1] if 0 < index <= len(plan_steps) else {}
        if not _is_internal(step):
            return index
    return None


def cue_text(group: dict, plan_steps: list, timeline: dict, labels: dict) -> str:
    note = str(group.get("note") or "").strip()
    label = str((labels or {}).get(note) or "").strip() if note else ""
    if label:
        return _smart_truncate(label, 48)
    index = _first_meaningful_step(group, plan_steps)
    if index is None:
        return ""
    first = plan_steps[index - 1] if 0 < index <= len(plan_steps) else {}
    # 断言结果单独一条字幕/配音，组字幕只讲这一步在做什么。
    return _smart_truncate(_step_label(index, first), 48)


def _strip_log_prefix(text: str) -> str:
    return _TS_PREFIX.sub("", str(text or "").strip()).strip()


def result_voice_text(step: dict, rec: dict, subtitle_text: str = "") -> str:
    """配音用的短句：字幕可以长，语音必须能在画面时间轴内念完。

    - 负向断言：只念「预期短语 + 通过」，不念日志时间戳和随机测试码；
    - 正控制：从实际日志里抽批次号，念成「批次 X 上料成功」；
    - 失败：只念「校验未通过」，细节留在字幕/报告里。
    """
    status = str((rec or {}).get("status") or "").strip().upper()
    role = str(step.get("role") or "").strip().lower()
    contains = str(step.get("contains") or step.get("value") or "").strip()
    actual = _strip_log_prefix((rec or {}).get("actual") or "")
    if status == "PASS":
        if role == "positive_control":
            match = re.search(r"(?:批号|批次)\s*[\[【]?([A-Za-z0-9_-]{4,})", actual)
            if match:
                return f"批次 {match.group(1)} 上料成功"
            return "正控制通过"
        return f"{contains}，通过" if contains else "通过"
    if status in ("FAIL", "ERROR", "TIMEOUT"):
        return "校验未通过"
    return "未执行"


def result_text(step: dict, rec: dict) -> str:
    """断言结果念「人话」：去掉日志时间戳；通过时直接复述页面提示，避免截断关键值。"""
    contains = str(step.get("contains") or step.get("value") or "").strip()
    actual = _strip_log_prefix((rec or {}).get("actual") or "")
    status = str((rec or {}).get("status") or "").strip().upper()
    role = str(step.get("role") or "").strip().lower()
    if status == "PASS":
        # 负向分支只念「预期短语 + 通过」，不要把整段日志和随机测试码念进视频；
        # 正控制保留实际提示，因为里面的批次号/产品才是关键证据。
        if contains and role != "positive_control":
            return _smart_truncate(f"{contains}，通过", 48)
        text = actual or contains
        if contains and text and contains not in text:
            text = f"{contains}：{text}"
        if text and not text.endswith("通过"):
            text = f"{text}，通过"
        return _smart_truncate(text or "通过", 84)
    if status in ("FAIL", "ERROR", "TIMEOUT"):
        parts = ["未通过"]
        if contains:
            parts.append(f"预期 {contains}")
        if actual:
            parts.append(f"实际 {actual}")
        return _smart_truncate("；".join(parts), 84)
    return _smart_truncate(actual or contains or "未执行", 84)


def _crop_fractions(video: dict, window_rect) -> dict:
    """优先用 video.crop 分数；没有就把 cropPixels 归一化成 0..1。"""
    crop = video.get("crop")
    if isinstance(crop, dict) and str(crop.get("mode") or "") not in ("", "off"):
        left = float(crop.get("left", 0.0) or 0.0)
        top = float(crop.get("top", 0.0) or 0.0)
        right = float(crop.get("right", 1.0) or 1.0)
        bottom = float(crop.get("bottom", 1.0) or 1.0)
        return {"left": left, "top": top, "right": right, "bottom": bottom}
    pixels = video.get("cropPixels")
    if isinstance(pixels, (list, tuple)) and len(pixels) >= 4 and isinstance(window_rect, (list, tuple)):
        try:
            wl, wt, wr, wb = [float(v) for v in window_rect[:4]]
            win_w = max(1.0, wr - wl)
            win_h = max(1.0, wb - wt)
            x0, y0, x1, y1 = [float(v) for v in pixels[:4]]
            return {"left": x0 / win_w, "top": y0 / win_h,
                    "right": x1 / win_w, "bottom": y1 / win_h}
        except Exception:
            pass
    return {"left": 0.0, "top": 0.0, "right": 1.0, "bottom": 1.0}


def build_ass(cues: list, highlights: list, width: int, height: int) -> str:
    """生成 ASS：字幕 + 高亮框。坐标按 PlayRes 1:1。"""
    width = max(2, int(width))
    height = max(2, int(height))
    sub_size = max(16, int(width / 50))
    hi_size = max(12, int(width / 95))
    margin_v = max(24, int(height / 14))
    lines = [
        "[Script Info]",
        "ScriptType: v4.00+",
        f"PlayResX: {width}",
        f"PlayResY: {height}",
        "WrapStyle: 0",
        "ScaledBorderAndShadow: yes",
        "",
        "[V4+ Styles]",
        "Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, "
        "Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, "
        "Shadow, Alignment, MarginL, MarginR, MarginV, Encoding",
        f"Style: Sub,Microsoft YaHei,{sub_size},&H00FFFFFF,&H00000000,&H00000000,&H80000000,0,0,0,0,"
        f"100,100,0,0,1,2,0,2,20,20,{margin_v},1",
        f"Style: Hi,Microsoft YaHei,{hi_size},&H0000FFFF,&H00000000,&H00000000,&H80000000,1,0,0,0,"
        "100,100,0,0,1,1,1,7,0,0,0,1",
        "",
        "[Events]",
        "Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text",
    ]
    for cue in cues:
        start = max(0.0, float(cue.get("start") or 0.0))
        end = max(start + 0.4, float(cue.get("end") or (start + 2.0)))
        text = escape_ass(str(cue.get("text") or ""))
        if text:
            lines.append(f"Dialogue: 0,{ass_time(start)},{ass_time(end)},Sub,,0,0,0,,{text}")
    for item in highlights:
        rect = item.get("rect") or []
        if len(rect) < 4:
            continue
        x1, y1, x2, y2 = [int(v) for v in rect[:4]]
        w = max(1, x2 - x1)
        h = max(1, y2 - y1)
        start = max(0.0, float(item.get("start") or 0.0))
        end = max(start + MIN_HIGHLIGHT, float(item.get("end") or (start + MIN_HIGHLIGHT)))
        # 透明填充 + 黄色描边；\p1 的坐标相对 \pos。
        draw = (f"{{\\an7\\pos({x1},{y1})\\p1\\bord3\\shad1\\1a&HFF&\\3c&H00FFFF&"
                f"\\4c&H000000&}}m 0 0 l {w} 0 l {w} {h} l 0 {h} l 0 0")
        lines.append(f"Dialogue: 3,{ass_time(start)},{ass_time(end)},Hi,,0,0,0,,{draw}")
        label = escape_ass(str(item.get("label") or ""))
        if label:
            ty = max(0, y1 - hi_size - 4)
            lines.append(
                f"Dialogue: 4,{ass_time(start)},{ass_time(end)},Hi,,0,0,0,,"
                f"{{\\an7\\pos({x1},{ty})\\bord1\\shad1\\1c&H00FFFF&}}{label}"
            )
    return "\n".join(lines) + "\n"


def build_srt(cues: list) -> str:
    lines = []
    for index, cue in enumerate(cues, 1):
        start = max(0.0, float(cue.get("start") or 0.0))
        end = max(start + 0.4, float(cue.get("end") or (start + 2.0)))
        text = str(cue.get("text") or "").replace("\\N", "\n").strip()
        if not text:
            continue
        lines += [str(index), f"{srt_time(start)} --> {srt_time(end)}", text, ""]
    return "\n".join(lines)


def _cue_priority(cue: dict) -> int:
    """同一时刻多条字幕的取舍：断言结果 > 动作说明 > 片头片尾。"""
    return {"result": 0, "action": 1, "summary": 2}.get(str(cue.get("kind") or ""), 1)


def _normalize_cues(cues: list, total_sec: float) -> list:
    """去重叠：保证 SRT/ASS 任意时刻最多一条字幕，且不超出成片时长。

    典型冲突：assert_log 与同组动作在同一秒开始（动作字幕从组首步取时间）。
    这时保留结果字幕，丢掉「输入工单号」这类动作字幕——结果字幕已经说明了动作。
    """
    items = []
    for cue in cues:
        text = str(cue.get("text") or "").strip()
        if not text:
            continue
        start = max(0.0, float(cue.get("start") or 0.0))
        end = max(start + MIN_CUE, float(cue.get("end") or (start + 2.0)))
        items.append({**cue, "start": start, "end": end, "text": text})
    items.sort(key=lambda c: (c["start"], _cue_priority(c)))

    kept = []
    for cue in items:
        if kept:
            prev = kept[-1]
            if cue["start"] < prev["end"] - 0.05:
                pv = bool(prev.get("voiced"))
                cv = bool(cue.get("voiced"))
                if pv and not cv:
                    # 有语音的字幕优先保留；无声字幕直接让位，不能把语音字幕截短。
                    continue
                if cv and not pv:
                    kept.pop()
                else:
                    same_start = abs(cue["start"] - prev["start"]) < 0.15
                    if same_start and _cue_priority(cue) < _cue_priority(prev):
                        kept[-1] = cue
                        continue
                    if same_start and _cue_priority(prev) < _cue_priority(cue):
                        continue
                    prev["end"] = max(prev["start"] + 0.3, cue["start"] - 0.05)
                    if prev["end"] - prev["start"] < 0.5:
                        kept.pop()
        kept.append(cue)

    out = []
    for cue in kept:
        if cue["start"] >= total_sec - 0.2:
            continue
        cue["end"] = min(max(cue["end"], cue["start"] + 0.4), total_sec - 0.1)
        out.append(cue)
    return out


# ---------------------------------------------------------------- 手写解说稿
def load_script(path) -> dict:
    """读手写解说稿。读不到或格式不对就返回空 dict（调用方给出说明）。"""
    p = Path(str(path)).expanduser()
    data = _load_json(p)
    if not isinstance(data, dict):
        return {}
    return data


def _estimate_duration(text: str) -> float:
    """按字数估一条字幕该显示多久（中文按 0.28 秒/字，最少 2 秒）。"""
    chars = len(re.sub(r"\s+", "", str(text or "")))
    return max(2.0, min(12.0, chars * 0.28))


def build_script_cues(script: dict, no_voice: bool = False) -> tuple:
    """手写稿 → (字幕, 高亮)。

    时间轴规则：给了 at 就用 at；没给就首条 0.5 秒起、之后按上一条的结束时间接。
    duration 没给就按字数估；下一条给了 at 就截到它前面。
    """
    cues: list = []
    highlights: list = []
    items = script.get("cues")
    if not isinstance(items, list):
        items = script.get("steps") if isinstance(script.get("steps"), list) else []
    cursor = 0.5
    for index, raw in enumerate(items or [], 1):
        if not isinstance(raw, dict):
            continue
        text = _smart_truncate(str(raw.get("text") or raw.get("note") or ""), 58)
        if not text:
            continue
        at = raw.get("at", raw.get("start"))
        try:
            start = max(0.0, float(at)) if at is not None else cursor
        except (TypeError, ValueError):
            start = cursor
        dur = raw.get("duration", raw.get("length"))
        try:
            length = float(dur) if dur is not None else _estimate_duration(text)
        except (TypeError, ValueError):
            length = _estimate_duration(text)
        length = max(0.8, min(30.0, length))
        voice = raw.get("voice", raw.get("voiceText"))
        if voice is None:
            voice_text = text
        else:
            voice_text = str(voice).strip()
        cues.append({
            "start": start,
            "end": start + length,
            "text": text,
            "kind": str(raw.get("kind") or "action"),
            "voiceText": voice_text,
            "voiced": bool(voice_text) and not no_voice,
        })
        cursor = start + length
        rect = raw.get("highlight") or raw.get("rect")
        if rect:
            highlights.append({
                "rect": rect,
                "start": start,
                "end": start + max(MIN_HIGHLIGHT, length),
                "label": _smart_truncate(str(raw.get("label") or text), 24),
            })
    # 下一条给了 at 就把本条截到它前面，避免字幕压在一起
    for i in range(len(cues) - 1):
        nxt = cues[i + 1]
        if nxt["start"] > cues[i]["start"] and cues[i]["end"] > nxt["start"] - 0.05:
            cues[i]["end"] = max(cues[i]["start"] + 0.4, nxt["start"] - 0.05)
    return cues, highlights


def control_list_text(site: dict, limit: int = 12, per_line: int = 7) -> str:
    """现场数据里的控件清单 → 人读的字段/按钮名（不带英文 aid），长名单折行。

    返回的文本带换行；build_ass 会转成 \\N 软换行，build_srt 还原成多行。
    """
    names: list = []
    for group in ("fields", "methods"):
        for item in site.get(group) or []:
            if isinstance(item, dict):
                label = str(item.get("caption") or item.get("label") or "").strip()
                if not label:
                    continue
            else:
                label = str(item or "").strip()
            if label and label not in names:
                names.append(label)
    names = names[:limit]
    if not names:
        return ""
    lines = ["可用控件："]
    for i in range(0, len(names), per_line):
        lines.append("、".join(names[i: i + per_line]))
    return "\n".join(lines)


# ---------------------------------------------------------------- e2e 输入
def load_inputs(run_dir: Path) -> dict:
    run_dir = Path(run_dir)
    vdir = run_dir / VIDEO_DIR
    video = _load_json(vdir / "video-result.json") or {}
    ui = _load_json(run_dir / "ui" / "ui-result.json") or {}
    plan = _load_json(run_dir / "plan.effective.json") or {}
    progress = []
    progress_path = run_dir / "ui" / "steps-progress.jsonl"
    if progress_path.is_file():
        for line in progress_path.read_text(encoding="utf-8", errors="replace").splitlines():
            line = line.strip()
            if not line:
                continue
            try:
                progress.append(json.loads(line))
            except Exception:
                continue
    return {"run_dir": run_dir, "video_dir": vdir, "video": video, "ui": ui,
            "plan": plan, "progress": progress}


def step_timeline(inputs: dict) -> dict:
    """index → {start,end,status,actual,step}（秒，相对 first frame）。"""
    video = inputs["video"]
    first_epoch = video.get("firstFrameEpoch")
    if not first_epoch:
        first_epoch = _epoch(video.get("firstFrameAt") or video.get("startedAt"))
    if not first_epoch:
        return {}
    duration = max(0.1, float(video.get("durationMs") or 0) / 1000.0)
    by_index = {}
    for row in inputs["progress"]:
        try:
            index = int(row.get("index") or 0)
        except (TypeError, ValueError):
            continue
        if not index:
            continue
        entry = by_index.setdefault(index, {"start": None, "end": None, "durationMs": None})
        ts = _epoch(row.get("ts"))
        if ts is None:
            continue
        status = str(row.get("status") or "").lower()
        if status == "running":
            if entry["start"] is None:
                entry["start"] = ts
        else:
            entry["end"] = ts
            if row.get("durationMs") is not None:
                entry["durationMs"] = row.get("durationMs")
        for key in ("targetRect", "windowRect", "covers", "note"):
            if row.get(key):
                entry[key] = row.get(key)
    ui_steps = {int(s.get("index") or 0): s for s in (inputs["ui"].get("steps") or [])
                if isinstance(s, dict)}
    timeline = {}
    for index, entry in by_index.items():
        start = entry.get("start")
        end = entry.get("end")
        if start is None and end is not None and entry.get("durationMs") is not None:
            start = end - float(entry["durationMs"]) / 1000.0
        if start is None:
            continue
        if end is None:
            end = start + float(entry.get("durationMs") or 500) / 1000.0
        rec = ui_steps.get(index) or {}
        timeline[index] = {
            "start": max(0.0, min(duration, start - first_epoch)),
            "end": max(0.0, min(duration, end - first_epoch)),
            "status": rec.get("status") or "",
            "actual": rec.get("actual") or "",
            "targetRect": rec.get("targetRect") or entry.get("targetRect") or [],
            "windowRect": rec.get("windowRect") or entry.get("windowRect") or [],
        }
    return timeline


# ---------------------------------------------------------------- 配音
def _voices():
    try:
        import win32com.client  # noqa: F401
    except Exception as exc:  # noqa: BLE001
        return None, f"pywin32 不可用：{exc}"
    try:
        import pythoncom
        pythoncom.CoInitialize()
    except Exception:
        pass
    try:
        voice = win32com.client.Dispatch("SAPI.SpVoice")
        voices = voice.GetVoices()
        # 优先自然度更好的 Xiaoxiao；没有再用 Huihui；最后退到任意中文语音。
        chosen = None
        for pattern in (r"Xiaoxiao", r"Huihui", r"Chinese|中文|Simplified"):
            for i in range(voices.Count):
                desc = str(voices.Item(i).GetDescription())
                if not re.search(pattern, desc, re.I):
                    continue
                try:
                    voice.Voice = voices.Item(i)
                except Exception:
                    pass
                chosen = (voice, desc)
                break
            if chosen is not None:
                break
        if chosen is None:
            return None, "没有中文 SAPI 语音（可用：%s）" % "、".join(
                str(voices.Item(i).GetDescription()) for i in range(voices.Count))
        return chosen, ""
    except Exception as exc:  # noqa: BLE001
        return None, f"SAPI 初始化失败：{exc}"


def synth_sapi(text: str, path: Path, voice, rate: int = 0) -> tuple:
    try:
        import win32com.client
        stream = win32com.client.Dispatch("SAPI.SpFileStream")
        stream.Format.Type = 14  # 16kHz 16bit mono PCM
        stream.Open(str(path), 3, False)
        voice.AudioOutputStream = stream
        # 默认 Rate=0（正常语速，不赶）；计划可用 video.narrate.rate 覆盖（-10..10）。
        voice.Rate = max(-10, min(10, int(rate)))
        voice.Speak(str(text))
        stream.Close()
        return True, ""
    except Exception as exc:  # noqa: BLE001
        return False, f"TTS 失败：{exc}"


def wav_duration(path: Path) -> float:
    with wave.open(str(path), "rb") as fh:
        return fh.getnframes() / float(fh.getframerate())


def extend_wav(path: Path, target_sec: float) -> bool:
    """把音轨补静音到指定时长。

    成片长度取「画面与音频的短者」（-shortest）；控件附录这类最后加的字幕会把
    画面拉长，音轨不补长就会被 -shortest 剪掉。
    """
    try:
        with wave.open(str(path), "rb") as fh:
            params = fh.getparams()
            data = fh.readframes(fh.getnframes())
        frame_bytes = max(1, params.nchannels * params.sampwidth)
        cur = len(data) / float(frame_bytes * params.framerate)
        if cur >= target_sec:
            return False
        need = int((target_sec - cur) * params.framerate) * frame_bytes
        with wave.open(str(path), "wb") as fh:
            fh.setparams(params)
            fh.writeframes(data + b"\x00" * need)
        return True
    except Exception:  # noqa: BLE001
        return False


def build_audio(cues: list, tmp_dir: Path, total_sec: float, rate: int = 0) -> tuple:
    """逐条合成、顺序排布，混成 16k 单声道 WAV。"""
    chosen, err = _voices()
    if chosen is None:
        return None, {"enabled": False, "reason": err, "items": []}
    voice, desc = chosen
    placed = []
    dropped = []
    shifted = 0
    prev_end = 0.0
    for index, cue in enumerate(cues):
        # voiceText 显式给了（哪怕是空串）就按它念；空串 = 这条只上字幕不出声。
        raw_voice = cue.get("voiceText")
        text = str(raw_voice if raw_voice is not None else cue.get("text") or "").strip()
        if not text:
            continue
        raw = tmp_dir / f"c{index:02d}.wav"
        ok, why = synth_sapi(text, raw, voice, rate=rate)
        if not ok:
            return None, {"enabled": False, "reason": why, "items": placed}
        try:
            dur = wav_duration(raw)
        except Exception as exc:  # noqa: BLE001
            return None, {"enabled": False, "reason": f"读 TTS 时长失败：{exc}", "items": placed}
        planned = max(0.2, float(cue.get("start") or 0.0))
        start = max(planned, prev_end + 0.15)
        # 不再按 total_sec 丢句：画面尾部可以定格补长，丢掉一句就是永久缺一句。
        if start > planned + 0.5:
            shifted += 1
        placed.append({"start": start, "duration": dur, "text": text,
                       "wav": str(raw), "cueIndex": index})
        prev_end = start + dur
    if not placed:
        return None, {"enabled": False, "reason": "没有可放置的配音", "items": [],
                      "dropped": dropped, "shifted": shifted}
    total = int(max(total_sec, prev_end + 0.2) * SR)
    track = bytearray(total * 2)
    for item in placed:
        try:
            with wave.open(item["wav"], "rb") as fh:
                data = fh.readframes(fh.getnframes())
        except Exception:
            continue
        offset = int(item["start"] * SR) * 2
        if offset >= len(track):
            continue
        end = min(len(track), offset + len(data))
        track[offset:end] = data[: end - offset]
    mixed = tmp_dir / "narration.wav"
    with wave.open(str(mixed), "wb") as fh:
        fh.setnchannels(1)
        fh.setsampwidth(2)
        fh.setframerate(SR)
        fh.writeframes(bytes(track))
    return mixed, {"enabled": True, "voice": desc, "items": placed,
                   "dropped": dropped, "shifted": shifted}


# ---------------------------------------------------------------- ffmpeg
def ffmpeg_filters(ffmpeg: str) -> dict:
    try:
        proc = subprocess.run([ffmpeg, "-hide_banner", "-filters"],
                              capture_output=True, text=True, timeout=20)
        text = (proc.stdout or "") + (proc.stderr or "")
        return {"ass": bool(re.search(r"\bass\b", text)),
                "subtitles": "subtitles" in text,
                "drawbox": "drawbox" in text}
    except Exception:
        return {"ass": False, "subtitles": False, "drawbox": False}


def render(ffmpeg: str, src: Path, ass_path: Path | None, audio: Path | None,
           out: Path, trim: float, pad: float, cwd: Path) -> tuple:
    cmd = [ffmpeg, "-y", "-hide_banner", "-loglevel", "error"]
    if trim > 0:
        cmd += ["-ss", f"{trim:.3f}"]
    cmd += ["-i", src.name]
    if audio is not None:
        cmd += ["-i", audio.name]
    filters = []
    if pad > 0:
        filters.append(f"tpad=stop_mode=clone:stop_duration={pad:.2f}")
    if ass_path is not None:
        filters.append(f"ass={ass_path.name}")
    if filters:
        cmd += ["-vf", ",".join(filters)]
    cmd += ["-map", "0:v:0"]
    if audio is not None:
        cmd += ["-map", "1:a:0", "-c:a", "aac", "-b:a", "96k", "-shortest"]
    else:
        cmd += ["-an"]
    cmd += ["-c:v", "libx264", "-preset", "veryfast", "-crf", "20",
            "-pix_fmt", "yuv420p", "-movflags", "+faststart", out.name]
    try:
        proc = subprocess.run(cmd, cwd=str(cwd), capture_output=True, text=True, timeout=600)
    except Exception as exc:  # noqa: BLE001
        return False, f"ffmpeg 启动失败：{exc}"
    if proc.returncode != 0:
        return False, (proc.stderr or proc.stdout or f"rc={proc.returncode}")[-400:]
    return True, ""


# ---------------------------------------------------------------- 主流程
def _resolve_video_dir(args) -> tuple:
    """返回 (录像目录, run 根目录)。"""
    if args.video_dir:
        vdir = Path(args.video_dir).expanduser().resolve()
        return vdir, vdir.parent
    run_dir = Path(args.run).expanduser().resolve()
    return run_dir / VIDEO_DIR, run_dir


def _cues_from_run(inputs: dict, args, trim: float, total_sec: float) -> tuple:
    """e2e 计划产物 → (字幕, 高亮)。上游 wxbot 的用法。"""
    plan = inputs["plan"]
    plan_steps = ((plan.get("ui") or {}).get("steps")
                  if isinstance(plan.get("ui"), dict) else []) or []
    if not plan_steps:
        return [], []
    timeline = step_timeline(inputs)
    if not timeline:
        return [], []
    duration = max(0.1, float(inputs["video"].get("durationMs") or 0) / 1000.0)
    shifted = {}
    for index, item in timeline.items():
        start = max(0.0, item["start"] - trim)
        end = max(start + 0.3, item["end"] - trim)
        if start >= duration - trim:
            continue
        shifted[index] = {**item, "start": start, "end": min(end, duration - trim)}

    video_cfg = plan.get("video") if isinstance(plan.get("video"), dict) else {}
    labels = {}
    narrate_cfg = {}
    for key in ("narrate", "narration"):
        cfg = video_cfg.get(key)
        if isinstance(cfg, dict):
            narrate_cfg = cfg
            if isinstance(cfg.get("labels"), dict):
                labels = cfg.get("labels")
            break
    # all（默认）：每条断言结果都念；key：只念开场、正控制和收尾；none：不念断言。
    voice_mode = str(narrate_cfg.get("voiceResults") or "all").strip().lower()
    try:
        voice_rate = int(narrate_cfg.get("rate") or 0)
    except (TypeError, ValueError):
        voice_rate = 0

    groups = [g for g in group_cues(plan_steps, shifted)
              if not _trivial_group(g, plan_steps)]
    cues: list = []
    highlights: list = []
    video = inputs["video"]
    crop = _crop_fractions(video, (video.get("window") or {}).get("rect"))
    video_w = int(video.get("width") or 0)
    video_h = int(video.get("height") or 0)

    intro = "功能测试，环境 %s，共 %d 步。" % (plan.get("env") or "测试库", len(plan_steps))
    first_group_start = groups[0]["start"] if groups else 3.0
    intro_start = 0.4
    intro_end = min(0.4 + max(2.0, len(intro) * 0.22), first_group_start - 0.1)
    if intro_end > intro_start + 0.2:
        cues.append({"start": intro_start, "end": intro_end, "text": intro,
                     "kind": "summary", "voiceText": f"{len(plan_steps)} 步测试开始。",
                     "voiced": not args.no_voice})

    for gi, group in enumerate(groups):
        text = cue_text(group, plan_steps, shifted, labels)
        assert_starts = []
        for index in group["steps"]:
            step = plan_steps[index - 1] if index - 1 < len(plan_steps) else {}
            if str(step.get("action") or "").lower() == "assert_log":
                item = shifted.get(index) or {}
                assert_starts.append(max(0.4, item.get("start", group["start"])))
        group_end = group["end"] + 0.4
        if assert_starts:
            group_end = min(group_end, max(0.5, min(assert_starts) - 0.1))
        if text:
            # 动作字幕留给画面，不占语音时间：TTS 读一句「输入工单号」也会
            # 吃掉后面的断言语音，导致后半段被挤掉。
            cues.append({"start": max(0.4, group["start"]), "end": group_end,
                         "text": text, "kind": "action", "voiceText": "",
                         "voiced": False})
        next_start = groups[gi + 1]["start"] if gi + 1 < len(groups) else None
        for index in group["steps"]:
            step = plan_steps[index - 1] if index - 1 < len(plan_steps) else {}
            item = shifted.get(index) or {}
            if str(step.get("action") or "").lower() == "assert_log":
                rec = {"status": item.get("status"), "actual": item.get("actual")}
                result_line = result_text(step, rec)
                if result_line:
                    at = max(0.4, item.get("start", group["start"]))
                    end = min(total_sec - 0.2, at + 3.2)
                    if next_start is not None:
                        end = min(end, max(at + 0.6, next_start - 0.1))
                    voice_line = result_voice_text(step, rec, result_line)
                    role = str(step.get("role") or "").strip().lower()
                    if voice_mode == "none" or (
                            voice_mode != "all" and role != "positive_control"):
                        voice_line = ""
                    cues.append({"start": at, "end": end, "text": result_line,
                                 "kind": "result", "voiceText": voice_line,
                                 "voiced": bool(voice_line) and not args.no_voice})
            if args.no_highlight:
                continue
            target = item.get("targetRect") or []
            window = item.get("windowRect") or []
            rect = map_rect_to_frame(target, window, crop, video_w, video_h)
            if not rect:
                continue
            start = max(0.0, item.get("start", group["start"]))
            end = max(start + MIN_HIGHLIGHT, item.get("end", start + MIN_HIGHLIGHT))
            highlights.append({
                "rect": rect, "start": start, "end": min(total_sec - 0.1, end),
                "label": _highlight_label(index, step),
            })

    passed = sum(1 for i in timeline if str(timeline[i].get("status") or "").upper() == "PASS")
    failed = sum(1 for i in timeline if str(timeline[i].get("status") or "").upper() in
                 ("FAIL", "ERROR", "TIMEOUT"))
    outro = "测试完成，通过 %d 步，失败 %d 步。" % (passed, failed)
    base_end = max([float(c.get("end") or 0) for c in cues] + [0.5])
    elapsed = max(0.5, duration - trim)
    outro_start = base_end + 0.3
    pad = max(OUTRO_PAD, outro_start + 3.0 - elapsed)
    total_sec = elapsed + pad
    outro_end = max(outro_start + 1.5, total_sec - 0.2)
    outro_voice = "测试完成，全部通过。" if failed == 0 else f"测试完成，失败 {failed} 步。"
    cues.append({"start": outro_start, "end": outro_end, "text": outro, "kind": "summary",
                 "voiceText": outro_voice, "voiced": not args.no_voice})
    return cues, highlights


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description="给录像加中文配音、字幕和控件高亮")
    ap.add_argument("--run", default="", help="run 目录（上游 e2e 用法；内部含 video/ 子目录）")
    ap.add_argument("--video-dir", default="", help="录像目录（默认 <run>/video）")
    ap.add_argument("--script", default="", help="手写解说稿 json（主用法）")
    ap.add_argument("--site-context", default="", help="现场数据 json（默认取录像目录下的）")
    ap.add_argument("--plan", default="", help="计划路径（默认 <run>/plan.effective.json）")
    ap.add_argument("--no-voice", action="store_true")
    ap.add_argument("--no-subtitles", action="store_true")
    ap.add_argument("--no-highlight", action="store_true")
    ap.add_argument("--list-controls", action="store_true",
                    help="把现场数据里的控件清单也做成一条字幕")
    ap.add_argument("--trim", default="auto", help="auto | off | 秒数")
    ap.add_argument("--json", action="store_true")
    args = ap.parse_args(argv)

    notes = []
    warnings = []
    if not args.run and not args.video_dir:
        notes.append("要给哪段录像配音？用 --video-dir <录像目录> 或 --run <run目录>")
        print("[narration] 用法错：缺 --video-dir / --run", file=sys.stderr, flush=True)
        return 2

    vdir, run_root = _resolve_video_dir(args)
    src = vdir / "recording.mp4"
    result = {
        "phase": "video-narration", "status": "SKIP", "level": "none",
        "applied": [], "cues": 0, "highlights": 0, "highlightsSkipped": 0,
        "outputFile": "", "srt": "", "ass": "", "voice": "", "notes": notes, "warnings": warnings,
    }

    def finish(status: str, code: int = 0) -> int:
        result["status"] = status
        _save_json(vdir / "narration-result.json", result)
        if args.json:
            print(json.dumps(result, ensure_ascii=False))
        else:
            print(f"[narration] {status} level={result['level']} "
                  f"cues={result['cues']} highlights={result['highlights']}")
            for note in notes + warnings:
                print(f"  · {note}")
        return code

    if not src.is_file():
        notes.append(f"没有原始录像：{src}")
        return finish("SKIP")

    video = _load_json(vdir / "video-result.json") or {}
    duration = max(0.5, float(video.get("durationMs") or 0) / 1000.0)
    video_w = int(video.get("width") or 0)
    video_h = int(video.get("height") or 0)

    # 现场数据：优先 --site-context，其次录像目录下的 site-context.json
    site_path = args.site_context or str(vdir / "site-context.json")
    site = _load_json(Path(site_path).expanduser()) or {}
    if site:
        result["siteContext"] = {k: site.get(k) for k in
                                 ("env", "pluginCommand", "pluginName", "kind", "kindLabel",
                                  "openPath")
                                 if site.get(k)}

    # 录像是哪一段：e2e 路径按首步裁掉操作前的等待；手写稿默认整段用
    trim = 0.0
    trim_mode = str(args.trim).lower()
    if trim_mode not in ("auto", "off", "0", ""):
        try:
            trim = max(0.0, float(args.trim))
        except ValueError:
            trim = 0.0
    elif trim_mode == "auto":
        run_inputs = load_inputs(run_root) if args.run else None
        if run_inputs:
            timeline = step_timeline(run_inputs)
            if timeline:
                scope = str(((run_inputs["plan"].get("video") or {}) or {}).get("scope") or "ui").lower()
                if scope == "ui":
                    trim = max(0.0, timeline[min(timeline)]["start"] - 1.0)
                    if trim >= duration - 2.0:
                        trim = 0.0

    elapsed = max(0.5, duration - trim)
    total_sec = elapsed + OUTRO_PAD

    cues: list = []
    highlights: list = []

    # ① 手写解说稿
    script = load_script(args.script) if args.script else {}
    if args.script and not script:
        notes.append(f"解说稿读不到或格式不对：{args.script}")
    if script:
        sc_cues, sc_highlights = build_script_cues(script, no_voice=args.no_voice)
        cues += sc_cues
        highlights += sc_highlights
        # 高亮框是比例坐标，要换算成帧像素
        for item in highlights:
            if isinstance(item.get("rect"), (list, tuple)) and all(
                    isinstance(v, (int, float)) and 0.0 <= float(v) <= 1.0 for v in item["rect"][:4]):
                px = _ratio_rect_to_frame(item["rect"], video_w or 1280, video_h or 720)
                if px:
                    item["rect"] = px
                else:
                    item["rect"] = []
        highlights = [h for h in highlights if h.get("rect")]

    # ② e2e 计划产物（上游兼容）
    if args.run:
        run_inputs = load_inputs(run_root)
        if args.plan:
            run_inputs["plan"] = _load_json(Path(args.plan)) or run_inputs["plan"]
        rcues, rhighlights = _cues_from_run(run_inputs, args, trim, total_sec)
        cues += rcues
        highlights += rhighlights

    if not cues and not highlights:
        notes.append("既没有解说稿也没有 e2e 计划产物：没有可加的字幕/配音")
        return finish("SKIP")

    # 片头 / 片尾
    intro = str(script.get("intro") or site.get("intro") or "").strip()
    if not intro:
        title = str(script.get("title") or "").strip()
        intro = f"{title} 操作演示" if title else "操作演示"
    # 控件清单单独成条：放在正文之后、片尾之前（放片头会跟正文抢同一秒被去重掉）
    controls_cue = None
    if args.list_controls and site:
        controls = control_list_text(site)
        if controls:
            controls_cue = {"text": controls, "voiceText": "", "voiced": False,
                            "kind": "action"}
    # 打开路径单独成条：录像对象是元对象/查询元时，必须给出从哪一级菜单进、点到哪一页；
    # 查不到就写「无」。同样放在正文之后，免得跟正文抢同一秒被去重掉。
    path_cue = None
    open_path = str(site.get("openPath") or "").strip()
    if open_path:
        alts = [str(a) for a in (site.get("openPathParts") or [open_path]) if str(a).strip()]
        # 菜单入口多的插件只放前 3 条，其余在完整路径里
        shown = alts[:3]
        text = "打开路径：" + "\n".join(shown)
        if len(alts) > len(shown):
            text += f"\n（共 {len(alts)} 个菜单入口，完整路径见 site-context.json）"
        path_cue = {"text": text, "voiceText": "", "voiced": False,
                    "kind": "summary"}
    intro_start = 0.3
    intro_end = min(intro_start + max(2.0, len(intro) * 0.22),
                    min([float(c.get("start") or 99) for c in cues] or [99]) - 0.1)
    head: list = []
    if intro_end > intro_start + 0.2:
        head.append({"start": intro_start, "end": intro_end, "text": intro,
                     "kind": "summary",
                     "voiceText": str(script.get("introVoice") or "操作演示开始。"),
                     "voiced": not args.no_voice})
    cues = head + cues

    outro = str(script.get("outro") or "").strip() or "演示结束。"
    base_end = max([float(c.get("end") or 0) for c in cues] + [0.5])
    outro_start = base_end + 0.3
    pad = max(OUTRO_PAD, outro_start + 3.0 - elapsed)
    total_sec = elapsed + pad
    outro_end = max(outro_start + 1.5, total_sec - 0.2)
    cues.append({"start": outro_start, "end": outro_end, "text": outro, "kind": "summary",
                 "voiceText": str(script.get("outroVoice") or "演示结束。"),
                 "voiced": not args.no_voice})
    cues = _normalize_cues(cues, total_sec)

    # 配音先合成：TTS 实际时长决定成片尾部要补多少，避免 -shortest 截掉尾音。
    audio_path = None
    voice_info = {}
    try:
        voice_rate = int(script.get("voiceRate") or 0)
    except (TypeError, ValueError):
        voice_rate = 0
    with tempfile.TemporaryDirectory(prefix="zhuo-tts-") as tmp:
        if not args.no_voice:
            audio_path, voice_info = build_audio(
                cues, Path(tmp), total_sec, rate=voice_rate)
            if voice_info.get("enabled"):
                result["voice"] = voice_info.get("voice") or ""
                result["applied"].append("voice")
            else:
                warnings.append(f"配音降级：{voice_info.get('reason') or '不可用'}")
            dropped = voice_info.get("dropped") or []
            shifted = int(voice_info.get("shifted") or 0)
            result["droppedCues"] = len(dropped)
            result["shiftedCues"] = shifted
            if dropped:
                warnings.append(
                    f"配音跳过 {len(dropped)} 条（超出成片时长）："
                    + "；".join(str(x) for x in dropped[:2]))
            if shifted:
                notes.append(f"配音有 {shifted} 条因前一条语音较长而后移（字幕仍按原时间轴）")
            if audio_path is not None:
                # 放到 video 目录，供 ffmpeg 用相对文件名
                target = vdir / "narration.wav"
                try:
                    target.write_bytes(Path(audio_path).read_bytes())
                    audio_path = target
                except Exception as exc:  # noqa: BLE001
                    warnings.append(f"写 narration.wav 失败：{exc}")
                    audio_path = None
        if audio_path is None:
            # 不配音时也生成一段等长静音，保证 -shortest 与 tpad 后的时长一致
            try:
                silent = vdir / "narration.wav"
                frames = int(total_sec * SR)
                with wave.open(str(silent), "wb") as fh:
                    fh.setnchannels(1)
                    fh.setsampwidth(2)
                    fh.setframerate(SR)
                    fh.writeframes(b"\x00\x00" * frames)
                audio_path = silent
            except Exception as exc:  # noqa: BLE001
                warnings.append(f"生成静音轨失败：{exc}")

    # 音频比画面长时把定格补到音频结束，保证最后一句不被 -shortest 剪掉。
    if audio_path is not None:
        try:
            audio_dur = wav_duration(Path(audio_path))
        except Exception:
            audio_dur = 0.0
        if audio_dur > total_sec:
            total_sec = audio_dur + 0.2
            if cues and str(cues[-1].get("kind") or "") == "summary":
                cues[-1]["end"] = max(float(cues[-1].get("end") or 0.0), total_sec - 0.2)
            notes.append(f"配音长于画面，尾部定格延长到 {total_sec:.1f}s")
    # 把语音的实际开始/结束回写到字幕：前一条语音较长时，后一条字幕跟着后移，
    # 避免「字幕已经翻到下一句、语音还在念上一句」。
    if voice_info.get("items"):
        for item in voice_info["items"]:
            idx = item.get("cueIndex")
            if not isinstance(idx, int) or not (0 <= idx < len(cues)):
                continue
            cue = cues[idx]
            cue["start"] = max(0.0, float(item.get("start") or 0.0))
            cue["end"] = max(cue["start"] + 0.4,
                            cue["start"] + float(item.get("duration") or 0.0) + 0.1)
        cues = _normalize_cues(cues, total_sec)
    # 附录放在最后：语音回写后正文时间才定下来，放前面会被正文语音挤掉。
    for extra in (path_cue, controls_cue):
        if not extra:
            continue
        base_end = max([float(c.get("end") or 0) for c in cues] + [0.5])
        c_start = base_end + 0.2
        c_len = max(3.0, _estimate_duration(extra["text"]) * 0.5)
        extra.update({"start": c_start, "end": c_start + c_len})
        cues.append(extra)
        total_sec = max(total_sec, c_start + c_len + 0.6)
        cues = _normalize_cues(cues, total_sec)
        # 画面被拉长，音轨要跟着补静音，否则 -shortest 会把尾部剪掉
        if audio_path is not None:
            extend_wav(Path(audio_path), total_sec)
    pad = max(0.0, total_sec - elapsed)

    # ASS / SRT（在音频时长确定后写，尾字幕才能覆盖整段语音）
    width = video_w or 1280
    height = video_h or 720
    ass_path = vdir / "narration.ass"
    try:
        ass_path.unlink(missing_ok=True)
    except Exception:
        pass
    if not args.no_subtitles or not args.no_highlight:
        ass_text = build_ass(
            [] if args.no_subtitles else cues,
            [] if args.no_highlight else highlights,
            width, height,
        )
        ass_path.write_text(ass_text, encoding="utf-8")
        result["ass"] = "narration.ass"
    else:
        ass_path = None
    try:
        (vdir / "narration.srt").write_text(build_srt(cues), encoding="utf-8")
        result["srt"] = "narration.srt"
    except Exception as exc:  # noqa: BLE001
        warnings.append(f"写 SRT 失败：{exc}")

    ffmpeg = SC.ffmpeg_exe()
    if not ffmpeg:
        notes.append("没有可用 ffmpeg，保留原始录像")
        return finish("WARN")

    filters = ffmpeg_filters(ffmpeg)
    has_ass_file = bool(ass_path and ass_path.is_file())
    use_ass = has_ass_file and (filters.get("ass") or filters.get("subtitles"))
    if has_ass_file and not use_ass:
        warnings.append("ffmpeg 缺少 libass（ass/subtitles 过滤器），不烧字幕/高亮")

    out = vdir / "recording-narrated.mp4"
    ok, why = render(ffmpeg, src, ass_path if use_ass else None,
                     audio_path, out, trim, pad, vdir)
    if not ok:
        warnings.append(f"带字幕成片失败，重试无字幕版：{why}")
        ok, why = render(ffmpeg, src, None, audio_path, out, trim, pad, vdir)
    if not ok:
        warnings.append(f"ffmpeg 合成失败：{why}")
        return finish("WARN")

    result["outputFile"] = "recording-narrated.mp4"
    result["durationSec"] = round(total_sec, 2)
    result["cues"] = len(cues) if (use_ass and not args.no_subtitles) else 0
    result["highlights"] = len(highlights) if (use_ass and not args.no_highlight) else 0
    if use_ass and not args.no_subtitles and cues:
        result["applied"].append("subtitle")
    if use_ass and not args.no_highlight and highlights:
        result["applied"].append("highlight")
    result["applied"] = [item for item in result["applied"] if item]
    if result["applied"]:
        result["level"] = "+".join(result["applied"])
    _save_json(vdir / "step-timeline.json", {
        "trim": trim, "totalSec": total_sec,
        "firstFrameAt": video.get("firstFrameAt") or video.get("startedAt") or "",
        "firstFrameEpoch": video.get("firstFrameEpoch") or 0,
        "cues": cues, "highlights": highlights,
    })
    return finish("PASS" if not warnings else "WARN")


if __name__ == "__main__":
    raise SystemExit(main())
