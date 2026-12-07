# SQL 审查

- 需求：复跑截图第二段 dbo.GetBinKey 并获取返回码及消息。
- 测试环境：zongzhuang-mes-test。原请求目标库待确认。
- 执行文件：run.sql，单批。SHA256：9F14A8774E5438EDE2B13C63ACE3D1C5AB285DB92C8A687BFD87E0EE963DEFF6。
- GPT-6.2 Sol 结论：未完成。静态参数及返回值捕获通过。目标过程定义、重跑影响及恢复方式待核对。
- 语法验证：validate_sql_parse.ps1 显式指定 zongzhuang-mes-test，结果 Parse passed。
- 测试库定义：@flat=0 的分配分支会更新 BinKey.IsUse、LotSN、UseOperator、UseDateTime，并返回 KeyValue 等列。
- 运行验证及恢复方案：待目标确认后核对。尚未执行存储过程。

## 越南正式环境复核

- 目标：vietnam-mes-prod，执行入口 run_rollback.py，SHA256 FF70596B4F0A3B9A2BF7B83705C9C08B44F85FDCA26ECF59FAF3426A6B52B1BF。
- GPT-6.2 Sol 静态审查通过。通用单文件分支在批号有效且有库存时可更新 BinKey。过程中无提交语句。
- 同入口在 zongzhuang-mes-test 验证返回码 -1、批号不存在，回滚成功，验证了当前输入命中的前置分支。
- 越南正式只读核对：转换为斜线的批号在 Lot 和 SyncTVMacInfoItem 均无记录，该键名可用库存为 0，未查到此批号的分配记录，BinKey 无启用触发器。当前输入预期在批号检查处返回，写入分支未获运行验证。本次只验证原参数，使用事务回滚，输出不含密钥值。

- 越南正式实际执行：0.321 秒含回滚，returnValue = -1，ReturnMessage = 批号在系统中不存在， 请检查！无密钥结果集。事务已回滚。
