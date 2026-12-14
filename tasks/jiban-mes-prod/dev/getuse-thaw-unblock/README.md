# 领用限制临时放开（现场测试）

- 环境：jiban-mes-prod（基板正式，OrBitXIZC @ 172.16.9.111）
- 对象：`dbo.Txn_AccessoryGetUseDoMethod`（辅料领用）
- 时间：2026-12-11 20:48 更新到库，`dbModifiedAt = 2026-12-11 20:48:03`
- 目的：设备对接联调期间，让现场人员不受解冻时间和 FIFO 拦截，直接测试领用

## 注释掉的校验

| 校验 | 原位置 |
|---|---|
| 出冰箱未满 4 小时不能领用 | 原 108-112 行 |
| 已解冻超 2880 分钟（48 小时）不能领用 | 原 130-141 行 |
| 解冻时间未到（品号配置时长）不能领用 | 原 142-147 行 |
| 先进先出（FIFO）：必须先用最早出冰箱的那瓶 | 原 171-175 行 |

## 仍然保留的校验

员工号非空/在职、线别无��、条码非空、必须已出冰箱（`AccessoryOutRefrigerator.IsCancel=0`）、
库存表 `WW_RMInventory.LotStatus='1'`、线体空瓶未回收、**必须已搅拌**、不能重复领用。

## 文件

- 改后：`Txn_AccessoryGetUseDoMethod.sql`
- 回滚：`Txn_AccessoryGetUseDoMethod.rollback.sql`（改前库内定义，语义一致，多空行）

## 恢复

用回滚文件把过程改回：

```text
procedure_update(name='Txn_AccessoryGetUseDoMethod',
                 sql_file='tasks/jiban-mes-prod/dev/getuse-thaw-unblock/Txn_AccessoryGetUseDoMethod.rollback.sql')
```

或由管理员执行该文件内容（`ALTER PROCEDURE` 语义）。

## 验证

更新后查 `OBJECT_DEFINITION` 已含「2026-12-11 临时放开」标记，四处卡控均在同一内容块内被注释。
