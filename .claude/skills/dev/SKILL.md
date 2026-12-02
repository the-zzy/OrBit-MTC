---
name: dev
description: >-
  开发调度。用户输入 /dev 时使用。只调度开发相关技能：四类对象（标准元、静态事务、查询元、移动事务）的新建和修改、建表、看板、API、标签、工具函数。
  不做运维排错，不修生产事故。已有对象怎么用走对应运维梳理技能。
---

# 开发调度

用户说了 `/dev`，这一轮只做开发。不排错，不修生产数据，不转去运维技能。

本技能只点名下一份要读的技能。规范、步骤、交付格式以那份技能为准，不要在这里自己编。

一次需求要动多个环节、或要边做边交叉校验时，也可以走编排脚本 `/dev-flow`（`.claude/workflows/dev-flow.js`）：它按本表派活，把每份技能的红线单独读出来，再用独立评审过一遍。单点小改动直接按本表做，不必起编排。

## 先定库

要查库、看过程、写交付到 `tasks/` 时，先读 `.claude/skills/mes-db/SKILL.md`，选定唯一一套库。查 `SELECT` 前再读 `.claude/skills/sql-query-safety/SKILL.md`。

## 四类对象

同一类对象拆成两份技能：运维回答「已有的怎么用」，开发才新建和改。先复用 `tasks/{MCP名}/flow/.../survey.md`，没有才按运维那份梳，须带流程图。

| 对象 | 运维 | 开发 |
|---|---|---|
| 标准元对象 | `.claude/skills/ops-metadata-survey/SKILL.md` | `.claude/skills/dev-standard-metadata/SKILL.md` |
| 静态事务对象 | `.claude/skills/ops-static-txn-survey/SKILL.md` | `.claude/skills/dev-static-txn/SKILL.md` |
| 查询元对象 | `.claude/skills/ops-query-metadata-survey/SKILL.md` | `.claude/skills/dev-report-metadata/SKILL.md` |
| 移动事务对象 | `.claude/skills/ops-mobile-txn-survey/SKILL.md` | `.claude/skills/dev-mobile-txn/SKILL.md` |

开发格和运维格不要混用。新建标准元不要抄查询元的只读默认值；新建移动事务不要拿 `dev-static-txn` 的 `ObjectScript` 去填。

挂到已有功能下面、只要显示不要保存和删除，仍读标准元技能。那是子页，不是查询元。

## 按意图点名

| 用户要做什么 | 读这份 |
|---|---|
| 四类对象：已有怎么用，或新建/改 | 上一节对应那一格 |
| 注册或改插件（`SysPlugIn` / `OrDroidPlugin`）、挂 PC 菜单 | `.claude/skills/dev-plugin/SKILL.md`（「生成插件」默认生成标准插件；OrDroid 插件走客户端按钮） |
| 新建或改 `{表名}_MTable.sql` | `.claude/skills/dev-create-table/SKILL.md` |
| 查插件、元对象、查询元字段和按钮 | `.claude/skills/mes-meta-query/SKILL.md` |
| 看板、ECharts、`WebAPI_` | `.claude/skills/dev-kanban-echart/SKILL.md` |
| 对外 API、网关 bson、ESB | `.claude/skills/dev-api-interface/SKILL.md` |
| 标签 / `.mrt` / 电脑打印模板 | `.claude/skills/dev-label-mrt/SKILL.md` |
| 主键、消息、邮件等通用函数 | `.claude/skills/dev-utils-toolkit/SKILL.md` |
| 新建或改页面版式 | `.claude/skills/dev-frontend-design/SKILL.md` |
| 改工作台/助手自身配置（CLAUDE.md、.claude/、hooks、MCP、权限、技能） | `.claude/skills/claude-code-config/SKILL.md` |

一次需求要几份技能时，按上表列出顺序，先告诉用户再逐个 Read。未确认方案前不要开写交付。表里没有的那类活，先看下节。

## 还没有单独步骤的

弹窗（`DialogParameter` / `UDialogParameter`）没有独立技能。标准元和查询元都是抄同组既有按钮；同组没有就停下来问。

## 禁止

- 去做 `/ops` 那一支的事（报错排查、修数据、联系运维执行）
- 跳过点名的技能，直接手写交付
- 一次需求里混进无关的看板、API、标签，除非用户点名要
