# 套模扫描反查 S 工单补 FactoryId —— 已发布

## 审查

- 第 6 轮 GPT‑6.2 Sol 复核：指两条主查记录矛盾。
- 第 7 轮复核：**通过**。「未发现必须立即回滚的硬伤」。
- 输出：`var/sql-review/codex-round6.md`、`var/sql-review/codex-round7.md`。
- 尚存证据缺口（不影响发布）：其余 25 条「无套模可扫」未逐笔列出；「仅退路命中 33」与「旧有新无 33」两组归属需在材料里写清。

## 归档

按「无 OA 异常问题（已完成）」归档：`tasks/requirements/issue-template-matching-scan-wrong-mo.md`，
索引见 `tasks/README.md`。

## 状态

- 2026-12-07 已发布到 **jiban-mes-prod**（172.16.9.111 / OrBitXIZC）。
- 发布方式：`scripts/proc_tool.py put --source jiban-mes-prod`，事务内 ALTER，已提交。
- 发布文件 SHA256：`3AA4B17366970094EE61E35C89DB1627A69F7DAE2F08AA88E0092B7C8F78EA28`
- 回滚文件 SHA256：`881E1743CFD691AFF63005874C854197820ECB130E41F2EB2C25B7925337E4B8`

## 发布后复核（正式库只读）

`sys.sql_modules` / `sys.objects`：

| 项 | 值 |
|---|---|
| def_len | 8379 |
| `MO.FactoryId=@FactoryId` | 2 处（主查 + 退路） |
| `@FactoryId=m.FactoryId` | 1 处（M 工单查询） |
| modify_date | 2026-12-07 17:08 |

现场工单复算（`001011284786`，`515T2F2DXM14`，数量 10010，FAC10000001A）：

- 补丁后唯一命中 `001011284792`（FAC10000001A，技术实现）。
- 补丁前命中 2 条，另一条为跨厂 `001011284793`（FAC10000000L，BOM 仅 1 行）→ 现场报错的来源。

## 回滚

```
.venv/Scripts/python.exe -I -X utf8 scripts/proc_tool.py put --source jiban-mes-prod ^
  --file tasks/jiban-mes-prod/dev/template-matching-scan-s-order-lookup/sql/Txn_TemplateMatchingScanDoMethod.rollback.sql ^
  --name Txn_TemplateMatchingScanDoMethod
```

发布前基线已核对：`8379 - 补丁增量` 与回滚文件一致，回滚文件首行同为 `ALTER PROCEDURE`。

## 已知影响

补丁后，跨厂 S 工单不再参与反查。全库复算有 8 个 M 工单的扫码由「成功」变为「报缺单」——
这 8 个此前都取到了另一工厂的 S 工单做校验，属同类错误。明细与业务待确认项见
`sql-review-request.md` 第 4 轮记录。同厂多候选（退路无数量条件 + 无 ORDER BY 的 TOP 1）为既有设计缺陷，
本次未动，另立变更。
