# SMT套料检查报表插件翻译

- 本次补充英文、简体中文及繁体中文，按插件主键关联。使用 `scripts/sql_put.py` 执行单批文件。
- 基板测试库 `jiban-mes-test` 的插件主键为 `SPI100000349`，基板正式库 `jiban-mes-prod` 的插件主键为 `SPI10000034M`。两库的单条只读预查均返回一个 `SKRP` 插件、无关联翻译且预留翻译 ID 未占用。
- 发布文件 `add_plugin_translation.sql` SHA256 `85F8F016CA8B917EC07D6291FE5410964238DF0D491C751F51451092AC93A227`。
- 回滚文件 `rollback_plugin_translation.sql` SHA256 `76FAFE89B8FD96AA6B4834305E33C8A2AD6969982BD9FB4F0953A3FBC840154E`。仅在确认本次曾插入该记录时执行。
- 预查及复核文件 `verify_plugin_translation.sql` SHA256 `F189C41059D3B2DA64655693F370513E580C09561ADC15042A773EAF2D73B84B`。
- GPT‑6.2 Sol 独立审查通过，核对了上述三份文件的哈希。
- 基板测试库通过试运行、实际插入和独立查询，确认三种翻译已写入且插件命令仍为 `SKRP`。随后执行回滚文件并独立查询，确认翻译行已删除，恢复测试前状态。
- 基板正式库已提交并独立复核。插件 `SKRP`（`SPI10000034M`）关联翻译行 `STXSKBP25120`，三列依次为 `SMT Kitting Audit Report`、`SMT套料检查报表`、`SMT套料檢查報表`。复核范围为数据库。
