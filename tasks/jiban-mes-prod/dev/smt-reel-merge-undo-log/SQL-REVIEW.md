# 合盘撤销日志 SQL 审查

- 目标为机板 MES 正式库 `jiban-mes-prod`。验证在 `jiban-mes-test` 进行。
- `deploy.sql` 先建日志表和批号索引，再修改 `dbo.Txn_SMTReelMergeReprintTxn`。SHA256 为 `E5E67E966B10E0990A8EF3E7167E57F6D165499FA00AE81DA20C3DD7AAEDC866`。
- `rollback-procedure.sql` 来自正式库原定义，仅将 CREATE 改为 ALTER。回退恢复过程并保留日志表及历史。SHA256 为 `106FA879C5AF9C4CBC5D5F4EC37099D4512A955C0C070DA08B9D52542610F2CE`。
- GPT-6.2 Sol 静态审查通过。正式库及测试库的明细 ID、盘号和数量与日志字段兼容。正式库明细 ID 为主键，正常合盘通过全局序列生成 ID。两库验证前均无同名撤销日志表。
- GPT-6.2 Sol 审查通过的 `verify-run.sql` 由部署脚本及 `verify.sql` 拼接。SHA256 为 `A87A7C62D8F86DB152776F0F1545B79CD8D58AB19DF95E07BDD969B6303A10E3`。
- 测试命令为 `scripts/proc_sql.ps1 -Env jiban-mes-test -Action put -File tasks/jiban-mes-prod/dev/smt-reel-merge-undo-log/verify-run.sql -DryRun`。测试确认错误密码无日志，成功删除两条明细恰好写两条日志，盘号、数量、账号和工号准确，大小盘库存处理符合预期，重复撤销无新增日志。外层回滚后复核表未创建，测试主档、两条明细和大盘 4 件库存恢复。
- 已核对正式库 SRMR 的 Undo 方法绑定至本过程。尚未验证真实客户端在过程返回失败时对整个撤销外层事务的回滚行为，正式库未执行部署。

## 正式库发布

- 2026-12-08，目标 OrBitXIZC。执行前核对部署文件 SHA256，正式库过程与原备份一致，日志表尚未创建。
- 使用 scripts/proc_sql.ps1 -Env jiban-mes-prod -Action put 执行已审查的 deploy.sql，返回 committed。
- 发布后回读过程与审查文件一致，日志表和合并批号索引均存在。未在正式库发起撤销，也未验证真实客户端异常回滚。
