# BOM 位号超宽筛查

- 目标与范围：在基板正式库核对 `BAL_TableToJson` 第 113 行的位号写入风险。使用单条只读 `SELECT`，无需回滚。
- 文件：`find-affected-orders.sql`。SHA256 `26FB5152A768E1335B6F6F40A3F6A730CCDBA81C070CA1FA3A9AEB48214947E7`。
- GPT‑6.2 Sol 审查：通过。保留过程的 BOM 关联和英文逗号拆分规则。按审查意见排除尾随空格和无法通过工单号归一化访问的值。
- 验证与执行：2026-12-05，修订文件通过 `scripts/query_meta.ps1 -Action sql -Limit 0` 在 `jiban-mes-test` 成功返回数据，随后使用同一文件和入口查询 `jiban-mes-prod`。正式库、`tempdb` 及 `BOMItem.LTEXT` 均为 `Chinese_PRC_CI_AS`。
- 正式库结果：57,588 个工单号命中，其中 `001050109852` 的最长片段为 56 字节，其余 57,587 个工单号中的最长片段为 255 字节。筛查包括历史工单，未复跑生产过程。
