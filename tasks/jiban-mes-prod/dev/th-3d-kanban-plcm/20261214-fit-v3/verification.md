# 基板 1 号楼温湿度看板 V3

目标 jiban-mes-prod / OrBitXIZC，存储过程修改，仅 dbo.WebAPI_THKanbanFlash。before.sql 是正式库只读导出，归一换行及 CREATE/ALTER 后与 V2 发布件一致。library 下当前定义少了 4 处总装链接服务器前缀（含注释），保留不覆盖。切勿用该副本覆盖正式库。发布前复核原定义，唯一执行文件 deploy.sql，回退用 rollback.sql（与 V2 发布件 SHA256 相同）。参数、取数、状态逻辑、异常和返回协议不变，未改动 All。

运行时只有存储过程。layout.js 是构建输入，已内嵌在返回的压缩模板内。生成配置时按图表和文档空间缩放图形组、网格、标题、坐标标签和散点命中范围。通过已标记图表或唯一可见 ECharts 容器定位，图层补偿固定画布和动态缩放。无全局 echarts 时仍可直接生成布局。多图无法唯一识别时保留原布局。上层容器裁切、iframe 可见范围、页面缩小后宿主重建画布及实际鼠标命中仍需现场验证。

压缩使用 14 位字符流，新增 2 字节短匹配，动态规划选择字面量和匹配段。编码器和解码器随脚本配套。旧模板重新编码 15395 → 13572 字符。含 V3 布局的新模板 14692 字符，两个模板均经逐字解压校验。相同历史样本 var/tmp/kanban/out_jiban_flash.txt 的数据段重组 V2 和 V3，字符 38912 → 35190、UTF-8 字节 77356 → 72228、UTF-16LE Base64 每 200 字符分块 519 → 470。实际大小随数据变化。

复现命令（项目根目录）
- .venv/Scripts/python.exe -I -X utf8 tasks/jiban-mes-prod/dev/th-3d-kanban-plcm/20261214-fit-v3/build.py
- node tasks/jiban-mes-prod/dev/th-3d-kanban-plcm/20261214-fit-v3/test.cjs

基板正式库 PARSEONLY 检查部署与回滚均通过。Node 使用实际 SQL 中的解码器与模拟 DOM，测试 80%、90%、100%、110%、125% 等效尺寸、固定容器、可变容器、延迟出现、窗口变化、房间图形一致性及散点尺寸。未在真实页面运行。发布后复核定义，查看缩放及点击楼层、房间、悬浮提示、轮播和刷新。

## 发布记录（2026-12-14）

| 时间 | 库 | 过程 | 发布编号 | 状态 |
|---|---|---|---|---|
| 2026-12-14 09:24 | 基板正式 | dbo.WebAPI_THKanbanFlash | bfc63d914e9241cca097b06c1f96bfdf | released |

- 发布前复核基线：正式库定义 sha256 = `d5de192cbf91d4c44cf1a67d465913fc5c839553b3ee66b0a59fa773adac40a8`（长度 63546，modify_date 2026-12-14 09:07:50，上一版 fit-v2），与 `before.sql` 归一后逐字一致，未被他人改动。交付包三个 SQL 文件 sha256 与 `sha256.txt` 一致。
- 语法验证：基板测试库 PARSEONLY 通过（`validate_sql_parse`）。
- 发布后核对：正式库定义长度 **59722**，与 `deploy.sql`（ALTER→CREATE 归一后）逐字一致；modify_date **2026-12-14 09:24:49**；分块输出标记与空位隐藏（`__MAP__`）仍在；fit-v2 的 `bindBoard` 绑定段已由 V3「自适应看板配置 + 新版压缩模板」取代。
- 本机开发库 `orbit_jiban_local` 已同步，差异对照 id `92b2d17c5a7b4bfdb7df560f09f42252`（原库定义 = 基板 fit-v2，改动后 = 基板 fit-v3）；改动前备份 `tasks/workbench/dev/local-jiban-import/backups/WebAPI_THKanbanFlash-20261214T012526270485Z.sql`。
  本机副本去掉了跨库引用 `[172.16.8.31].OrBitXIZC.`（本机库无该链接服务器，4 处），基线与新版本同样处理，差异里只体现真实改动。中间一步 id `677553fadcb44037a2039c331b2081a8` 是本机库从「总装 fit-v2」切回「基板 fit-v2」那一步。
- 回滚件：`20261214-fit-v3/rollback.sql`（sha256 与 fit-v2 发布件相同 ⇒ 回到 fit-v2）。
- 未发布 `WebAPI_THKanbanAll`：基板侧 All 为总装共享入口，不在本次清单。
- 过程档案：`library/jiban/_procedures/WebAPI_THKanbanFlash.sql` 已更新为**正式库现网原文**（含跨库引用，长度 59722）+ `index.json` 登记；原文里提到的「library 副本少 4 处链接服务器前缀」情况已消除。
