# 基板 3D 温湿度看板 All 入口升到 fit-v3

目标 jiban-mes-prod / OrBitXIZC。仅修改 dbo.WebAPI_THKanbanAll。

## 为什么改 All

| 库 | 对象 | 形态 | 现网版本 |
|---|---|---|---|
| 总装 zongzhuang-mes-prod | `WebAPI_THKanbanAll` | **同义词** → `[172.16.9.111].[OrBitXIZC].[dbo].[WebAPI_THKanbanAll]`（2026-10-29 18:25 建） | 指向本库 All |
| 总装 zongzhuang-mes-prod | `WebAPI_THKanbanFlash` | 本地存储过程 | fit-v3（2026-12-14 09:41 发布） |
| 基板 jiban-mes-prod | `WebAPI_THKanbanAll` | 本地存储过程 | **停在 2026-12-10 18:24**（旧模板） |
| 基板 jiban-mes-prod | `WebAPI_THKanbanFlash` | 本地存储过程 | fit-v3（2026-12-14 09:24 发布） |

总装看板走 **All** 入口时，实际执行的是**基板库**的 All；而基板库的 All 落后 ⇒ 总装看到的仍是旧效果，
这就是"总装没跟上基板最新版本"的根因。改基板库 All 一个，两个库同时生效。

## 口径

同库 All 与 Flash 的取数源、槽位表、状态判定**逐字相同**，只差三处：① 缺 `BEGIN TRY`/`END CATCH`；② 旧压缩模板 + 旧解码器；③ 旧 JS 尾。

所以新的 All = 同库 Flash(fit-v3) 正文改过程名，**取数源不变**（仍是基板方向：二层本库、其余楼层跨实例读总装）。校验：新 All 与 Flash(fit-v3) 代码级 diff 只剩过程名 1 行。

## 发布记录（2026-12-14）

| 时间 | 库 | 过程 | 发布编号 | 状态 |
|---|---|---|---|---|
| 2026-12-14 10:00 | 基板正式 | dbo.WebAPI_THKanbanAll | fc04112e425e484aa2d6c1f85b10f7ba | released |

- 基线：`before.sql` = 基板正式库 All 现网定义（长度 60195，modify_date 2026-12-10 18:24:00.787）。
- 语法验证：基板测试库 PARSEONLY 通过（`validate_sql_parse`）。
- 发布后核对：正式库 All 定义长度 **57949**，modify_date **2026-12-14 10:00:21**；过程正文与发布件**逐字一致**；关键标记命中（新压缩模板「短匹配」、`BEGIN TRY`/`END CATCH`、空位隐藏 `__MAP__`）。
- 总装侧无需改动：`总装 dbo.WebAPI_THKanbanAll` 是同义词 → 本库 All，改这里总装同时生效。
- 本机开发库 `orbit_jiban_local` 已同步，差异对照 id `c30c69b75572422f94fa981e25da5353`（原库定义 = 基板 All 旧版，改动后 = fit-v3）；改动前备份 `tasks/workbench/dev/local-jiban-import/backups/WebAPI_THKanbanAll-20261214T020417125317Z.sql`。
  本机副本去掉了跨库引用 `[172.16.8.31].OrBitXIZC.`（本机库无该链接服务器，3 处），基线与新版本同样处理，差异里只体现真实改动。
- 回滚件：`rollback.sql` = 发布前 All 现网原文改 ALTER。
- 过程档案：`library/jiban/_procedures/WebAPI_THKanbanAll.sql`（已发布版本）+ `index.json` 登记。
