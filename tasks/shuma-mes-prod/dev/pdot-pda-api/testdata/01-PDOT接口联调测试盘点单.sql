-- PDOT 接口真机联调用测试盘点单（数码正式库 shuma-mes-prod）
-- 创建日期：2026-12-09
-- 用途：为 PDA 真机联调提供一张只含 5 台设备的专用盘点计划，不影响正式盘点计划 STA1000000UH。
-- 影响面：新增 dbo.Stocktake 1 行、dbo.StocktakeCheckList 5 行；不修改任何既有行。
-- 回滚：testdata/02-回滚-PDOT接口联调测试盘点单.sql（先恢复资产台账，再删这两张表的测试行）

SET NOCOUNT ON;
GO

-- 1. 盘点计划：状态 10=开放，Factoryid=FAC10000001A（FactoryName=1010，测试资产所属公司）
INSERT INTO dbo.Stocktake
(
    StocktakeId, StocktakeName, StocktakeDescription, StocktakeDate, Factoryid,
    StocktakeType, StocktakeUser, WorkcenterId, CellId, StocktakeStatus,
    ApproveUserId, ApproveDate, CreateUserId, CreateDate
)
VALUES
(
    'STA1000000UZ', 'PDOT联调测试', 'PDOT接口联调测试盘点单 2026-12-09', GETDATE(), 'FAC10000001A',
    '40', '1000019', '            ', '            ', '10',
    NULL, NULL, '1000019', GETDATE()
);
GO

-- 2. 盘点明细：现场手上的 5 台设备
INSERT INTO dbo.StocktakeCheckList
(
    StocktakeCheckListId, StocktakeId, AssetDetailid, Company, TypeName,
    AssetNum, EquipmentNumber, Descriptionx, ExtDescription, UOM,
    QTY, CostCenter, IsSoftAsset, Roomer, ZoneCode,
    NotActiver, FirstCheckQTY, FirstCheckOperator, FirstCheckDate, ReCheckQTY,
    ReCheckOperator, ReCheckDate, Remark, IsCancel, CreateUserId, CreateDate
)
VALUES
('STCLTEST0001', 'STA1000000UZ', 'ASTD00000GNS', '1010', '', '2000382', NULL,
 N'普太鹰眼智能制造测试系统V3.0', N'赠送-测试机框+流量模块+功率模块+辅料', N'台', 1, '0000110421',
 N'制造中心-生产部-通信管理组', N'冯秋云', '20201', 0, 0, '', NULL, 0, '', NULL, N'PDOT接口联调测试 2026-12-09', 0, '1000019', GETDATE()),
('STCLTEST0002', 'STA1000000UZ', 'ASTD00000GNT', '1010', '', '2000383', NULL,
 N'普太鹰眼智能制造测试系统V3.0', N'赠送-测试机框+流量模块+功率模块+辅料', N'台', 1, '0000110421',
 N'制造中心-生产部-通信管理组', N'冯秋云', '20208', 0, 0, '', NULL, 0, '', NULL, N'PDOT接口联调测试 2026-12-09', 0, '1000019', GETDATE()),
('STCLTEST0003', 'STA1000000UZ', 'ASTD00000JI8', '1010', '', '3001185', NULL,
 N'普太鹰眼智能制造测试系统V3.0', N'测试机框+流量模块+功率模块+辅料-含环回设备1套', N'台', 1, '0000110432',
 N'制造中心-工程部-设备组', N'刘益闽', '20216', 0, 0, '', NULL, 0, '', NULL, N'PDOT接口联调测试 2026-12-09', 0, '1000019', GETDATE()),
('STCLTEST0004', 'STA1000000UZ', 'ASTD00000IFK', '1010', '', '3001337', NULL,
 N'普太鹰眼智能制造测试系统V3.0', N'测试机框+流量模块+功率模块+辅料-含环回设备1套', N'台', 1, '0000110450',
 N'制造中心-生产部-通信车间', N'冯秋云', '20201', 0, 0, '', NULL, 0, '', NULL, N'PDOT接口联调测试 2026-12-09', 0, '1000019', GETDATE()),
('STCLTEST0005', 'STA1000000UZ', 'ASTD00000JJI', '1010', '', '3001349', NULL,
 N'普太鹰眼智能制造测试系统V3.0', N'测试机框+流量模块+功率模块+辅料-含环回设备2套', N'台', 1, '0000110432',
 N'制造中心-工程部-设备组', N'刘益闽', '20216', 0, 0, '', NULL, 0, '', NULL, N'PDOT接口联调测试 2026-12-09', 0, '1000019', GETDATE());
GO
