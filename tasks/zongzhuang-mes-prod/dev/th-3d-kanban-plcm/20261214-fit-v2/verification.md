# 总装 3D 温湿度看板缩放 fit-v2（与基板同一份实现）

目标 zongzhuang-mes-prod / OrBitXIZC。仅修改 dbo.WebAPI_THKanbanFlash。

## 口径

基板 fit-v2 已于 2026-12-14 09:07 发布（编号 `4490ce96d23d4a978bdfd49776d99b2d`）。基板 fit-v2 与总装现网「除取数源外同一份代码」，差别只有三处：

1. 取数源互换（JB ↔ TV，本库 ↔ 跨实例）；
2. 基板多了 `BEGIN TRY` / `END CATCH`；
3. 基板的看板 JS 尾部是 fit-v2 版本，总装还是 v0（`for(var i=0;…)s=s.split(K[i]).join(D[i]);var o=eval(s);return o})();`）。

本次只把 ② ③ 搬到总装，**取数源一行不动** —— 不能直接拿基板 `deploy.sql` 覆盖总装（那会把取数源也换掉）。

## 基线

发布前从总装正式库拉取现网定义存为 `before.sql`（长度 60167，modify_date 2026-12-10 18:19:55.673）。发布前需复核基线仍一致。

## 校验

- `build_fitv2.py` 生成的 `deploy.sql` 与基板 fit-v2 做**代码级 diff**：只剩取数源 8 处（房间台账 JB/TV、温度湿度明细 JB/TV、REMOTE JOIN 两处），JS 尾部与 TRY/CATCH 已完全一致。
- 语法验证：总装测试库 PARSEONLY 通过（`validate_sql_parse`）。
- 回滚件 `rollback.sql` = 发布前总装现网原文改 ALTER。
- 浏览器端未验收：需确认页面是否提供 `window.echarts`、上层容器是否裁切点击与悬浮、80%~125% 可视区缩放效果。

## 发布记录（2026-12-14）

| 时间 | 库 | 过程 | 发布编号 | 状态 |
|---|---|---|---|---|
| 2026-12-14 09:17 | 总装正式 | dbo.WebAPI_THKanbanFlash | cfb3981a176d486084992f08af0491ac | released |

- 发布前基线：总装正式库现网定义（长度 60167，modify_date 2026-12-10 18:19:55.673），存 `before.sql`；交付件 sha256 见 `sha256.txt`。
- 发布后核对：正式库定义长度 **64158**，与 `deploy.sql` 正文逐字一致（仅 `ALTER PROCEDURE` 在库里存为 `CREATE PROCEDURE`）；modify_date **2026-12-14 09:17:55**；关键标记命中（fit-v2 `bindBoard` 缩放绑定、`BEGIN TRY`/`END CATCH`、未绑定空位隐藏 `__MAP__`），取数源仍为总装本库 + 跨实例读基板二层。
- 本机开发库 `orbit_jiban_local` 已同步，差异对照 id `5865bee8871340689cdd6605e6bcd15f`（原库定义 = 总装发布前 v0，改动前备份 `tasks/workbench/dev/local-jiban-import/backups/WebAPI_THKanbanFlash-20261214T011851120657Z.sql`）。
  本机副本去掉了跨库引用 `[172.16.9.111].OrBitXIZC.`（本机库无该链接服务器，3 处），基线与新版本同样处理，差异里只体现真实改动。
- 中间步骤 id `160ba20bc880487491c4deca3e36e2f7` 是本机库换成总装基线那一步（上一版本机库装的是基板 fit-v2）。
- 未发布 `WebAPI_THKanbanAll`：基板侧 All 是总装共享入口，不在本次清单。
- 过程档案：`library/zongzhuang/_procedures/WebAPI_THKanbanFlash.sql`（已发布版本）+ `index.json` 登记。
