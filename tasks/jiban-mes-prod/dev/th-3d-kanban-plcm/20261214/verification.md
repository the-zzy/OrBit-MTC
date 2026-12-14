基板正式 OrBitXIZC，存储过程修改，仅 Flash。All 存在总装共享入口，不在本次清单。
基线为正式库导出的定义，修改时间 2026-12-10 18:24:00.537。发布前需复核基线仍一致。
单批 ALTER，无显式事务，未更改跨库取数、参数、正常返回值和分块协议。异常经 CATCH 报错并返回 -1。
部署与回滚均通过基板 PARSEONLY。test.cjs 用基板历史返回样本模拟槽位有无绑定及四种容器尺寸，通过。未执行发布。
发布后复核过程定义，刷新实际 Flash 页面，验证空槽、窗口缩放、悬浮与点击。自适应依赖页面暴露 ECharts 实例且宿主容器随页面调整。

## 发布记录（2026-12-14）

| 时间 | 库 | 过程 | 发布编号 | 状态 |
|---|---|---|---|---|
| 2026-12-14 08:55 | 基板正式 | dbo.WebAPI_THKanbanFlash | 0c8542f40d6c41558e2cefab44f5d8ed | released |

- 发布前复核基线：正式库定义 sha256 = `ac03824a1e38b5b71901b8bb508fb9fc02bf817041bd76653b9c35bc8b15c5e7`，与 `WebAPI_THKanbanFlash.before.sql` 一致，modify_date 2026-12-10 18:24:00.537，未被他人改动。
- 发布后核对：正式库定义长度 **62557**，与 `deploy.sql`（ALTER→CREATE 归一后）逐字一致；modify_date **2026-12-14 08:55:57**；关键标记命中（三至五楼右翼第一个未绑定槽位隐藏、图表按容器等比居中 `bindBoard`、`BEGIN TRY` 异常处理）。
- 本机开发库 `orbit_jiban_local` 已同步，差异对照 id `0d9abaa1737c41d59b1d26400b523e39`；改动前备份 `tasks/workbench/dev/local-jiban-import/backups/WebAPI_THKanbanFlash-20261214T005647332119Z.sql`。
  本机副本去掉了跨库引用 `[172.16.8.31].OrBitXIZC.`（本机库无该链接服务器，4 处），基线与新版本同样处理，差异里只体现真实改动。
- 回滚件：`20261214/rollback.sql`（= 发布前现网原文改 ALTER）。
- 未发布 `WebAPI_THKanbanAll`：基板侧 All 为总装共享入口，不在本次清单。
- 过程档案：`library/jiban/_procedures/WebAPI_THKanbanFlash.sql`（已发布版本）+ `index.json` 登记。
