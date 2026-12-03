# -*- coding: utf-8 -*-
"""mes-video 技能配置解析 + 少量环境探测。

只回答三件事：**录像跑在哪、用的哪个解释器、ffmpeg 在哪**。

相对路径一律以「仓库根」为基准；不含机器级写死路径。
字段优先级：环境变量 ZHUO_E2E_<字段> > skill.config.json > 内置默认。

（上游 wxbot 的通道/环境/只读核验/workflow 那套配置属于 e2e 流程，不属于录像，
 已随本次精简移除；录像脚本不连库、不写库。）
"""
from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

SKILL_DIR = Path(__file__).resolve().parents[1]
CONFIG_FILE = SKILL_DIR / "skill.config.json"

DEFAULTS = {
    "workspace": None,
    "runsDir": "var/video",
    "python": None,
    "venvDir": ".venv",
    "ffmpeg": None,
    "video": {
        "_comment": "录像参数：默认只录 OrBit 客户端整窗，fps 8、上限 600 秒、最宽 1280。",
        "enabled": True,
        "fps": 8,
        "maxSeconds": 600,
        "maxWidth": 1280,
        "keepFrames": False,
        # auto（按现场功能类型自动判移动事务/其余）/ off / top / mobile / JSON 分数坐标
        "crop": "auto",
        "windowPattern": "OrBit Browser.*",
        "windowTitle": None,   # 显式指定时优先于 windowPattern
        "budgetSec": 900,
        # 录完是否自动配音/字幕/高亮
        "narrate": {"enabled": True, "voice": True, "subtitles": True, "highlight": True},
    },
}

# 环境变量名 → 配置字段
ENV_OVERRIDES = {
    "ZHUO_E2E_WORKSPACE": "workspace",
    "ZHUO_E2E_PYTHON": "python",
    "ZHUO_E2E_FFMPEG": "ffmpeg",
    "ZHUO_E2E_RUNS_DIR": "runsDir",
    "ZHUO_E2E_CONFIG": "__config_path",
}

_CACHE: dict = {}


# ------------------------------------------------------------------ 配置
def _deep_merge(base: dict, patch: dict) -> dict:
    out = dict(base)
    for k, v in (patch or {}).items():
        if k.startswith("_"):
            continue
        if isinstance(v, dict) and isinstance(out.get(k), dict):
            out[k] = _deep_merge(out[k], v)
        else:
            out[k] = v
    return out


def config_file() -> Path:
    """配置文件路径：环境变量 ZHUO_E2E_CONFIG > 技能目录下的 skill.config.json。"""
    raw = os.environ.get("ZHUO_E2E_CONFIG")
    return Path(raw) if raw else CONFIG_FILE


def load_config(reload: bool = False) -> dict:
    """读配置并合并默认 + 环境变量。任何一步失败都退回默认，不抛异常。"""
    if _CACHE.get("config") is not None and not reload:
        return _CACHE["config"]
    cfg = json.loads(json.dumps(DEFAULTS))  # deep copy
    path = config_file()
    source = None
    if path.is_file():
        try:
            cfg = _deep_merge(cfg, json.loads(path.read_text(encoding="utf-8-sig")))
            source = str(path)
        except Exception as e:  # 配置坏了也不能拦住自检 —— 记下来，按默认继续
            cfg["_configError"] = f"{path}：{e}"
            source = str(path)
    for env, key in ENV_OVERRIDES.items():
        val = os.environ.get(env)
        if val:
            if key == "__config_path":
                continue
            cfg[key] = val
    cfg["_source"] = source
    _CACHE["config"] = cfg
    return cfg


def invalidate() -> None:
    """清配置缓存（改完 skill.config.json 后重查用）。"""
    _CACHE.clear()


def skill_dir() -> Path:
    return SKILL_DIR


def workspace() -> Path:
    """工作区根：配置 > 环境变量 > 技能目录上两级（.claude/skills/<name> → 仓库根）。"""
    cfg = load_config()
    raw = cfg.get("workspace")
    if raw:
        p = Path(str(raw)).expanduser()
        if not p.is_absolute():
            p = SKILL_DIR / p
        return p.resolve()
    for parent in SKILL_DIR.parents:
        if (parent / "db" / "catalog").is_dir():
            return parent
    return SKILL_DIR


def resolve(path, base: Path | None = None) -> Path:
    """绝对路径原样；相对路径按 base（默认工作区）解析。"""
    p = Path(str(path)).expanduser()
    if p.is_absolute():
        return p
    return ((base or workspace()) / p).resolve()


def runs_dir() -> Path:
    return resolve(load_config().get("runsDir"))


# ------------------------------------------------------------------ 可执行
def _first_existing(cands) -> str | None:
    """第一个存在的候选；探测不到的路径（ACL 拒绝 / 坏链接）当不存在跳过。"""
    for c in cands:
        if not c:
            continue
        try:
            if Path(c).is_file():
                return str(c)
        except OSError:
            continue
    return None


def python_exe() -> str:
    """录像用的解释器：配置 > 环境变量 > 工作区 venv > 当前解释器。"""
    cfg = load_config()
    if cfg.get("python"):
        p = resolve(cfg["python"])
        if p.is_file():
            return str(p)
    venv = str(cfg.get("venvDir") or ".venv")
    vp = resolve(venv)
    hit = _first_existing([vp / "Scripts" / "python.exe", vp / "bin" / "python"])
    return hit or sys.executable


def python_source() -> str:
    cfg = load_config()
    if cfg.get("python") and resolve(cfg["python"]).is_file():
        return "配置 python"
    vp = resolve(str(cfg.get("venvDir") or ".venv"))
    if _first_existing([vp / "Scripts" / "python.exe", vp / "bin" / "python"]):
        return "工作区 venv"
    return "当前解释器"


# ------------------------------------------------------------------ ffmpeg
def _decode(data) -> str:
    if isinstance(data, str):
        return data
    if not data:
        return ""
    for enc in ("utf-8-sig", "utf-8", "gb18030"):
        try:
            return data.decode(enc)
        except UnicodeDecodeError:
            continue
    return data.decode("utf-8", "replace")


def ffmpeg_info(reload: bool = False) -> dict:
    """解析 ffmpeg：配置/环境变量 > PATH > 解释器里的 imageio-ffmpeg。

    返回 {"exe", "source", "version", "ok"}；找不到时 exe 为空、ok=False。
    技能里不写机器级绝对路径：候选全部来自配置、环境变量、PATH 或已安装的包。
    """
    if _CACHE.get("ffmpeg") is not None and not reload:
        return _CACHE["ffmpeg"]
    cfg = load_config(reload=reload)
    exe, source = "", ""
    for raw, label in ((cfg.get("ffmpeg"), "配置 ffmpeg"),
                       ((cfg.get("video") or {}).get("ffmpeg"), "配置 video.ffmpeg")):
        if not raw:
            continue
        p = resolve(str(raw))
        if p.is_file():
            exe, source = str(p), label
            break
    if not exe:
        hit = shutil.which("ffmpeg")
        if hit:
            exe, source = hit, "PATH"
    if not exe:
        try:
            import imageio_ffmpeg  # noqa: PLC0415

            cand = str(imageio_ffmpeg.get_ffmpeg_exe())
            if cand and Path(cand).is_file():
                exe, source = cand, "imageio-ffmpeg"
        except Exception:  # noqa: BLE001
            pass
    version = ""
    if exe:
        try:
            r = subprocess.run([exe, "-version"], capture_output=True, timeout=20,
                               creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
            first = _decode(r.stdout).strip().splitlines()
            version = first[0][:120] if first else ""
        except Exception as e:  # noqa: BLE001
            version = f"（调用失败：{e}）"
    info = {"exe": exe, "source": source, "version": version, "ok": bool(exe)}
    _CACHE["ffmpeg"] = info
    return info


def ffmpeg_exe() -> str | None:
    """录像编码用的 ffmpeg 绝对路径；没有就返回 None（调用方据此 SKIP）。"""
    return ffmpeg_info().get("exe") or None


def video_config(plan: dict | None = None) -> dict:
    """录像参数：内置默认 < skill.config.json 的 video < 计划里的 video。"""
    cfg = dict(DEFAULTS.get("video") or {})
    cfg.update(load_config().get("video") or {})
    cfg.update((plan or {}).get("video") or {})
    return cfg


# ------------------------------------------------------------------ 功能类型（SysPlugIn）
# 唯一判据：PluginFileName 的 .dll 物理文件名；PluginType/PluginParameter 不参与。
PLUGIN_KIND_LABELS = {
    "mobile": "移动事务",
    "static": "静态事务",
    "query": "查询对象（元对象）",
    "meta": "标准元对象",
    "workflow": "工作流对象",
    "unknown": "未识别类型",
}

PLUGIN_FILE_KINDS = {
    "pluginmesmobile.dll": "mobile",
    "pluginmesstatictxn.dll": "static",
    "plugin query.dll": "query",
    "plugin standard.dll": "meta",
    "plugin workflow.dll": "workflow",
}


def classify_plugin_type(plugin_file) -> str:
    """唯一判据：PluginFileName 的 .dll 物理文件名；其他字段不参与。"""
    base = str(plugin_file or "").strip().lower().replace("/", "\\").rsplit("\\", 1)[-1]
    return PLUGIN_FILE_KINDS.get(base, "unknown")


def crop_mode_for_kind(kind: str) -> str:
    """录像裁剪：移动事务只录左侧 1/4；其余（静态/查询/元对象/未知）只去顶部。"""
    return "mobile" if str(kind or "").strip() == "mobile" else "top"


def windows_by_pattern(pattern: str) -> list:
    """用 ctypes 枚举顶层窗口标题（不需要 pywinauto，非 Windows 返回空）。"""
    if os.name != "nt":
        return []
    import ctypes
    import re

    try:
        user32 = ctypes.windll.user32
    except Exception:  # noqa: BLE001
        return []
    try:
        rx = re.compile(pattern or "", re.I)
    except re.error:
        return []
    hits = []

    @ctypes.WINFUNCTYPE(ctypes.c_bool, ctypes.c_void_p, ctypes.c_void_p)
    def cb(hwnd, _):
        if not user32.IsWindowVisible(hwnd):
            return True
        n = user32.GetWindowTextLengthW(hwnd)
        if n <= 0:
            return True
        buf = ctypes.create_unicode_buffer(n + 1)
        user32.GetWindowTextW(hwnd, buf, n + 1)
        if rx.search(buf.value):
            hits.append({"hwnd": int(hwnd), "title": buf.value})
        return True

    try:
        user32.EnumWindows(cb, 0)
    except Exception:  # noqa: BLE001
        return []
    return hits


if __name__ == "__main__":  # 手工自检：python skill_config.py [--json]
    try:  # Windows 控制台默认 GBK，✔/✘ 会 UnicodeEncodeError
        sys.stdout.reconfigure(encoding="utf-8")
        sys.stderr.reconfigure(encoding="utf-8")
    except Exception:  # noqa: BLE001
        pass
    _cfg = load_config()
    if "--json" in sys.argv:
        print(json.dumps({
            "workspace": str(workspace()),
            "runsDir": str(runs_dir()),
            "python": python_exe(),
            "pythonSource": python_source(),
            "ffmpeg": ffmpeg_info(),
            "video": video_config(),
        }, ensure_ascii=False, indent=2))
    else:
        print(f"工作区    {workspace()}")
        print(f"运行产物  {runs_dir()}")
        print(f"解释器    {python_exe()}  ({python_source()})")
        _ff = ffmpeg_info()
        print(f"ffmpeg    {_ff.get('exe') or '未找到'}  [{_ff.get('source')}]")
        print(f"录像参数  {json.dumps(video_config(), ensure_ascii=False)}")
