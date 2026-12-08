"""同步 v2.1 的状态到 FILES-INDEX / status / 需求卡。"""
from __future__ import annotations

from pathlib import Path

D = Path(__file__).resolve().parents[1]

# --- FILES-INDEX ---
p = D / "FILES-INDEX.md"
t = p.read_text(encoding="utf-8")
old = [l for l in t.splitlines() if l.startswith("| `ObjectScript.v2.cs`")]
assert old, "FILES-INDEX 找不到 ObjectScript.v2.cs 行"
new_v2 = (
    "| `ObjectScript.v2.cs` | 客户端脚本 **v2.1**：修 sheet 选择（ACE 的整表名 `正表$` 不能跳过，"
    "`_xlnm#_FilterDatabase` 命名区域才是坑）+ 日期识别加无年份月/日（`11/9` 用制表日期补年）+ "
    "日期行只在表头行上方找 + 优先目标 sheet；注释全用 `//`、源码无字面单引号 | "
    "⏳ **已本地验证通过（解析 1578 行 = 正式库 DIPPlan 1578 行），发布 SQL 已生成，尚未发布**；"
    "上一版 v2（`c7bde57e…`）已上线但只修了日期识别、没修 sheet 选择，现场仍报同一个错 |"
)
t = t.replace(old[0], new_v2, 1)

extra = (
    "| `tools/local-regression.md` | 本地回归怎么跑（编译 v2 源码 + 跑 sheet 探测 / 完整解析），含 2026-12-08 实测输出 | ✅ |"
    "| `tools/harness_sheet_probe.cs` | 本地回归用：打印 ACE schema 的 TABLE_NAME、各 sheet 的表头行/日期行/日期列、最终选中的 sheet | ✅ |"
    "| `tools/h3_parse_check.cs` | 本地回归用：跑完整解析，输出解析行数（判定口径 = 正式库 DIPPlan 行数） | ✅ |"
    "| `tools/patch_v21.py` / `tools/patch_v22.py` | v2.1 / v2.2 的补丁脚本（可复跑，便于追溯改动） | ✅ |"
)
anchor = "| `diagnose-2026-12-08.md` |"
idx = t.find(anchor)
end = t.find("\n", idx) + 1
t = t[:end] + extra + "\n" + t[end:]
p.write_text(t, encoding="utf-8")
print("FILES-INDEX 已更新")

# --- status-2026-12-03.md 第七节 ---
p = D / "status-2026-12-03.md"
t = p.read_text(encoding="utf-8")
t = t.replace(
    "## 七、2026-12-08 追加：客户端报错定位与 v2 脚本（**已上线**）",
    "## 七、2026-12-08 追加：客户端报错定位与 v2.1 脚本（**本地已修好，待发布**）",
    1,
)
old_line = "> - **状态**：v2 **已发布并上线正式库**（发布编号 `c7bde57e28d344438f37a4034267364d`，released；库内 `ObjectScript` 27908 字符，与本地 `ObjectScript.v2.cs` 逐字一致；已用真实客户端目录编译通过）。客户端需重开插件页/重登才会重新编译。"
new_line = (
    "> - **本地复现后的真根因**（用 PMC 11-09 原件 + 真客户端 DLL 跑回归）："
    "① ACE 对 xlsx 的 `TABLE_NAME` 返回带 `$` 的**整表名**（`正表$`），旧代码把带 `$` 的全跳过 → "
    "只剩 `_xlnm#_FilterDatabase` **自动筛选区域**（只有表头行往下，表头上面的日期行/星期行被切掉）→ 必然报「没找到日期行」；"
    "② 读整表后日期行是**无年份短日期文本**（`11/9`），不是序列号。\n"
    "> - **v2.1 修复**：整表名优先 + 跳过命名区域 + 无年份月/日用制表日期补年 + 日期行只在表头上方找 + 优先目标 sheet。"
    "本地回归：正表$ → 表头 r5、日期行 r3、日期列 40 个（2026-11-09~2026-12-18）、**解析 1578 行 = 正式库 DIPPlan 1578 行** ✅。\n"
    "> - **状态**：v2.1 已写好 + 本地验证通过 + 发布 SQL 已生成，**尚未发布**（上一版 v2 `c7bde57e…` 已上线但没修 sheet 选择，现场仍报同一个错）。"
    "回归方法见 `tools/local-regression.md`。"
)
if old_line in t:
    t = t.replace(old_line, new_line, 1)
else:
    t = t.replace(
        "> - **状态**：v2 **已发布并上线正式库**",
        "> - **状态**：v2.1 本地已修好（待发布）｜v2 曾发布（`c7bde57e…`）",
        1,
    )
p.write_text(t, encoding="utf-8")
print("status 已更新")

# --- 需求卡 ---
q = Path("tasks/requirements/req5-tooling-auto-replenish.md")
if q.is_file():
    s = q.read_text(encoding="utf-8")
    i = s.find("status: ")
    j = s.find("\n", i)
    s = s[:i] + (
        "status: 进行中（2026-12-08：客户端「Excel 里没找到日期行」已**本地复现并定位真根因**——"
        "ACE 返回的 sheet 整表名带 `$`（`正表$`）被旧代码跳过，只读到了自动筛选区域；且日期行是无年份短日期 `11/9`。"
        "v2.1 修好后本地回归**解析 1578 行 = 正式库 DIPPlan 1578 行**，发布 SQL 已生成、**待发布**；"
        "上一版 v2 已上线但只修了日期识别、没修 sheet 选择，现场仍报同一个错。"
        "MES 内事务对象层此前已上线（静态事务对象 `ToolingPrepCheck`(MTO1000001BB) + 6 参数 + 4 按钮 + 2 网格 + 2 个服务端过程 + 插件 TPCK，2026-12-04 同批）；"
        "**外部对接（企微/OA 推送）、自动建申请单、元对象、定时任务本期不做**）"
    ) + s[j:]
    q.write_text(s, encoding="utf-8")
    print("需求卡已更新")
else:
    print("需求卡未找到，跳过")
