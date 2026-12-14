# 基板 1 号楼看板缩放 V2

目标 jiban-mes-prod / OrBitXIZC。仅修改 dbo.WebAPI_THKanbanFlash。基线已与正式库 OBJECT_DEFINITION 对比（忽略换行格式与首尾空白）。发布前复核 before.sql，若有变化需合并。唯一执行文件 deploy.sql，单批 ALTER。rollback.sql 恢复上一版，保留三个空位隐藏功能。

改动范围为返回的 JavaScript。图表初始化后按自身标记绑定，基于文档可视区、图表左上角、外层变换比例计算缩放，预留与左侧相同的右边距。居中显示，保持原比例。图表容器允许内容超出，其他祖先元素不变。未修改业务查询、参数、异常处理或分块格式。

部署与回滚均通过 PARSEONLY。node test.cjs 采用历史基板返回样本和模拟 DOM，覆盖 80%、90%、100%、110%、125% 等效可视区、嵌套变换、延迟初始化、销毁清理及空位。实际浏览器未验收。需检查页面是否提供 window.echarts、上层容器是否裁切及点击、悬浮位置。未发布。

## 发布记录（2026-12-14）

| 时间 | 库 | 过程 | 发布编号 | 状态 |
|---|---|---|---|---|
| 2026-12-14 09:07 | 基板正式 | dbo.WebAPI_THKanbanFlash | 4490ce96d23d4a978bdfd49776d99b2d | released |

- 发布前复核基线：正式库定义 sha256 = `fedd68294304f63be9940517982fbf51dfc7166a802eb8ddf03b5abaf5d574ab`（长度 62557，modify_date 2026-12-14 08:55:57，上一版 fit v1），与 `before.sql` 归一后逐字一致，未被他人改动。交付包三个文件 sha256 与 `sha256.txt` 一致。
- 发布后核对：正式库定义长度 **63546**，与 `deploy.sql`（ALTER→CREATE 归一后）逐字一致；modify_date **2026-12-14 09:07:50**；较发布前基线 +989 字符。
- 本机开发库 `orbit_jiban_local` 已同步，差异对照 id `6670ea9e0be24a1dbd56ceefe89371d5`；改动前备份 `tasks/workbench/dev/local-jiban-import/backups/WebAPI_THKanbanFlash-20261214T010816190047Z.sql`。
  本机副本去掉了跨库引用 `[172.16.8.31].OrBitXIZC.`（本机库无该链接服务器，4 处），基线与新版本同样处理，差异里只体现真实改动。
- 回滚件：`20261214-fit-v2/rollback.sql`（恢复上一版 fit v1，保留三个空位隐藏）。
- 未发布 `WebAPI_THKanbanAll`：基板侧 All 为总装共享入口，不在本次清单。
- 过程档案：`library/jiban/_procedures/WebAPI_THKanbanFlash.sql`（fit-v2 已发布版本）+ `index.json` 登记。
