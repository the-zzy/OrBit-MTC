"""总装温湿度第一批 · 测试库行为验证一键脚本（runbook 步骤 0~8 自动执行）。

用途：补齐 SQL 审查（编号 ac4b20d1d04f40f699132421979ce1a1，deploy=true）要求的
「测试库写行为实测证据」。脚本在**测试库** zongzhuang-mes-test 上跑完 8 步，
结果写同目录 BEHAVIOR-RESULT.md（可直接交回给 Agent 补进 VERIFICATION.md）。

用法（在仓库根执行，只需一次）：
    .venv/Scripts/python.exe -I tasks/zongzhuang-mes-prod/dev/th-3d-kanban-plcm/run-behavior-test.py

注意：
- 只连测试库，不连正式库；凭据由 scripts/secret_env.py 自己加载，不打印。
- 脚本会改测试库（新增 5 行台账 + 1 行码表 + 改 1 个过程），最后一步用回滚脚本复原。
- 正式库不受影响。
"""
from __future__ import annotations

import datetime as dt
import re
import sys
from pathlib import Path

TASK = Path(__file__).resolve().parent
ROOT = TASK.parents[3]          # tasks/<env>/dev/<功能> → 仓库根
sys.path.insert(0, str(ROOT / "scripts"))

from sql_put import connect, split_reviewed_batches  # noqa: E402

ENV = "zongzhuang-mes-test"
SQL_DIR = TASK / "sql"
F_02A = SQL_DIR / "02a-THPlatform_ViewList.sql"
F_02B = SQL_DIR / "02b-tpdd-insert-plc-devices.sql"
F_RB = SQL_DIR / "02b-tpdd-insert-plc-devices-rollback.sql"
OUT = TASK / "BEHAVIOR-RESULT.md"

log: list[str] = []
tables: list[tuple[str, list[str], list[tuple]]] = []


def note(msg: str) -> None:
    print(msg)
    log.append(msg)


def query(conn, sql: str):
    cur = conn.cursor()
    cur.execute(sql)
    cols = [d[0] for d in cur.description] if cur.description else []
    rows = cur.fetchall() if cur.description else []
    while cur.nextset():
        pass
    return cols, rows


def exec_file(conn, path: Path, overrides: dict[str, str] | None = None):
    """按 GO 切批执行一个 SQL 文件，返回最后一批的结果集 (cols, rows)。"""
    text = path.read_text(encoding="utf-8-sig")
    for old, new in (overrides or {}).items():
        if old not in text:
            raise SystemExit(f"替换目标不存在：{old!r}（文件 {path.name}）")
        text = text.replace(old, new)
    last = ([], [])
    for i, batch in enumerate(split_reviewed_batches(text), 1):
        cur = conn.cursor()
        cur.execute(batch)
        cols = [d[0] for d in cur.description] if cur.description else []
        rows = cur.fetchall() if cur.description else []
        while cur.nextset():
            pass
        note(f"  · {path.name} 批{i} ok")
        if cols:
            last = (cols, rows)
    return last


def baseline(conn) -> tuple[list[str], list[tuple]]:
    return query(conn, """
SELECT (SELECT COUNT(*) FROM dbo.TemperatureDevice) AS DevRows,
       (SELECT COUNT(*) FROM dbo.TemperatureDevice WHERE Platform='PLC') AS PlcRows,
       (SELECT COUNT(*) FROM dbo.TemperatureDevice
         WHERE RTRIM(SN) IN ('3007667','SZ4F1M','SZ4F8-1M','SZ5F1M','SZ5F7M')) AS TargetRows,
       (SELECT COUNT(*) FROM dbo.UserCode
         WHERE ParentUserCodeId='URC1000003T0') AS TypeRows,
       (SELECT COUNT(*) FROM dbo.UserCode
         WHERE ParentUserCodeId='URC1000003T0' AND RTRIM(UserCodeName)=N'PLCM 温湿度') AS SameNameRows
""")


def call_viewlist(conn):
    """实调 dbo.THPlatform_ViewList：返回 (返回码, 消息, 下拉值列表)。"""
    cur = conn.cursor()
    cur.execute("DECLARE @M NVARCHAR(MAX) = N''; DECLARE @R INT;")
    while cur.nextset():
        pass
    cur.execute("""
DECLARE @M NVARCHAR(MAX) = N'';
DECLARE @R INT;
EXEC @R = dbo.THPlatform_ViewList @QueryParameter = N'', @I_ReturnMessage = @M OUTPUT;
SELECT @R AS Rc, @M AS Msg;
""")
    cols = [d[0] for d in cur.description]
    rows = cur.fetchall()
    while cur.nextset():
        pass
    rc = int(rows[0][0]) if rows else -999
    msg = str(rows[0][1]) if rows else ""
    cur.execute("EXEC dbo.THPlatform_ViewList @QueryParameter = N'';")
    values = [r[0] for r in cur.fetchall()]
    while cur.nextset():
        pass
    return rc, msg, values


def fmt_table(cols, rows) -> str:
    if not cols:
        return "（无结果集）"
    out = ["| " + " | ".join(cols) + " |", "|" + "|".join(["---"] * len(cols)) + "|"]
    for r in rows:
        out.append("| " + " | ".join("" if v is None else str(v) for v in r) + " |")
    return "\n".join(out)


def main() -> int:
    conn = connect(ENV)
    conn.autocommit(True)
    steps: list[str] = []
    new_user_code_id = ""

    try:
        # 步骤 0 · 基线
        cols, rows = baseline(conn)
        note("步骤 0 基线：" + str(rows[0]))
        steps.append("### 步骤 0 · 执行前基线\n\n" + fmt_table(cols, rows))

        # 步骤 1 · 02a + 实调
        exec_file(conn, F_02A)
        rc, msg, values = call_viewlist(conn)
        note(f"步骤 1 实调：Rc={rc} Msg={msg} 下拉={values}")
        steps.append(
            "### 步骤 1 · 02a 执行 + 实调 THPlatform_ViewList\n\n"
            f"- 返回码：`{rc}`（期望 0）\n- 消息：`{msg}`（期望 `ServerMessage:操作成功`）\n"
            f"- 下拉值：`{values}`（期望 3 个：1weilian / quectel / PLC）\n"
        )

        # 步骤 2 · 02b 首次
        cols, rows = exec_file(conn, F_02B)
        note("步骤 2 02b 首次输出：\n" + fmt_table(cols, rows))
        if cols and "NewUserCodeId" in cols:
            new_user_code_id = str(rows[0][cols.index("NewUserCodeId")] or "") if rows else ""
        steps.append(
            "### 步骤 2 · 02b 首次执行（末尾核对输出）\n\n" + fmt_table(cols, rows)
            + f"\n\n- 本次取到的码表主键 `NewUserCodeId` = `{new_user_code_id}`\n"
        )

        # 步骤 3 · 基线复核
        cols, rows = baseline(conn)
        note("步骤 3 基线复核：" + str(rows[0]))
        steps.append("### 步骤 3 · 执行后基线复核\n\n" + fmt_table(cols, rows))

        # 步骤 4 · 重跑幂等
        exec_file(conn, F_02A)
        cols2, rows2 = exec_file(conn, F_02B)
        note("步骤 4 重跑输出：\n" + fmt_table(cols2, rows2))
        cols, rows = baseline(conn)
        note("步骤 4 后基线：" + str(rows[0]))
        steps.append(
            "### 步骤 4 · 重跑 02a + 02b（幂等）\n\n" + fmt_table(cols2, rows2)
            + "\n\n重跑后基线：\n\n" + fmt_table(cols, rows)
        )

        # 步骤 5 · 取号失败中止（改坏 @ObjectName）
        step5 = ""
        try:
            exec_file(conn, F_02B, {"N'TemperatureDevice'": "N'ZZ_NoSuchObject_zz'"})
            step5 = "- 未按预期抛错（取号过程对不存在的对象名可能仍返回号）——需人工确认该分支\n"
        except Exception as exc:  # noqa: BLE001
            step5 = f"- 已按预期中止并抛错：`{exc}`\n"
        note("步骤 5 取号失败：" + step5.strip())
        cols, rows = baseline(conn)
        steps.append(
            "### 步骤 5 · 取号失败中止\n\n" + step5
            + "\n中止后基线（不应新增行）：\n\n" + fmt_table(cols, rows)
        )

        # 步骤 6 · 回滚（按主键填 NewUserCodeId）
        rb_text = F_RB.read_text(encoding="utf-8-sig")
        pattern = re.compile(r"DECLARE @NewUserCodeId CHAR\(12\) = ''")
        if not pattern.search(rb_text):
            raise SystemExit("回滚脚本里找不到 @NewUserCodeId 的声明行，未改动")
        rb_text = pattern.sub(f"DECLARE @NewUserCodeId CHAR(12) = '{new_user_code_id}'", rb_text, count=1)
        rb_tmp = TASK / ".rollback-filled.sql"
        rb_tmp.write_text(rb_text, encoding="utf-8")
        cols6, rows6 = exec_file(conn, rb_tmp)
        rb_tmp.unlink(missing_ok=True)
        note("步骤 6 回滚输出：\n" + fmt_table(cols6, rows6))
        cols, rows = baseline(conn)
        rc, msg, values = call_viewlist(conn)
        note(f"步骤 6 后基线：{rows[0]} 下拉={values}")
        steps.append(
            "### 步骤 6 · 回滚（@NewUserCodeId 已填）\n\n" + fmt_table(cols6, rows6)
            + "\n\n回滚后基线（期望全 0 / 原值）：\n\n" + fmt_table(cols, rows)
            + f"\n\n- 回滚后下拉：`{values}`（期望 2 个：1weilian / quectel）\n"
        )

        # 步骤 7 · 回滚重跑
        rb_text = pattern.sub(f"DECLARE @NewUserCodeId CHAR(12) = '{new_user_code_id}'", rb_text, count=1)
        rb_tmp = TASK / ".rollback-filled.sql"
        rb_tmp.write_text(rb_text, encoding="utf-8")
        cols7, rows7 = exec_file(conn, rb_tmp)
        rb_tmp.unlink(missing_ok=True)
        cols, rows = baseline(conn)
        note(f"步骤 7 回滚重跑后基线：{rows[0]}")
        steps.append(
            "### 步骤 7 · 回滚脚本重复执行（幂等）\n\n" + fmt_table(cols7, rows7)
            + "\n\n重跑后基线：\n\n" + fmt_table(cols, rows)
        )

        # 步骤 8 · 复原核对
        steps.append(
            "### 步骤 8 · 复原核对\n\n" + fmt_table(cols, rows)
            + "\n\n期望：台账回到步骤 0 行数、`Platform='PLC'` = 0、目标 5 个 SN = 0、同名码表项 = 0、下拉 2 项。\n"
        )
    finally:
        conn.close()

    md = [
        "# 测试库行为验证实测结果（自动生成）",
        "",
        f"- 环境：`{ENV}`（总装 MES 测试）",
        f"- 生成时间：{dt.datetime.now():%Y-%m-%d %H:%M:%S}",
        "- 脚本：`run-behavior-test.py`（本目录）",
        "",
    ] + steps + ["", "## 执行日志", "", "```"] + log + ["```", ""]
    OUT.write_text("\n".join(md), encoding="utf-8")
    print(f"\n结果已写入 {OUT}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
