#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""把基板正式库 dbo.WebAPI_THKanbanAll 升到与 Flash(fit-v3) 同一份实现。

为什么
----
总装正式库里的 `WebAPI_THKanbanAll` 不是过程，是**同义词**（2026-10-29 建）：
    总装 dbo.WebAPI_THKanbanAll -> [172.16.9.111].[OrBitXIZC].[dbo].[WebAPI_THKanbanAll]
也就是总装看板走 All 入口时，实际执行的是**基板库**的 All。
而基板库的 All 停在 2026-12-10 18:24 的版本（fit-v1 之前的旧压缩模板、旧 JS 尾、无 TRY/CATCH），
Flash 已到 fit-v3 ⇒ 总装看到的还是旧效果，这就是"总装没跟上基板最新版本"的根因。

口径
----
基板库里 All 与 Flash 的取数源、槽位表、状态判定**逐字相同**，只差三处：
① 缺 BEGIN TRY / END CATCH；② 旧压缩模板 + 旧解码器；③ 旧 JS 尾。
所以新的 All = 基板 Flash(fit-v3) 正文改过程名，取数源保持不变（仍是基板方向：二层本库、其余跨实例总装）。

用法
----
    .venv/Scripts/python.exe -I -X utf8 build_all.py
"""

import hashlib
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[4]
FLASH = ROOT / "var" / "tmp" / "prod-jb-fitv3-after.sql"
BEFORE = HERE / "before.sql"

HEADER = """-- =====================================================================
-- 基板 3D 温湿度看板 All 入口：升到 fit-v3（与同库 Flash 同内容）
-- 目标库：基板 MES 正式 OrBitXIZC（jiban-mes-prod / 172.16.9.111）
--
-- 背景：总装正式库的 dbo.WebAPI_THKanbanAll 是**同义词** →
--   [172.16.9.111].[OrBitXIZC].[dbo].[WebAPI_THKanbanAll]（2026-10-29 建），
--   即总装看板走 All 入口时执行的是本库这个 All；而本库 All 停在 2026-12-10 18:24，
--   只差三处就落后 Flash(fit-v3)：缺 TRY/CATCH、旧压缩模板、旧 JS 尾。
--   ⇒ 总装看到的仍是旧效果。改本库 All 一个，两个库同时生效。
--
-- 改动：All 正文 = 同库 Flash(fit-v3) 正文改过程名；
--   取数源（二层本库、其余楼层跨实例总装）、槽位表、状态判定、分块输出均不变。
-- 回滚：rollback.sql（= 发布前本库 All 现网原文改 ALTER）
-- =====================================================================
"""


def norm(t):
    return t.replace("\r\n", "\n").strip()


def main():
    flash = norm(FLASH.read_text(encoding="utf-8"))
    if flash.count("CREATE PROCEDURE dbo.WebAPI_THKanbanFlash") != 1:
        print("Flash 正文头异常")
        return 2
    body = flash.replace("CREATE PROCEDURE dbo.WebAPI_THKanbanFlash",
                         "CREATE PROCEDURE dbo.WebAPI_THKanbanAll", 1)
    mark = "CREATE PROCEDURE dbo.WebAPI_THKanbanAll"
    tail = body[body.index(mark) + len(mark):]
    deploy = HEADER + "ALTER PROCEDURE dbo.WebAPI_THKanbanAll" + tail + "\n"

    rollback = norm(BEFORE.read_text(encoding="utf-8")).replace(
        "CREATE PROCEDURE dbo.WebAPI_THKanbanAll",
        "ALTER PROCEDURE dbo.WebAPI_THKanbanAll", 1) + "\n"

    (HERE / "deploy.sql").write_text(deploy, encoding="utf-8")
    (HERE / "rollback.sql").write_text(rollback, encoding="utf-8")

    def sha(p):
        return hashlib.sha256(Path(p).read_bytes()).hexdigest().upper()

    (HERE / "sha256.txt").write_text(
        "%s deploy.sql\n%s rollback.sql\n%s before.sql\n"
        % (sha(HERE / "deploy.sql"), sha(HERE / "rollback.sql"), sha(BEFORE)), encoding="utf-8")

    (HERE / "publish.json").write_text(json.dumps({
        "source": "jiban-mes-prod",
        "paths": ["tasks/jiban-mes-prod/dev/th-3d-kanban-plcm/20261214-fit-v3-all/deploy.sql"],
        "procedures": ["dbo.WebAPI_THKanbanAll"],
        "expected_result": ("deploy.sql 单批 ALTER 修改 dbo.WebAPI_THKanbanAll 一项，业务表写入 0 行。"
                            "All 入口与同库 Flash(fit-v3) 同内容：自适应看板配置 + 新版压缩模板 + TRY/CATCH；"
                            "取数源不变。总装库的 All 同义词指向本库，改这里总装同时生效。"),
        "evidence": [
            "tasks/jiban-mes-prod/dev/th-3d-kanban-plcm/20261214-fit-v3-all/before.sql",
            "tasks/jiban-mes-prod/dev/th-3d-kanban-plcm/20261214-fit-v3-all/rollback.sql",
            "tasks/jiban-mes-prod/dev/th-3d-kanban-plcm/20261214-fit-v3-all/verification.md",
            "tasks/jiban-mes-prod/dev/th-3d-kanban-plcm/20261214-fit-v3-all/sha256.txt",
        ],
    }, ensure_ascii=False, indent=2), encoding="utf-8")

    print("deploy 长度：", len(deploy), " rollback 长度：", len(rollback))
    return 0


if __name__ == "__main__":
    sys.exit(main())
