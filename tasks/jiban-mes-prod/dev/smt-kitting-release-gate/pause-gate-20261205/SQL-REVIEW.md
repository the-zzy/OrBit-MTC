# SMT 换料门禁暂停发布审查

- 需求为注释 `dbo.PDA_SMTCheckMLotInput2` 中新增的套料门禁调用及拦截分支。
- 目标库 `jiban-mes-prod`，验证库 `jiban-mes-test`。执行入口为 `scripts/proc_sql.ps1 -Action put`，先验证测试库，再发布正式库并复核定义。
- `before.sql` 是发布前从正式库导出的定义。`rollback.sql` 将该定义的 `CREATE` 改为 `ALTER`，哈希为 `8CEC2D033593F2430E982A45FDFEDE878AC4AA9B39FC52A4A3178E50261CDE15`。
- `publish.sql` 基于回滚定义加两行块注释定界符，哈希为 `0757DD1F982D549EE8588340675186164FFFC70304D8B2B13CAFBCB0A9B6B40A`。
- 测试库 `validate_sql_parse.ps1` 语法验证通过。测试库换料过程具有 33 个参数，门禁过程具有 8 个参数。
- GPT‑6.2 Sol 独立静态审查通过。块注释覆盖唯一门禁调用与专用拒绝分支，变量无块外引用。过程接口及其余定义保持原样。过程原有 TRY/CATCH 缺失为历史状态。
- 测试库使用 `proc_sql.ps1 -Action put -DryRun` 成功执行实际 `ALTER`，随后回滚。分支用差异和引用检查核对，未操作现场条码。正式过程和查询会话的 ANSI_NULLS 与 QUOTED_IDENTIFIER 均为开启。
- 正式发布前，快照 `preflight.sql` 哈希与 `before.sql` 一致，发布和回滚文件哈希均匹配审查记录。正式事务已提交。复核 `after.sql` 时，SQL Server 将过程声明由 `ALTER` 显示为 `CREATE`，统一声明后全文与审核文件一致。ANSI_NULLS 与 QUOTED_IDENTIFIER 复核均为开启。
