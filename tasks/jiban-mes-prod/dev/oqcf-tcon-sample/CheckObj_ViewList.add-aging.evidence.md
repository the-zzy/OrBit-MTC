# CheckObj_ViewList 同时保留「目检」和「老化」

- 目标库：jiban-mes-prod（OrBitXIZC）
- 用户确认两个选项都要：在恢复后的 外观/功能/透锡率/目检 后追加「老化」，共 5 项。
- 发布前现值（2026-12-15 恢复后）：外观/功能/透锡率/目检。
- 回滚：`CheckObj_ViewList.add-aging.rollback.sql` 恢复为 4 项（外观/功能/透锡率/目检）。
