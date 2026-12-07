# GetBinKey Netflix 更新语句重编译

- 目标：越南正式库 10.254.2.72 / OrBitXIZC。以只读方式导出当前定义。
- 变更：GetBinKey.fix.sql 仅在 @flat=0 的 Netflix 后缀分支的目标 UPDATE 加 OPTION (RECOMPILE)。
- 回滚：GetBinKey.rollback.sql 与 GetBinKey.baseline.sql 仅有 CREATE → ALTER 的差异。发布前核对实时定义与基线，以及发布、回滚会话的 ANSI_NULLS 和 QUOTED_IDENTIFIER 均为 ON。
- SHA256：基线 11829A55816AB4A250A4968B96B20630F42CBB9154AC62E9B162B120AAB8937D；修复 B872492D2DBEDBB9DE8AF9E978C4FFD00B549D716B806DABCF49B86818170FBD；回滚 6FB7EED43D551024C249DAE5D22937F3F70927732101B16D36F7A706C0EC42F3。
- GPT‑6.2 Sol 静态审查：通过。过程原有分组领取并发竞争及异常处理结构保留；重编译可能改变执行计划及锁行为。
- 语法验证：zongzhuang-mes-test 对修复和回滚均已 PARSEONLY 通过。
- 运行验证及发布：未完成。需在具备越南基板代表数据的测试库覆盖已有绑定、首次取用和并发领取，比较实际计划、逻辑读、CPU、返回和分配状态。正式库未执行 ALTER。
- 客户验收：发布后通过烧录工具验证 Netflix 取用和后续烧录，记录 SN、取用耗时及是否出现 502。现场慢语句基线为 56.15 秒、53,149,033 次逻辑读。

## 客户执行后的只读复核

2026-12-05 14:36:27（越南库时间）线上过程已更新，目标 UPDATE 包含 OPTION (RECOMPILE)。过程文本在忽略行尾空白和 CREATE/ALTER 声明差异后与修复脚本一致。ANSI_NULLS 与 QUOTED_IDENTIFIER 均为 ON。复核时无该过程的缓存执行记录，端到端结果待验证。
