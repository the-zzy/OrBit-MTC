#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""把基板 fit-v3 的看板改动，同步到总装正式库的现网定义上。

口径
----
基板 fit-v3 与总装现网（fit-v2）「除取数源外同一份代码」：
已验证「静态骨架 LZ 压缩 + 运行期还原」那一段（`DECLARE @b64` 到 JS 尾行）在两边**逐字相同**
（各 22760 字符）。V3 改的就是这一段：新的压缩模板 + 新解码器 + 新尾行，
取数源（总装本库 + 跨实例读基板二层）、参数、状态逻辑、分块输出都没动。

所以做法：把总装现网里这一段**整段替换**成基板 fit-v3 的同一段，其余一字不动。
不能直接拿基板 deploy.sql 覆盖总装（那会把取数源也换掉）。

用法
----
    .venv/Scripts/python.exe -I -X utf8 build_fitv3.py
"""

import hashlib
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[4]
JB = ROOT / "tasks" / "jiban-mes-prod" / "dev" / "th-3d-kanban-plcm" / "20261214-fit-v3" / "deploy.sql"
BEFORE = HERE / "before.sql"

HEADER = """-- =====================================================================
-- 总装 3D 温湿度看板：fit-v3（与基板同一份实现，取数源保持总装原样）
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 口径：基板 fit-v3 已于 2026-12-14 09:24 发布（编号 bfc63d914e9241cca097b06c1f96bfdf）。
--   两边「静态骨架 LZ 压缩 + 运行期还原」那一段改前逐字相同（各 22760 字符），
--   本次把该段**整段替换**为 fit-v3 版本（新版压缩模板 + 新解码器 + 新尾行），
--   取数源（总装本库 + 跨实例读基板二层）、参数、状态逻辑、分块输出**一行不动**。
--   不能直接拿基板 deploy.sql 覆盖总装 —— 那会把取数源也换掉。
--
-- 改动：同基板 fit-v3 —— 自适应看板配置 + 新版压缩模板，维持普通与分块输出和空位隐藏。
-- 回滚：rollback.sql（= 发布前总装现网原文改 ALTER）
-- =====================================================================
"""


def norm(t):
    return t.replace("\r\n", "\n").strip()


def region(txt, endmark):
    ls = txt.splitlines()
    s = e = None
    for i, l in enumerate(ls):
        if s is None and "静态骨架 LZ 压缩" in l:
            s = i
        if endmark in l:
            e = i
    if s is None or e is None or e <= s:
        raise SystemExit("骨架区段定位失败 s=%s e=%s" % (s, e))
    return s, e, ls


def main():
    jb3 = norm(JB.read_text(encoding="utf-8"))
    zz2 = norm(BEFORE.read_text(encoding="utf-8"))

    s3, e3, ls3 = region(jb3, "return eval(s)})();'")
    s2, e2, ls2 = region(zz2, "return o})();'")
    block_new = "\n".join(ls3[s3:e3 + 1])
    block_old = "\n".join(ls2[s2:e2 + 1])

    # 改前两边的区段必须逐字相同，否则不能整段替换
    jb2 = norm((ROOT / "tasks" / "jiban-mes-prod" / "dev" / "th-3d-kanban-plcm"
                / "20261214-fit-v3" / "before.sql").read_text(encoding="utf-8"))
    _, _, lsjb2 = region(jb2, "return o})();'")
    sb, eb, _ = region(jb2, "return o})();'")
    if "\n".join(lsjb2[sb:eb + 1]) != block_old:
        print("总装区段与基板 fit-v2 区段不一致，不能整段替换")
        return 2

    new = "\n".join(ls2[:s2] + block_new.splitlines() + ls2[e2 + 1:])

    if new.count("CREATE PROCEDURE dbo.WebAPI_THKanbanFlash") != 1:
        print("CREATE 头异常")
        return 3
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
        "paths": ["tasks/zongzhuang-mes-prod/dev/th-3d-kanban-plcm/20261214-fit-v3/deploy.sql"],
        "procedures": ["dbo.WebAPI_THKanbanFlash"],
        "expected_result": ("deploy.sql 单批 ALTER 修改总装 dbo.WebAPI_THKanbanFlash 一项，业务表写入 0 行。"
                            "生成自适应看板配置并使用新版压缩模板，维持普通与分块输出和空位隐藏；"
                            "取数源（总装本库 + 跨实例读基板二层）不变。"),
        "evidence": [
            "tasks/zongzhuang-mes-prod/dev/th-3d-kanban-plcm/20261214-fit-v3/before.sql",
            "tasks/zongzhuang-mes-prod/dev/th-3d-kanban-plcm/20261214-fit-v3/rollback.sql",
            "tasks/zongzhuang-mes-prod/dev/th-3d-kanban-plcm/20261214-fit-v3/verification.md",
            "tasks/zongzhuang-mes-prod/dev/th-3d-kanban-plcm/20261214-fit-v3/sha256.txt",
        ],
    }, ensure_ascii=False, indent=2), encoding="utf-8")

    print("deploy 长度：", len(deploy), " rollback 长度：", len(rollback))
    print("替换区段：旧 %d 字符 → 新 %d 字符" % (len(block_old), len(block_new)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
