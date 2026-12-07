---
title: 总装 DCPZ 22 寸 NEC 标签打印异常
status: 已完成（2026-12-07 正式库上线并经现场确认）
type: 无 OA 异常问题
library: zongzhuang-mes-prod
link: tasks/zongzhuang-mes-prod/ops/nec22-print-data-check/SQL-REVIEW.md
recorded: 2026-12-07
---

# 总装 DCPZ 22 寸 NEC 标签打印异常

| 项目 | 记录 |
|---|---|
| 来源 | 现场反馈，无 OA |
| 功能 | 摆板采集打印中东（`DCPZ`） |
| 订单 | 销售订单 `2010179102`，MES 订单 `201017910200`，机型 `LCD-E224F-C-5` |
| 标签 | `LAB100000N7O`，`NEC显示器22寸(最新).btw`，文件 `FTP200009L9A` |
| 状态 | 2026-12-07 总装正式库上线，现场确认已修复 |

## 问题与原因

现场反馈打印的逐件 SN 一直使用默认值，换托后没有更新。用原打印入口实测，旧数据源 `dbo.LabelDS_TVPrint_ZHONGDONG_PalletPrint` 返回的 13 列中仅托盘号有值。样本托盘在 `ShipPallet` 有有效装托记录，但在该过程内连接的 `KDPalletInfo` 没有记录。旧过程本身也不输出逐件 SN。外层接口仍返回状态 `0` 和「标签打印成功」，使取数失败不易识别。

## 修复

- 创建并绑定 22 寸专用过程 `dbo.LabelDS_NECDisplayer22Bybtw_PalletPrint`，按托盘读取 `ShipPallet` 中未取消的箱号，按原箱号排序，返回 `PalletSN`、`ZTSL`、`SN1`～`SN72`。尾托的空位返回 `NULL`。
- 首次试打确认纸面数据随托盘更新。按现场反馈再次更新专用过程，输出 SN 时去除前导 `0`，保留中间字符和原排序。
- 现场使用现有 22 寸模板完成验证。24 寸标签及旧中东通用过程未修改。

## 验证与关闭

| 验证项 | 结果 |
|---|---|
| 正式库满托 `P20101791020000013` | 72 个 SN，均为去前导零后的样本值 |
| 正式库尾托 `P20101791020000014` | 24 个 SN，后 48 个位置为 `NULL` |
| 首次现场试打 `P20101791020000001` | 纸面显示 72 件，抽查 6 个 SN 与装托记录一致 |
| 最终现场反馈 | 去前导零版已修复，现场确认完成 |

执行、审查和回滚见 [SQL 审查与发布记录](../zongzhuang-mes-prod/ops/nec22-print-data-check/SQL-REVIEW.md)。[取数修复前后结果集](../zongzhuang-mes-prod/ops/nec22-print-data-check/print-dataset-comparison.json) 记录首次修复的字段变化，最终去零验证见发布记录。
