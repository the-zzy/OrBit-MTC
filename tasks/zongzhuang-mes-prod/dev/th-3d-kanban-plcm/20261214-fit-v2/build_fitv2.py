#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""把基板 fit-v2 的看板缩放改动，同步到总装正式库的现网定义上。

口径
----
基板 fit-v2 与总装现网「除取数源外同一份代码」，差别只有三处：
  1) 取数源互换（JB ↔ TV，本库 ↔ 跨实例）
  2) 基板多了 BEGIN TRY / END CATCH
  3) 基板的看板 JS 尾部是 fit-v2 版本（总装还是 v0）

所以这里**不动总装的取数源**，只把 2) 和 3) 搬过去 —— 不能直接拿基板的 deploy.sql
覆盖总装（那会把取数源也换掉）。

用法
----
    .venv/Scripts/python.exe -I -X utf8 build_fitv2.py
"""

import hashlib
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[4]
JB = ROOT / "tasks" / "jiban-mes-prod" / "dev" / "th-3d-kanban-plcm" / "20261214-fit-v2" / "deploy.sql"
BEFORE = HERE / "before.sql"

HEADER = """-- =====================================================================
-- 总装 3D 温湿度看板：缩放 fit-v2（与基板同一份实现，取数源保持总装原样）
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 口径：基板 fit-v2 已于 2026-12-14 09:07 发布（编号 4490ce96d23d4a978bdfd49776d99b2d）。
--   本次把**看板 JS 尾部 + BEGIN TRY/CATCH** 同步到总装，取数源（总装本库 + 跨实例读
--   基板二层）**一行不动** —— 不能直接拿基板 deploy.sql 覆盖总装。
--
-- 改动：
--   1) 看板 JS 尾部换成 fit-v2：图表初始化后按自身标记绑定，按文档可视区等比居中、
--      预留与左侧相同的右边距；未绑定空位隐藏功能保留。
--   2) 过程加 BEGIN TRY / END CATCH，异常报错并 RETURN -1。
-- 其余逻辑、参数、分块返回格式、跨库取数一律不动。
-- 回滚：rollback.sql（= 发布前总装现网原文改 ALTER）
-- =====================================================================
"""

CATCH_BLOCK = """    END TRY
    BEGIN CATCH
        DECLARE @ErrMsg NVARCHAR(2048) = N'ServerMessage:' + ERROR_MESSAGE();
        RAISERROR(N'%s', 16, 1, @ErrMsg);
        RETURN -1;
    END CATCH
END"""


def norm(t):
    return t.replace("\r\n", "\n").strip()


def main():
    jb = norm(JB.read_text(encoding="utf-8"))
    zz = norm(BEFORE.read_text(encoding="utf-8"))

    # 1) 取基板 fit-v2 的 JS 尾部块：从 "+ N'");" 到 "+ N'return o})();';"
    jb_lines = jb.splitlines()
    start = end = None
    for i, l in enumerate(jb_lines):
        s = l.strip()
        if start is None and s == "+ N'\");'":
            start = i
        if s == "+ N'return o})();';":
            end = i
    if start is None or end is None or end <= start:
        print("没找到基板 fit-v2 的 JS 尾部块")
        return 2
    js_block = "\n".join(jb_lines[start:end + 1])

    # 2) 总装现网里的 v0 尾部行
    zz_lines = zz.splitlines()
    tail_idx = [i for i, l in enumerate(zz_lines)
                if "for(var i=0;i<K.length;i++)s=s.split(K[i]).join(D[i]);var o=eval(s);return o})();" in l]
    if len(tail_idx) != 1:
        print("总装现网里 v0 尾部行命中 %d 次" % len(tail_idx))
        return 3
    ti = tail_idx[0]

    new_lines = zz_lines[:ti] + js_block.splitlines() + zz_lines[ti + 1:]
    new = "\n".join(new_lines)

    # 3) BEGIN TRY
    head_old = "BEGIN\n    SET NOCOUNT ON;"
    if new.count(head_old) != 1:
        print("头部锚点命中 %d 次" % new.count(head_old))
        return 4
    new = new.replace(head_old, "BEGIN\n    BEGIN TRY\n    SET NOCOUNT ON;", 1)

    # 4) 末尾 END CATCH
    tail_old = "    END\n    RETURN 0;\nEND"
    if new.count(tail_old) != 1:
        print("尾部锚点命中 %d 次" % new.count(tail_old))
        return 5
    new = new.replace(tail_old, "    END\n    RETURN 0;\n" + CATCH_BLOCK, 1)

    # 5) CREATE → ALTER，加头部说明
    if new.count("CREATE PROCEDURE dbo.WebAPI_THKanbanFlash") != 1:
        print("CREATE 头异常")
        return 6
    new = new.replace("CREATE PROCEDURE dbo.WebAPI_THKanbanFlash",
                      "ALTER PROCEDURE dbo.WebAPI_THKanbanFlash", 1)

    deploy = HEADER + new + "\n"
    rollback = norm(BEFORE.read_text(encoding="utf-8")).replace(
        "CREATE PROCEDURE dbo.WebAPI_THKanbanFlash",
        "ALTER PROCEDURE dbo.WebAPI_THKanbanFlash", 1) + "\n"

    (HERE / "deploy.sql").write_text(deploy, encoding="utf-8")
    (HERE / "rollback.sql").write_text(rollback, encoding="utf-8")

    def sha(p):
        return hashlib.sha256(Path(p).read_bytes()).hexdigest().upper()

    (HERE / "sha256.txt").write_text(
        "%s deploy.sql\n%s rollback.sql\n%s before.sql\n"
        % (sha(HERE / "deploy.sql"), sha(HERE / "rollback.sql"), sha(BEFORE)), encoding="utf-8")

    (HERE / "publish.json").write_text(json.dumps({
        "source": "zongzhuang-mes-prod",
        "paths": ["tasks/zongzhuang-mes-prod/dev/th-3d-kanban-plcm/20261214-fit-v2/deploy.sql"],
        "procedures": ["dbo.WebAPI_THKanbanFlash"],
        "expected_result": ("deploy.sql 修改总装 Flash 过程一项，业务表写入 0 行。看板按可视区等比居中，"
                            "保留未绑定空位隐藏；取数源（总装本库 + 跨实例读基板二层）不变。"),
        "evidence": [
            "tasks/zongzhuang-mes-prod/dev/th-3d-kanban-plcm/20261214-fit-v2/before.sql",
            "tasks/zongzhuang-mes-prod/dev/th-3d-kanban-plcm/20261214-fit-v2/rollback.sql",
            "tasks/zongzhuang-mes-prod/dev/th-3d-kanban-plcm/20261214-fit-v2/verification.md",
            "tasks/zongzhuang-mes-prod/dev/th-3d-kanban-plcm/20261214-fit-v2/sha256.txt",
        ],
    }, ensure_ascii=False, indent=2), encoding="utf-8")

    print("deploy 长度：", len(deploy), " rollback 长度：", len(rollback))
    print("JS 尾部块行数：", len(js_block.splitlines()))
    return 0


if __name__ == "__main__":
    sys.exit(main())
