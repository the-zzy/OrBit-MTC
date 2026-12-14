# 总装 3D 温湿度看板 fit-v3（与基板同一份实现）

目标 zongzhuang-mes-prod / OrBitXIZC。仅修改 dbo.WebAPI_THKanbanFlash。

## 口径

基板 fit-v3 已于 2026-12-14 09:24 发布（编号 `bfc63d914e9241cca097b06c1f96bfdf`）。两边「静态骨架 LZ 压缩 + 运行期还原」那一段（`/* ===== 8-9. …` 到 JS 尾行）**改前逐字相同**（各 23111 字符，已核对），V3 改的就是这一段：新的压缩模板 + 新解码器 + 新尾行。

本次做法：把总装现网里这一段**整段替换**为基板 fit-v3 的同一段（23111 → 19287 字符），其余一字不动。

- 取数源（总装本库 + 跨实例读基板二层）、参数、状态逻辑、异常处理、分块输出**一行未动**；
- 校验：生成的 `deploy.sql` 与基板 fit-v3 做代码级 diff，**只剩取数源 8 处**（房间台账 JB/TV、温度湿度明细 JB/TV、REMOTE JOIN 两处），JS 与压缩模板完全一致；
- 不能直接拿基板 `deploy.sql` 覆盖总装 —— 那会把取数源也换掉。

## 基线

`before.sql` = 总装正式库现网定义（长度 64159，modify_date 2026-12-14 09:17:55，上一版 fit-v2）。发布前需复核基线仍一致。

## 校验与待验

- 语法验证：总装测试库 PARSEONLY 通过（`validate_sql_parse`）。
- 回滚件 `rollback.sql` = 发布前总装现网原文改 ALTER。
- 浏览器端未验收：需确认页面是否提供 `window.echarts`、上层容器是否裁切点击与悬浮、缩放与自适应看板配置效果。

## 发布记录（2026-12-14）

| 时间 | 库 | 过程 | 发布编号 | 状态 |
|---|---|---|---|---|
| 2026-12-14 09:41 | 总装正式 | dbo.WebAPI_THKanbanFlash | 6d67c672dc76469891681ed829f333a5 | released |

- 发布前基线：总装正式库现网定义（长度 64159，modify_date 2026-12-14 09:17:55，上一版 fit-v2），存 `before.sql`。
- 发布后核对：正式库定义长度 **60952**，与 `deploy.sql`（ALTER→CREATE 归一后）逐字一致；modify_date **2026-12-14 09:41:49**；关键标记命中（新压缩方案说明「短匹配」、分块输出 `M|`、空位隐藏 `__MAP__`），取数源仍为总装本库 + 跨实例读基板二层。
- 本机开发库 `orbit_jiban_local` 已同步，差异对照 id `06f8360f547e4d21a56bfc56c567f236`（原库定义 = 总装 fit-v2，改动后 = 总装 fit-v3）；改动前备份 `tasks/workbench/dev/local-jiban-import/backups/WebAPI_THKanbanFlash-20261214T014213691955Z.sql`。
  本机副本去掉了跨库引用 `[172.16.9.111].OrBitXIZC.`（本机库无该链接服务器，3 处），基线与新版本同样处理，差异里只体现真实改动。中间一步 id `436cd1fcb3cd46ddb621ee003a978fb0` 是本机库从「基板 fit-v3」切回「总装 fit-v2」那一步。
- 未发布 `WebAPI_THKanbanAll`：基板侧 All 为总装共享入口，不在本次清单。
- 过程档案：`library/zongzhuang/_procedures/WebAPI_THKanbanFlash.sql`（已发布版本）+ `index.json` 登记。
