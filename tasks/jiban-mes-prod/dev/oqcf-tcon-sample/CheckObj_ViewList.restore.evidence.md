# CheckObj_ViewList 恢复「目检」

- 目标库：jiban-mes-prod（OrBitXIZC）
- 2026-12-09 09:22:44 由 sa@A4011172N（SSMS）改成 外观/功能/透锡率/老化，SysDBSVN 记录 `SSVN00000HZD`；当时该机 MES 客户端登录人 2061399（饶友明）。
- 12-09 之前版本（SysDBSVN `SSVN00000HA0`，2026-11-04 16:57，Zhuozheny）：外观/功能/透锡率/目检。
- 本次发布恢复为 12-09 之前的定义：外观/功能/透锡率/目检。
- 回滚：`CheckObj_ViewList.restore.rollback.sql` 恢复为 12-09 后的定义（外观/功能/透锡率/老化）。
