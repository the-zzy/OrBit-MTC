
-- =============================================
-- Author:		<Wang AL>
-- Create date: <2020.03.03>
-- Description:	为PO创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE  PROCEDURE [dbo].[MIPOItemLotTreeView]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_FiltCondition NVARCHAR(MAX) = '' ,	--过滤条件表达式
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKId CHAR(12) = '' ,				--主键
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(100) = ''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView
    IF @I_ParentPKId <> ''
    BEGIN
        SELECT  a.VendorDeliveryItemLotId, a.VendorDeliveryItemId, a.BoxSN, a.LotSN AS MLotSN, b.prdname AS ProductName,
                CONVERT(FLOAT, a.LotQty) AS LotQty, a.ProductionDateCode, a.ProductionLotNO, a.IsReceiveScan AS '点收',
                a.PrintCount, a.IsSpare, a.CreateDate
        FROM    VendorDeliveryItemLot a ( NOLOCK )
        LEFT JOIN dbo.Product b ( NOLOCK ) ON b.ProductId = a.Productid
        WHERE   VendorDeliveryItemId = @I_ParentPKId AND a.IsCancel = 0
        ORDER BY a.BoxSN, a.LotSN;

        RETURN 0;
    END;

    IF @I_PKId <> ''
    BEGIN
        SELECT  a.VendorDeliveryItemLotId, a.VendorDeliveryItemId, a.BoxSN, a.LotSN AS MLotSN, b.prdname AS ProductName,
                CONVERT(DECIMAL(18, 2), a.LotQty) AS LotQty, a.ProductionDateCode, a.ProductionLotNO,
                a.IsReceiveScan AS '点收', a.PrintCount, a.IsSpare, a.CreateDate
        FROM    VendorDeliveryItemLot a ( NOLOCK )
        LEFT JOIN dbo.Product b ( NOLOCK ) ON b.ProductId = a.Productid
        WHERE   VendorDeliveryItemId = @I_PKId;

        RETURN 0;
    END;

	---raoym 2024-01-26 因为没有父级主键和主键 直接返回空就可以了。不然加载数据会造成界面卡顿 ----------
	IF @I_ParentPKId = '' AND @I_PKId =''  
		RETURN 0
	--------------------------------------------------------

    SELECT  a.VendorDeliveryItemLotId, a.VendorDeliveryItemId, a.LotSN AS MLotSN,
            CONVERT(DECIMAL(18, 2), a.LotQty) AS LotQty, a.BoxSN, a.ProductionDateCode, a.ProductionLotNO,
            a.IsReceiveScan AS '点收', a.PrintCount, a.IsSpare, a.CreateDate
    FROM    VendorDeliveryItemLot a ( NOLOCK )
    WHERE   a.IsCancel = 0;

    RETURN 0;
END;






