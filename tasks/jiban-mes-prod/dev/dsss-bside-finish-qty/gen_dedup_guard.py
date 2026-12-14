"""按现网定义生成「B 面重复扫描防重」修复件与回滚件。

改两处（口径相同：同一批号 + 同一面别 + 同一规格才算重复）：
  1. 单板扫描的早退判断（第 416 行附近）：规格条件由固定值改成「与本次扫描的规格相同」。
  2. 游标循环体开头：提交条码(SUBMIT)批量写入前逐板判重，重复的板跳过
     （不写记录、不过站、不加 PCBOnSMT.BUsedQty），整批照常返回成功。

第 2 处才是真正止血的地方：拼板产品单板扫描只把批号攒进 @HideList 就返回，
记录是扫 SUBMIT 时由游标循环写的，而那一段原先完全没有判重。

用法：.venv/Scripts/python.exe -I -X utf8 tasks/jiban-mes-prod/dev/dsss-bside-finish-qty/gen_dedup_guard.py
"""

from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[4]
LIVE = ROOT / "var/procs/jiban-mes-prod/Txn_AOIAutoScanBSide.sql"
OUT = ROOT / "tasks/jiban-mes-prod/dev/dsss-bside-finish-qty"

# ---- 第 1 处：单板扫描早退判断 ----
OLD_EXISTS = (
    "WHERE  LotSN = @LotSN AND Side = @Side AND SpecificationId = 'SPE10000019B' ) "
    "AND @LotSN NOT LIKE '5JB%'"
)
NEW_EXISTS = (
    "WHERE  LotSN = @LotSN AND Side = @Side "
    "AND ISNULL(SpecificationId, '') = ISNULL(@LotSpecificationId, '') ) "
    "AND @LotSN NOT LIKE '5JB%'"
)

# ---- 第 2 处：游标循环体 ----
DECL_ANCHOR = "    DECLARE @DCBotMinScanId CHAR(12) = '';"
LOOP_ANCHOR = (
    "    WHILE @@FETCH_STATUS = 0\n"
    "    BEGIN\n"
    "        IF ISNULL(@PSpecificationId, '') = 'SPE10000019B' --aoi 炉前"
)
LOOP_GUARD_OPEN = (
    "    WHILE @@FETCH_STATUS = 0\n"
    "    BEGIN\n"
    "        -- 2026-12-11 重复扫描防重：同一批号 + 同一面别 + 同一规格已经扫过，则跳过本板\n"
    "        --   不写 DCBotMinScan、不过站、不加 PCBOnSMT.BUsedQty，也不中断整批提交\n"
    "        IF NOT EXISTS ( SELECT  1\n"
    "                        FROM    dbo.DCBotMinScan WITH (NOLOCK)\n"
    "                        WHERE   LotSN = @PLotSN\n"
    "                                AND Side = @Side\n"
    "                                AND ISNULL(SpecificationId, '') = ISNULL(@PSpecificationId, '') )\n"
    "        BEGIN\n"
    "        IF ISNULL(@PSpecificationId, '') = 'SPE10000019B' --aoi 炉前"
)
LOOP_GUARD_CLOSE = (
    "        END\n"
    "        ELSE\n"
    "        BEGIN\n"
    "            SET @SkipList = @SkipList + @PLotSN + ';';\n"
    "        END;\n"
    "\n"
)
LAST_FETCH = "        FETCH NEXT FROM cursor2"
TAIL_ANCHOR = "    -- 2026-12-10 修正：按批号去重后再求和"
TAIL_APPEND = (
    "    IF ISNULL(@SkipList, '') <> ''\n"
    "        SET @I_ReturnMessage = @I_ReturnMessage + ' 已跳过重复批号：' + @SkipList;\n"
    "\n"
)

FIX_HEADER = """-- =============================================
-- 变更：炉后自动检查 B 面重复扫描防重（2026-12-11）
-- 变更点（两处，口径相同：同一批号 + 同一面别 + 同一规格才算重复）
--   1) 单板扫描的早退判断：规格条件由固定的 `SpecificationId = 'SPE10000019B'`
--      改成 `ISNULL(SpecificationId,'') = ISNULL(@LotSpecificationId,'')`。
--   2) 游标循环体开头加逐板判重：扫提交条码(SUBMIT)批量写入前，
--      已扫过的板跳过（不写记录、不过站、不加 PCBOnSMT.BUsedQty），整批照常返回成功。
-- 原因：
--   原写法只认炉后目检这一种规格。16 位板码没有 Lot 记录，规格是 12 个空格，
--   判断永远不命中，同一批号被 AOI 反复出结果文件时一行行重复写入 DCBotMinScan。
--   而拼板产品单板扫描只把批号攒进 @HideList 就返回，记录是扫 SUBMIT 时由游标循环写的，
--   那一段原先完全没有判重 —— 实测 2026-12-11 08:38:16.450 一次提交写 4 块板，
--   08:39:06.453 又一次提交把其中 3 块重写了一遍。
--   实测 2026-12-11：工单 001011270116 B 面 5668 行 / 4843 个批号，单个批号最多被扫 28 次；
--   工单 001011279507（规格=SPE10000019B）1742 行 / 1742 批号，零重复。
-- 为什么是「同规格」而不是「空规格也算重复」：
--   同一批号会跨工序各扫一次。工单 00101272906 的板码 1011272906-00242~00266
--   在 2026-11-04 先以空规格扫了两次，22:42 有了 Lot 记录后又按炉后目检(SPE10000019B)扫了一次；
--   托批 5JB 更是先炉前(SPE10000025P)再炉后目检(SPE10000019B)。
--   规格不同 = 工序不同，必须放行，否则卡线。
--   '5JB%' 排除项保持不变。
-- 其余逻辑逐字不动（仅 CREATE PROCEDURE 改写为 ALTER PROCEDURE，换行统一为 CRLF）。
-- 回滚见同目录 Txn_AOIAutoScanBSide.dedup-guard.rollback.sql
-- =============================================

"""

ROLLBACK_HEADER = """-- =============================================
-- 回滚：撤销 2026-12-11「B 面重复扫描防重」
-- 内容为变更前的现网定义（2026-12-10 版），仅 CREATE PROCEDURE 改写为 ALTER PROCEDURE
-- =============================================

"""


def read_live() -> str:
    return LIVE.read_text(encoding="utf-8-sig").replace("\r\n", "\n").replace("\r", "\n")


def to_alter(text: str) -> str:
    return text.replace(
        "CREATE PROCEDURE [dbo].[Txn_AOIAutoScanBSide]",
        "ALTER PROCEDURE [dbo].[Txn_AOIAutoScanBSide]",
        1,
    )


def write(path: Path, text: str) -> None:
    path.write_text(text.replace("\r\n", "\n").replace("\n", "\r\n"), encoding="utf-8", newline="")


def apply_loop_guard(text: str) -> str:
    if text.count(DECL_ANCHOR) != 1:
        raise SystemExit("声明锚点不唯一，先核对")
    text = text.replace(DECL_ANCHOR, DECL_ANCHOR + "\n    DECLARE @SkipList NVARCHAR(MAX) = '';", 1)

    if text.count(LOOP_ANCHOR) != 1:
        raise SystemExit("游标循环锚点不唯一，先核对")
    text = text.replace(LOOP_ANCHOR, LOOP_GUARD_OPEN, 1)

    idx = text.rindex(LAST_FETCH)
    text = text[:idx] + LOOP_GUARD_CLOSE + text[idx:]

    if text.count(TAIL_ANCHOR) != 1:
        raise SystemExit("末尾锚点不唯一，先核对")
    return text.replace(TAIL_ANCHOR, TAIL_APPEND + TAIL_ANCHOR, 1)


def main() -> None:
    live = read_live()
    if live.count(OLD_EXISTS) != 1:
        raise SystemExit("现网定义里没找到预期的单板防重判断（或不唯一），先核对")

    fixed = live.replace(OLD_EXISTS, NEW_EXISTS, 1)
    fixed = apply_loop_guard(fixed)

    write(OUT / "Txn_AOIAutoScanBSide.dedup-guard.rollback.sql", ROLLBACK_HEADER + to_alter(live))
    write(OUT / "Txn_AOIAutoScanBSide.dedup-guard.sql", FIX_HEADER + to_alter(fixed))

    print("生成完成：")
    for name in ("Txn_AOIAutoScanBSide.dedup-guard.sql", "Txn_AOIAutoScanBSide.dedup-guard.rollback.sql"):
        print("  ", (OUT / name).relative_to(ROOT).as_posix())


if __name__ == "__main__":
    main()
