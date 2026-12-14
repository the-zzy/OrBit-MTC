
-- =============================================
-- Author:		<Andraw>
-- Create date: <03 28 2016  9:58AM>
-- Description:	为ToolManage创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ToolManageMainView] @I_PKId CHAR(12) = ''	--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  ToolManageId, ToolNumber, CASE WHEN ToolStatus = '1' THEN '可用'
                                           WHEN ToolStatus = '2' THEN '停用'
                                           WHEN ToolStatus = '3' THEN '报废'
                                           ELSE '未激活'
                                      END AS ToolStatus, InStorage, ToolDescription, ToolManage.ToolTypeId,
            UserCode.UserCodeName AS ToolType, ToolModel, Side, AssetNumber, StorageLocation, Customer.CustomerName,
            ToolManage.ProductId, ProductRoot.ProductName, ToolManage.WorkcenterId, Workcenter.WorkcenterName,
            PurchaseDate, Manufacturer, CanuseNumber, WarningNumber, Size, Ply, ToolManage.qty,
            IIF(ToolManage.ToolTypeId IN ( 'URC1000000T8', 'URC1000000O9' ), dbo.ConvertStrToClumn(dbo.ConvertStrToClumn(StorageLocation,
                                                                                                        '/', 2), '_', 1), '')
            AS SteelArk,
            IIF(ToolManage.ToolTypeId IN ( 'URC1000000T8', 'URC1000000O9' ), dbo.ConvertStrToClumn(dbo.ConvertStrToClumn(StorageLocation,
                                                                                                        '/', 2), '_', 2), '')
            AS SteelRack, LefttopTension, LeftdownTension, RighttopTension, RightdownTension, MiddleTension,
            ToolManage.TProductId, pr.ProductName AS ProductName_, ToolManage.QCOperator AS PersonNumber, ur.PersonName,
            ToolManage.Remark
    FROM    ToolManage
    LEFT JOIN Customer ON ToolManage.CustomerId = Customer.CustomerId
    LEFT JOIN Product ON Product.ProductId = ToolManage.ProductId
    LEFT JOIN ProductRoot ON ProductRoot.ProductRootId = Product.ProductRootId
    LEFT JOIN UserCode ON UserCode.UserCodeId = ToolManage.ToolTypeId
    LEFT JOIN Workcenter ON Workcenter.WorkcenterId = ToolManage.WorkcenterId
    LEFT JOIN ProductRoot pr ON ToolManage.TProductId = pr.DefaultProductId
    LEFT JOIN PersonInfo ur ON ur.PersonNumber = ToolManage.QCOperator
    WHERE   ToolManageId = @I_PKId; 

    RETURN 0;

END;





