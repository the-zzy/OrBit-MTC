# -*- coding: utf-8 -*-
"""mes-video 统一入口：一条命令走完「查现场数据 → 录屏 → 配音/字幕」。

子命令
    probe    自检：窗口 + ffmpeg + pillow（可选带现场数据）
    record   只录一段 MP4
    narrate  给已有录像加配音/字幕/高亮
    all      一条命令：查现场数据 → 录 → 出成片

示例
    # 自检
    .venv/Scripts/python.exe -I .claude/skills/mes-video/scripts/mes_video.py probe

    # 一条命令录 + 配音字幕（解说稿自己写）
    .venv/Scripts/python.exe -I .claude/skills/mes-video/scripts/mes_video.py all \
        --env jiban-mes-prod --plugin CKDYN --script notes.json --seconds 30

    # 只录
    .venv/Scripts/python.exe -I .claude/skills/mes-video/scripts/mes_video.py record --seconds 30

产物在 <runsDir>/<时间戳>-video/：recording.mp4、recording-narrated.mp4、poster.png、
video-result.json、narration-result.json、site-context.json。
"""
from __future__ import annotations

import argparse
import json
import subprocess
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import skill_config as SC  # noqa: E402

SCRIPTS = Path(__file__).resolve().parent
CAPTURE = SCRIPTS / "video_capture.py"
NARRATE = SCRIPTS / "video_narrate.py"


def _py() -> str:
    """用当前解释器跑子脚本（保持 pillow / pywin32 同源）。"""
    return sys.executable


def _run(script: Path, argv: list) -> int:
    cmd = [_py(), "-I", str(script)] + [str(a) for a in argv]
    print(f"[mes-video] {' '.join(cmd[1:])}", flush=True)
    try:
        proc = subprocess.run(cmd, cwd=str(SC.workspace()))
    except Exception as err:  # noqa: BLE001
        print(f"[mes-video] 起子脚本失败：{err}", file=sys.stderr, flush=True)
        return 2
    return int(proc.returncode or 0)


def _default_out_dir() -> Path:
    return SC.runs_dir() / (time.strftime("%Y%m%d-%H%M%S") + "-video")


def _summarize(out_dir: Path) -> None:
    """把两份 result.json 的摘要打出来。"""
    for name in ("video-result.json", "narration-result.json"):
        path = out_dir / name
        if not path.is_file():
            continue
        try:
            data = json.loads(path.read_text(encoding="utf-8-sig"))
        except Exception:  # noqa: BLE001
            continue
        if name == "video-result.json":
            print(f"[mes-video] 录像 {data.get('status')} "
                  f"{data.get('width')}x{data.get('height')} "
                  f"{data.get('frames')}帧 {round((data.get('durationMs') or 0) / 1000, 1)}s "
                  f"{round((data.get('bytes') or 0) / 1048576, 1)}MB "
                  f"stopReason={data.get('stopReason') or '-'}")
            for note in (data.get("notes") or [])[:5]:
                print(f"  · {note}")
        else:
            print(f"[mes-video] 增强 {data.get('status')} level={data.get('level')} "
                  f"字幕={data.get('cues')} 高亮={data.get('highlights')} "
                  f"配音={data.get('voice') or '无'}")
            for note in (data.get("notes") or [])[:5]:
                print(f"  · {note}")
            for warn in (data.get("warnings") or [])[:5]:
                print(f"  ! {warn}")


# ---------------------------------------------------------------- 子命令
def cmd_probe(args) -> int:
    rc = _run(CAPTURE, ["probe", "--json"] + (["--window-re", args.window_re]
                                              if args.window_re else []))
    if args.env and args.plugin:
        import site_context  # noqa: PLC0415

        ctx = site_context.build_context(args.env, args.plugin)
        print("[mes-video] 现场数据：" + json.dumps(
            {k: ctx.get(k) for k in ("pluginName", "kind", "kindLabel", "cropMode")},
            ensure_ascii=False))
    return rc


def cmd_record(args) -> int:
    out_dir = Path(args.out_dir).expanduser() if args.out_dir else _default_out_dir()
    argv = ["record", "--seconds", args.seconds, "--fps", args.fps,
            "--max-width", args.max_width, "--out-dir", str(out_dir)]
    if args.window_re:
        argv += ["--window-re", args.window_re]
    if args.crop:
        argv += ["--crop", args.crop]
    if args.site_context:
        argv += ["--site-context", args.site_context]
    if args.narrate_script:
        argv += ["--narrate-script", args.narrate_script]
        if args.no_voice:
            argv += ["--no-voice"]
    rc = _run(CAPTURE, argv)
    _summarize(out_dir)
    return rc


def cmd_narrate(args) -> int:
    argv = []
    if args.video_dir:
        argv += ["--video-dir", args.video_dir]
    if args.run:
        argv += ["--run", args.run]
    if args.script:
        argv += ["--script", args.script]
    if args.site_context:
        argv += ["--site-context", args.site_context]
    if args.no_voice:
        argv += ["--no-voice"]
    if args.no_subtitles:
        argv += ["--no-subtitles"]
    if args.no_highlight:
        argv += ["--no-highlight"]
    if args.list_controls:
        argv += ["--list-controls"]
    return _run(NARRATE, argv)


def cmd_all(args) -> int:
    """一条命令：现场数据 → 录 → 增强。"""
    out_dir = Path(args.out_dir).expanduser() if args.out_dir else _default_out_dir()
    out_dir.mkdir(parents=True, exist_ok=True)
    site_path = out_dir / "site-context.json"

    if args.env and args.plugin:
        import site_context  # noqa: PLC0415

        ctx = site_context.build_context(args.env, args.plugin)
        out_dir.joinpath("site-context.json").write_text(
            json.dumps(ctx, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        print(f"[mes-video] 现场数据：{ctx.get('pluginName') or args.plugin} "
              f"（{ctx.get('kindLabel')}）→ {site_path}")
        for err in ctx.get("errors") or []:
            print(f"  ! {err}")
    else:
        print("[mes-video] 没给 --env/--plugin：不取现场数据（裁剪按默认 top）")

    argv = ["record", "--seconds", args.seconds, "--fps", args.fps,
            "--max-width", args.max_width, "--out-dir", str(out_dir)]
    if args.window_re:
        argv += ["--window-re", args.window_re]
    if args.crop:
        argv += ["--crop", args.crop]
    if site_path.is_file():
        argv += ["--site-context", str(site_path)]
    if args.script:
        argv += ["--narrate-script", args.script]
        if args.no_voice:
            argv += ["--no-voice"]
    rc = _run(CAPTURE, argv)
    _summarize(out_dir)
    return rc


# ---------------------------------------------------------------- CLI
def _build_parser() -> argparse.ArgumentParser:
    ap = argparse.ArgumentParser(prog="mes_video.py",
                                 description="MES 客户端录屏 + 中文配音字幕（统一入口）")
    sub = ap.add_subparsers(dest="cmd", required=True, metavar="{probe,record,narrate,all}")

    def add_common(p):
        p.add_argument("--window-re", default="", help="窗口标题正则（默认 OrBit Browser.*）")
        p.add_argument("--out-dir", default="", help="输出目录（默认 <runsDir>/<时间戳>-video）")
        p.add_argument("--env", default="", help="库环境（db/catalog 里的名字）")
        p.add_argument("--plugin", default="", help="插件命令（如 CKDYN）")
        p.add_argument("--site-context", default="", help="现场数据 json（已有就传路径）")
        p.add_argument("--script", default="", help="解说稿 json")
        p.add_argument("--no-voice", action="store_true", help="只出字幕，不配音")
        p.add_argument("--no-subtitles", action="store_true")
        p.add_argument("--no-highlight", action="store_true")
        p.add_argument("--list-controls", action="store_true",
                       help="把现场数据里的控件清单也做成一条字幕")

    p_probe = sub.add_parser("probe", help="自检：窗口 / ffmpeg / 依赖")
    add_common(p_probe)

    p_record = sub.add_parser("record", help="录一段 MP4")
    add_common(p_record)
    p_record.add_argument("--seconds", default="30", help="录多少秒（默认 30）")
    p_record.add_argument("--fps", type=int, default=8, help="目标帧率（默认 8）")
    p_record.add_argument("--max-width", type=int, default=1280, help="最宽像素（默认 1280）")
    p_record.add_argument("--crop", default="", help="auto/off/top/mobile/JSON")
    p_record.add_argument("--narrate-script", default="", help="录完自动配音字幕")

    p_narr = sub.add_parser("narrate", help="给已有录像加配音/字幕/高亮")
    add_common(p_narr)
    p_narr.add_argument("--run", default="", help="run 目录（含 video/ 子目录）")
    p_narr.add_argument("--video-dir", default="", help="录像目录")

    p_all = sub.add_parser("all", help="一条命令：查现场数据 → 录 → 配音字幕")
    add_common(p_all)
    p_all.add_argument("--seconds", default="30", help="录多少秒（默认 30）")
    p_all.add_argument("--fps", type=int, default=8, help="目标帧率（默认 8）")
    p_all.add_argument("--max-width", type=int, default=1280, help="最宽像素（默认 1280）")
    p_all.add_argument("--crop", default="", help="auto/off/top/mobile/JSON")
    p_all.add_argument("--narrate-script", default="", help="解说稿 json（= --script）")
    return ap


def main(argv=None) -> int:
    try:
        sys.stdout.reconfigure(encoding="utf-8")
        sys.stderr.reconfigure(encoding="utf-8")
    except Exception:  # noqa: BLE001
        pass
    args = _build_parser().parse_args(argv)
    if args.cmd == "probe":
        return cmd_probe(args)
    if args.cmd == "record":
        return cmd_record(args)
    if args.cmd == "narrate":
        return cmd_narrate(args)
    # all：--script 同时当解说稿
    if args.script and not getattr(args, "narrate_script", ""):
        args.narrate_script = args.script
    return cmd_all(args)


if __name__ == "__main__":
    raise SystemExit(main())
