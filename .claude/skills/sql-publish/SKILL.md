---
name: sql-publish
description: >-
  把写库 SQL、存储过程或表结构发布到正式库前的准备与请求模板。要调用 orbit-deployment 的
  publish_sql、把交付 SQL 上线、补部署记录时先读。含分类、请求模板和发布后核对。
---

# SQL 发布

> **调用契约（Agent）**：调用 `publish_sql` 前必须先完整读本文件和 `template.md`。
> 流程与安全要求见 `plans/sql-file-review.md`，这里只讲怎么准备请求、怎么执行和复核。

> **什么时候用这个技能**：成套脚本、多语句、跨库发布走 `publish_sql`。
> 单张表的增改、单个存储过程的新增/更新，库 MCP 已有直接写工具
> （`table_insert` / `table_update` / `procedure_create` / `procedure_update`），
> 那种情况不走本流程，但删除仍然只出 SQL 交给用户执行。

## 1. 先定三件事

1. **类别**：每个 SQL 文件归入 表-新增 / 表-修改 / 存储过程-新增 / 存储过程-修改。
   含 `ALTER PROCEDURE` 的文件一定是存储过程类，不要和纯数据脚本混在一个文件里。
2. **范围**：`paths` 只放要执行的文件，按执行顺序。回滚、旧定义、测试记录全部放 `evidence`。
3. **授权**：只有用户明确说「发布 / 上线 / 执行」才调用 `publish_sql`。
   它会直接写入正式库，没有审查和二次确认。

## 2. 发布前自查

| 类别 | 必查 |
|---|---|
| 所有类别 | 目标环境、执行顺序、每段预期影响行数、回滚文件全文 |
| 表-新增 | 目标表结构与约束、发布前既有行基线、INSERT 列与类型对照、幂等口径 |
| 表-修改 | 精确定位的 WHERE（主键/唯一键）、影响行数、改前备份或可逆方案 |
| 存储过程-新增/修改 | 旧定义、参数与返回值兼容说明、调用方过滤原文、`stored-procedure-rules` 合规点 |

回滚脚本的删除条件必须**按主键或唯一键**。发布脚本要在结果里输出本次生成的键
（如 `UserCodeId`），回滚按该键删。需要时先跑 `validate_sql_parse` 做语法检查。

## 3. 请求模板

复制 `template.md` 填完再调用。`expected_result` 必须逐文件写，不要一句话概括整个包。

## 4. 发布

```text
publish_sql(
  source="<环境名>-prod",          # 如 zongzhuang-mes-prod，禁止 probe/test
  paths=[".../02a-....sql", ".../02b-....sql"],  # 只放执行文件，按顺序
  expected_result="<按 template.md 逐文件写>",
  procedures=["dbo.过程名"],        # 没改过程传 []
  evidence=[".../rollback.sql", ".../SQL-REVIEW-INPUT.md"],
)
```

返回 `released` 表示已提交执行；状态为 `queued` / `publishing` 时用返回的 `id`
调 `get_publish_result` 继续查。`unconfirmed` 先核对目标库和 `execution.log`，不要直接重跑。

## 5. 常见失败原因（自查）

- 回滚按名称/组合键删除，不是按主键。
- 文件不在 `tasks/` 下、不是 UTF-8，或超过 1 MB。
- `paths` 混入回滚文件或说明文件。
- `procedures` 漏填改过的过程，或没改却乱填。
- 预期结果只写「插入成功」，没写影响行数和幂等行为。
- 目标环境不是已配置的 `-prod` 环境。
- 改了执行文件后拿旧哈希、旧记录当准。
