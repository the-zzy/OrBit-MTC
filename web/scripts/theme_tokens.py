"""把 web/src 里写死的颜色换成主题令牌，并生成明暗两套取值。

用法：
    .venv/Scripts/python.exe -I scripts/theme_tokens.py            # 生成并改写
    .venv/Scripts/python.exe -I scripts/theme_tokens.py --check    # 只看会改哪些文件

只改 <style> 块和 .css 文件，JS 里画布用的颜色不动。
令牌命名：--s-<hex> 用在背景/边框，--t-<hex> 用在文字/图标。
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "src"
OUT = SRC / "styles" / "theme.css"

HEX = re.compile(r"#([0-9a-fA-F]{6}|[0-9a-fA-F]{3})(?![0-9a-fA-F])")
STYLE_BLOCK = re.compile(r"(<style[^>]*>)(.*?)(</style>)", re.S)
# 墨棕/墨绿系阴影统一走 --shadow-rgb，暗色下换成纯黑。
SHADOW = re.compile(r"rgba\((?:61,\s*52,\s*43|47,\s*42,\s*36|49,\s*42,\s*34|42,\s*48,\s*39),\s*([^)]+)\)")

# 常用色手工定暗色值：hex -> (表面色, 文字色)
CURATED: dict[str, tuple[str, str]] = {
    # 墨色系：文字色按明度翻浅；表面色（深墨小图标/深底块）也翻浅，
    # 否则暗色下会出现"深底上的深图标"，看不见。
    "#3d342b": ("#8b8882", "#e6e4e0"),
    "#2c261f": ("#8b8882", "#f2f1ee"),
    "#241c16": ("#8b8882", "#f7f6f4"),
    "#3f3a33": ("#8b8882", "#dedcd7"),
    "#4a4036": ("#8b8882", "#cfcdc8"),
    "#5c5347": ("#8b8882", "#b3b0aa"),
    "#6d6458": ("#8b8882", "#a09d97"),
    "#6f6256": ("#8b8882", "#a3a09a"),
    "#766c60": ("#8b8882", "#a3a09a"),
    "#777168": ("#8b8882", "#a09d97"),
    "#7d7264": ("#8b8882", "#b3b0aa"),
    "#8a7b6a": ("#8b8882", "#8b8882"),
    "#8a7b6b": ("#8b8882", "#8b8882"),
    "#8a7c6b": ("#8b8882", "#8b8882"),
    "#8a7d6f": ("#8b8882", "#8b8882"),
    "#8a7f71": ("#8b8882", "#8b8882"),
    "#898781": ("#8b8882", "#8b8882"),
    "#b3a795": ("#8b8882", "#6b6963"),
    "#a49a8c": ("#8b8882", "#7d7a74"),
    "#aaa296": ("#8b8882", "#7d7a74"),
    "#92887a": ("#8b8882", "#7d7a74"),
    "#9aa4aa": ("#8b8882", "#8f9aa0"),
    # 墨绿点缀：按钮底色保持深绿，文字/小色块翻浅
    "#496552": ("#2f5a41", "#8fbf9a"),
    "#3f5748": ("#2a4f39", "#7fb894"),
    "#3f5a47": ("#6f9a63", "#7fb894"),
    "#4a6b57": ("#6f9a63", "#8fbf9a"),
    "#4a6b3d": ("#6f9a63", "#8fbf9a"),
    "#3f6a48": ("#6f9a63", "#8fbf9a"),
    "#3f7a34": ("#6f9a63", "#8fbf9a"),
    "#1d6a32": ("#6f9a63", "#8fbf9a"),
    "#1b6b3a": ("#6f9a63", "#8fbf9a"),
    "#28623c": ("#6f9a63", "#8fbf9a"),
    "#6f9a63": ("#6f9a63", "#8fbf9a"),
    "#7d9a84": ("#6f9a63", "#8fbf9a"),
    "#199e70": ("#232328", "#6fcf9a"),
    "#18a058": ("#232328", "#6fcf9a"),
    # 红/警示：文字翻浅；小色块（圆点/状态条）也翻浅，暗色下才看得见
    "#8a3b32": ("#c9705f", "#e08b7d"),
    "#8d2f28": ("#c9705f", "#eba79b"),
    "#8a4a42": ("#c9705f", "#e08b7d"),
    "#9d3428": ("#c9705f", "#e08b7d"),
    "#7a352d": ("#c9705f", "#e0a49a"),
    "#a13f35": ("#c9705f", "#e08b7d"),
    "#a24a3f": ("#c9705f", "#e08b7d"),
    "#a33": ("#c9705f", "#e08b7d"),
    "#a33e35": ("#c9705f", "#e08b7d"),
    "#a3423a": ("#c9705f", "#e08b7d"),
    "#a4453c": ("#c9705f", "#e08b7d"),
    "#c43d35": ("#c9705f", "#e58b80"),
    "#d3a49e": ("#966a62", "#e0a49a"),
    # 蓝/中性信息
    "#46566b": ("#232328", "#9db8d8"),
    "#34556f": ("#232328", "#9db8d8"),
    "#1d4e89": ("#232328", "#7fb0e6"),
    "#2563eb": ("#232328", "#6ba4ee"),
    "#3987e5": ("#232328", "#6ba4ee"),
    "#6ba4ee": ("#232328", "#6ba4ee"),
    "#d95926": ("#232328", "#e08b5a"),
    # 琥珀
    "#9a5b12": ("#232328", "#d9a441"),
    "#a9762f": ("#232328", "#d9a441"),
    "#805414": ("#232328", "#c8922f"),
    "#c8a45c": ("#232328", "#d9a441"),
    "#d6a24a": ("#232328", "#d9a441"),
    "#f5a524": ("#b8860b", "#d9a441"),
    # 表面：底色层次
    "#ffffff": ("#14141a", "#f2f2f0"),
    "#e7e0d2": ("#16161a", "#e6e4e0"),
    "#ddd2c0": ("#1b1b20", "#e6e4e0"),
    "#f4efe4": ("#1e1e23", "#e6e4e0"),
    "#faf6ed": ("#232329", "#e6e4e0"),
    "#fdfaf3": ("#26262c", "#e6e4e0"),
    "#f8f4ea": ("#232329", "#e6e4e0"),
    "#f7f2e8": ("#212126", "#e6e4e0"),
    "#fbf8f1": ("#26262c", "#e6e4e0"),
    "#f0efec": ("#1e1e23", "#e6e4e0"),
    "#f3eee4": ("#24242a", "#e6e4e0"),
    "#f4efe6": ("#24242a", "#e6e4e0"),
    "#f4efe5": ("#24242a", "#e6e4e0"),
    "#f5f1e8": ("#24242a", "#e6e4e0"),
    "#f2ebdf": ("#232329", "#e6e4e0"),
    "#f1ece1": ("#2b2b32", "#e6e4e0"),
    "#f0ece3": ("#2a2a31", "#e6e4e0"),
    "#f1ede2": ("#2a2a31", "#e6e4e0"),
    "#f1ebe0": ("#2a2a31", "#e6e4e0"),
    "#efe8db": ("#2b2b32", "#e6e4e0"),
    "#efe6d6": ("#2b2b32", "#e6e4e0"),
    "#efe4cf": ("#2c2b31", "#e6e4e0"),
    "#e4d9c4": ("#2b2b32", "#e6e4e0"),
    "#e4ded3": ("#2b2b32", "#e6e4e0"),
    "#e4dccd": ("#2e2e35", "#e6e4e0"),
    "#ece4d7": ("#2e2e35", "#e6e4e0"),
    "#e6ded0": ("#2e2e35", "#e6e4e0"),
    "#e8e0d4": ("#2b2b32", "#e6e4e0"),
    "#e8e0d2": ("#2b2b31", "#e6e4e0"),
    "#e3d9c6": ("#2b2b31", "#e6e4e0"),
    "#e3dccf": ("#2c2c33", "#e6e4e0"),
    "#e2d9c9": ("#26262c", "#e6e4e0"),
    "#e2d9c8": ("#2b2b31", "#e6e4e0"),
    "#e0d6c6": ("#2a2a30", "#e6e4e0"),
    "#ece9e2": ("#2b2b31", "#e6e4e0"),
    "#ddd7cc": ("#2f2f36", "#e6e4e0"),
    "#f7f3eb": ("#26262c", "#e6e4e0"),
    "#f6f1e8": ("#232329", "#e6e4e0"),
    "#f6efe2": ("#232329", "#e6e4e0"),
    "#f0eae2": ("#24242a", "#e6e4e0"),
    "#f0f3eb": ("#232a26", "#e6e4e0"),
    "#eef3ee": ("#212a24", "#e6e4e0"),
    "#e2ecdf": ("#212a22", "#e6e4e0"),
    "#e5eadf": ("#212a22", "#e6e4e0"),
    "#dcead9": ("#212a22", "#e6e4e0"),
    "#d5efd2": ("#1f3324", "#e6e4e0"),
    "#f0e2df": ("#32221f", "#e6e4e0"),
    "#f6d9d2": ("#3a2420", "#e6e4e0"),
    "#f6d4ce": ("#3b2320", "#e6e4e0"),
    "#f8efe8": ("#2f2723", "#e6e4e0"),
    "#f7f1e2": ("#2e2a1f", "#e6e4e0"),
    "#fff5df": ("#322c1f", "#e6e4e0"),
    "#ffe08a": ("#6b5312", "#e6e4e0"),
    "#dfe4ea": ("#232a33", "#e6e4e0"),
    # 线条
    "#d4c6b4": ("#38383f", "#e6e4e0"),
    "#ded4c4": ("#38383f", "#e6e4e0"),
    "#cfc3b0": ("#43434b", "#e6e4e0"),
    "#cbbda6": ("#43434b", "#e6e4e0"),
    "#cbbda8": ("#45454d", "#e6e4e0"),
    "#c7bdae": ("#4a4a52", "#e6e4e0"),
    "#c7bcaa": ("#4a4a52", "#e6e4e0"),
    "#cfc4b3": ("#45454d", "#e6e4e0"),
    "#cfc4b2": ("#45454d", "#e6e4e0"),
    "#cfc8ba": ("#3a3a41", "#e6e4e0"),
    "#c7b89f": ("#4a4a52", "#e6e4e0"),
    "#c3c2b7": ("#3a3a41", "#e6e4e0"),
    "#d8cdbb": ("#33333a", "#e6e4e0"),
    "#d8cbb8": ("#33333a", "#e6e4e0"),
    "#ddd0bb": ("#33333a", "#e6e4e0"),
    "#ddd2bc": ("#33333a", "#e6e4e0"),
    "#a9b8a5": ("#3f5a48", "#e6e4e0"),
    "#aebfac": ("#4a6b52", "#e6e4e0"),
    "#c9d6cd": ("#3f5a48", "#e6e4e0"),
    "#b8c4cc": ("#3a4753", "#e6e4e0"),
    "#a9bfd2": ("#3f5a6e", "#e6e4e0"),
    # 代码块
    "#2f3330": ("#16161a", "#e8e4da"),
    "#e8e4da": ("#16161a", "#dedcd7"),
    # 画布/极深色保持
    "#0d0d0d": ("#0d0d0d", "#e6e4e0"),
    "#1a1a19": ("#1a1a19", "#e6e4e0"),
    "#111111": ("#111111", "#e6e4e0"),
    "#2c2c2a": ("#2c2c2a", "#e6e4e0"),
    "#383835": ("#383835", "#d0cec9"),
    # 3D 画布上的图例点：本来就靠亮色区分，暗色下也保持亮
    "#3987e5": ("#3987e5", "#6ba4ee"),
    "#d95926": ("#d95926", "#e08b5a"),
    "#199e70": ("#199e70", "#6fcf9a"),
}


def expand(raw: str) -> str:
    value = raw.lower()
    if len(value) == 4:
        value = "#" + value[1] * 2 + value[2] * 2 + value[3] * 2
    return value


def rgb(value: str) -> tuple[int, int, int]:
    return int(value[1:3], 16), int(value[3:5], 16), int(value[5:7], 16)


def hsl(value: str) -> tuple[float, float, float]:
    r, g, b = (channel / 255 for channel in rgb(value))
    high, low = max(r, g, b), min(r, g, b)
    lightness = (high + low) / 2
    if high == low:
        return 0.0, 0.0, lightness
    delta = high - low
    saturation = delta / (1 - abs(2 * lightness - 1))
    if high == r:
        hue = ((g - b) / delta) % 6
    elif high == g:
        hue = (b - r) / delta + 2
    else:
        hue = (r - g) / delta + 4
    return hue * 60, saturation, lightness


def family(hue: float) -> str:
    if 70 <= hue <= 170:
        return "green"
    if hue >= 340 or hue <= 20:
        return "red"
    if 190 <= hue <= 265:
        return "blue"
    return "warm"


def to_hex(hue: float, saturation: float, lightness: float) -> str:
    hue = hue % 360
    c = (1 - abs(2 * lightness - 1)) * saturation
    x = c * (1 - abs((hue / 60) % 2 - 1))
    m = lightness - c / 2
    if hue < 60:
        rgbv = (c, x, 0)
    elif hue < 120:
        rgbv = (x, c, 0)
    elif hue < 180:
        rgbv = (0, c, x)
    elif hue < 240:
        rgbv = (0, x, c)
    elif hue < 300:
        rgbv = (x, 0, c)
    else:
        rgbv = (c, 0, x)
    return "#" + "".join(f"{round((v + m) * 255):02x}" for v in rgbv)


def role_of(context: str) -> str:
    """看颜色前面的属性名，判断它当表面色、描边色还是文字色。"""
    tail = re.split(r"[;{]", context)[-1]
    prop = tail.split(":", 1)[0].strip().lower()
    if prop.startswith(("background", "box-shadow")):
        return "s"
    if prop.startswith(("border", "outline")):
        return "b"
    return "t"


def mix(first: str, second: str, ratio: float) -> str:
    a = rgb(first)
    b = rgb(second)
    return "#" + "".join(f"{round(x + (y - x) * ratio):02x}" for x, y in zip(a, b))


def border_value(value: str, surface_dark: str, text_dark: str) -> str:
    """描边色：中性暖灰走深灰一档；带彩色的取中间饱和度。"""
    hue, saturation, lightness = hsl(value)
    if family(hue) == "warm" and saturation < 0.36:
        # 暖灰描边：固定落在 #2a2a30 ~ #45454d 区间，比卡片略亮一档
        target = 0.17 + min(0.12, lightness * 0.16)
        return to_hex(250, 0.05, target)
    return mix(surface_dark, text_dark, 0.45)


def fallback(value: str, role: str, rank: int) -> str:
    hue, saturation, lightness = hsl(value)
    kind = family(hue)
    if role == "t":
        if lightness > 0.6:
            return to_hex(hue, min(saturation, 0.2), 0.9)
        if kind == "green":
            return to_hex(hue, 0.34, min(0.72, lightness + 0.28))
        if kind == "red":
            return to_hex(hue, 0.42, 0.66)
        if kind == "blue":
            return to_hex(hue, 0.32, 0.68)
        return to_hex(240, 0.05, min(0.92, 0.55 + (0.6 - lightness) / 0.5 * 0.36))
    if lightness < 0.4:
        return to_hex(hue, min(saturation, 0.2), 0.12)
    target = 0.13 + rank * 0.018
    if kind == "green":
        return to_hex(hue, 0.22, target)
    if kind == "red":
        return to_hex(hue, 0.24, target)
    if kind == "blue":
        return to_hex(hue, 0.2, target)
    return to_hex(240, 0.05, target)


def collect() -> tuple[dict[tuple[str, str], str], list[tuple[Path, str]]]:
    """扫描源文件里的颜色。

    上一轮写进去的 var(--x-xxxxxx) 先在内存里还原成 hex，
    这样脚本可以反复跑，且不需要 theme.css 里保存明暗两套值。
    """
    files: list[tuple[Path, str]] = []
    for path in sorted(SRC.rglob("*")):
        if path.suffix not in {".vue", ".css"} or path == OUT:
            continue
        files.append((path, restore_tokens(path.read_text(encoding="utf-8"))))

    usage: dict[tuple[str, str], str] = {}
    for path, text in files:
        blocks = [text] if path.suffix == ".css" else [m[1] for m in STYLE_BLOCK.findall(text)]
        for block in blocks:
            for match in HEX.finditer(block):
                value = expand(match.group(0))
                role = role_of(block[max(0, match.start() - 160):match.start()])
                usage.setdefault((value, role), "")
    return usage, files


def build_tokens(usage: dict[tuple[str, str], str]) -> dict[str, tuple[str, str]]:
    """返回 令牌名 -> (明色, 暗色)。"""
    values = sorted({value for value, _ in usage})
    unknown = [value for value in values if value not in CURATED]
    # 未定色的按明度排队，暗色从深到浅铺开，保留层级关系。
    unknown.sort(key=lambda item: hsl(item)[2])
    ranked = {value: index for index, value in enumerate(unknown)}

    tokens: dict[str, tuple[str, str]] = {}
    for value, role in usage:
        prefix = {"s": "--s", "b": "--b", "t": "--t"}[role]
        name = f"{prefix}-{value.lstrip('#')}"
        if value in CURATED:
            surface, text = CURATED[value]
            if role == "s":
                dark = surface
            elif role == "t":
                dark = text
            else:
                dark = border_value(value, surface, text)
        else:
            surface = fallback(value, "s", ranked[value])
            text = fallback(value, "t", ranked[value])
            dark = {"s": surface, "t": text, "b": border_value(value, surface, text)}[role]
        tokens[name] = (value, dark)
    return tokens


def render(tokens: dict[str, tuple[str, str]]) -> str:
    lines = [
        "/* 自动生成，别手改：改配色改 scripts/theme_tokens.py 里的 CURATED 表，然后重跑脚本。",
        "   --s-* 是表面色（背景/边框），--t-* 是文字色。 */",
        ":root {",
        "  --shadow-rgb: 61, 52, 43;",
    ]
    for name in sorted(tokens):
        lines.append(f"  {name}: {tokens[name][0]};")
    lines.append("}")
    lines.append("")
    lines.append("html.theme-dark {")
    lines.append("  --shadow-rgb: 0, 0, 0;")
    for name in sorted(tokens):
        lines.append(f"  {name}: {tokens[name][1]};")
    lines.append("}")
    return "\n".join(lines) + "\n"


TOKEN_USE = re.compile(r"var\(--[sbt]-([0-9a-f]{6})\)")


def restore_tokens(text: str) -> str:
    """把上一轮写进去的 var(--x-xxxxxx) 还原成原始 hex，脚本才能反复跑。

    令牌名里存的就是原始色值，直接反解，不查 theme.css（那张表明暗两套都列了同名令牌，
    查错段落会把明色值写成暗色值）。
    """
    return TOKEN_USE.sub(lambda match: "#" + match.group(1), text)


def rewrite(tokens: dict[str, tuple[str, str]], check_only: bool) -> list[str]:
    lookup: dict[str, dict[str, str]] = {}
    for name, (light, _) in tokens.items():
        role = name[2]
        lookup.setdefault(light, {})[role] = name

    changed: list[str] = []

    def sub(match: re.Match) -> str:
        value = expand(match.group(0))
        roles = lookup.get(value)
        if not roles:
            return match.group(0)
        role = role_of(match.string[max(0, match.start() - 160):match.start()])
        name = roles.get(role) or roles.get("t") or roles.get("s")
        return f"var({name})"

    def shadow(match: re.Match) -> str:
        return f"rgba(var(--shadow-rgb), {match.group(1)})"

    for path, text in collect()[1]:
        if path.suffix == ".css":
            new_text = HEX.sub(sub, text)
        else:
            def patch(match: re.Match) -> str:
                return match.group(1) + HEX.sub(sub, match.group(2)) + match.group(3)
            new_text = STYLE_BLOCK.sub(patch, text)
        new_text = SHADOW.sub(shadow, new_text)
        if new_text != text:
            changed.append(str(path.relative_to(ROOT)))
            if not check_only:
                path.write_text(new_text, encoding="utf-8")
    return changed


if __name__ == "__main__":
    check_only = "--check" in sys.argv

    usage, files = collect()
    tokens = build_tokens(usage)
    if not check_only:
        OUT.write_text(render(tokens), encoding="utf-8")
    touched = rewrite(tokens, check_only)
    print(f"tokens -> {OUT} ({len(tokens)} 个)")
    print(("会改: " if check_only else "已改: ") + ", ".join(touched))
