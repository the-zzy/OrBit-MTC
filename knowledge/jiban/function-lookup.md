# 基板功能与逻辑查找

| 手头线索 | 从哪里查 | 接着核对什么 |
| --- | --- | --- |
| 命令、中文名称、元对象名 | 工作台「功能」或「逻辑」搜索 | 渠道、对象与按钮是否对应现场 |
| 按钮名、配置表名、过程名 | 「逻辑」搜索，点中节点并展开本地配置 | `object.json` 的按钮绑定及过程源码 |
| 过程内部调用、间接依赖或错误消息 | 离线 SQLite 的 `sql --reverse`、`triage.py find`，或直接用 `rg` 查本地 SQL | 调用条件、业务键、读写表和退出路径 |
| 归档、报表或数量异常 | [排查手册](troubleshooting.md)与[审查报告](../../tasks/jiban-mes-prod/ops/code-quality-audit-20261214/审查报告.md) | 定位具体版本、数据和触发条件 |

常用入口包括炉后目检 DSSS、锡膏搅拌 AGUA、采集项查询 ASQU、国外 CKD 订单 KDYN、商检生产查询 CIWQ 和事务对象 MESO。先找命令，再从 `library/jiban/{command}/object.json` 查对象、按钮和值列表，随后打开 `library/jiban/_procedures/` 的定义。

「逻辑」默认显示分页功能清单，需看连线时切换「3D 图」或「关系表」。当前发布索引覆盖离线快照的 1,501 个入口。同一命令下的 PC 与 OrDroid 配置分别展开。快照已有的对象、脚本数和 SQL 绑定随发布入口显示。更新离线 SQLite 后，在仓库根目录运行 `.venv/Scripts/python.exe -I -X utf8 scripts/build_jiban_function_catalog.py` 刷新工作台发布索引。

图上的标准元对象连线按字段引用约定构建。人工梳理的技术链显示配置与源码中已核对的关系。其余节点展示配置索引及过程清单，仍需读源码核对分支。一个标准元对象可以挂多个功能命令，图上的节点数与命令数使用不同口径。

本地过程覆盖状态随源码目录更新。2026-12-14 已补拉 3,297 份定义，另 11 个旧引用按用户确认归为不存在。索引仍保留引用供排查。运行记录和历史规则可在原 SQLite 快照查找，现场版本的结论须核对对应定义和证据。 [本轮拉取清单](../../tasks/jiban-mes-prod/ops/code-quality-audit-20261214/procedure-pull-result.json)
