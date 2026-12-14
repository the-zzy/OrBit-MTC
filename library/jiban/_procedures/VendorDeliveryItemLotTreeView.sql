
-- =============================================
-- Author:		<terry>
-- Create date: <02 28 2012  9:57AM>
-- Description:	为VendorDeliveryItemLot创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[VendorDeliveryItemLotTreeView]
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
	--DECLARE @templotsn TABLE(lotsn VARCHAR(50),boxsn VARCHAR(50),lotqty DECIMAL(18,4),isfix BIT,
	--     cellid VARCHAR(12)

	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView
    IF @I_ParentPKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
	 
        SELECT b.VendorDeliveryItemLotId, c.VendorDeliveryName, d.prdname, a.ItemQtyDelivery, b.BoxSN, b.LotSN, b.LotQty,
                IIF(ISNULL(b.IsReceiveScan, 0) = 1, '已点收分配', '未点收') AS '状态', b.ProductionDateCode AS '生产批次', b.ProductionLotNO AS '生产批次2',
				res.CreateDate AS '送货日期',
			--b.ReceivedQty AS 分配数量 ,
                b.CellId, Cell.CellName, d.ProductDescription
        FROM    dbo.VendorDeliveryItem a
        INNER JOIN dbo.VendorDelivery c ON c.VendorDeliveryId = a.VendorDeliveryId
        LEFT JOIN VendorDeliveryItemLot b ON b.VendorDeliveryResid = a.vendordeliveryresid AND b.VendorDeliveryItemId = a.VendorDeliveryItemId
        LEFT JOIN Product d ON d.ProductId = a.ProductId
        LEFT JOIN dbo.TmpDeliveryResItem k ON k.Vendordeliveryitemid = a.VendorDeliveryItemId AND k.Productid = a.ProductId
        LEFT JOIN Cell ON Cell.CellId = b.CellId
		LEFT JOIN dbo.VendorDeliveryRes res ON res.VendorDeliveryResID=a.vendordeliveryresid
	
        WHERE   a.vendordeliveryresid = @I_ParentPKId AND k.Lotsn IS  NULL
        --WHERE   a.VendorDeliveryItemId = @I_ParentPKId AND k.Lotsn IS  NULL
        UNION ALL
        SELECT b.VendorDeliveryItemLotId, c.VendorDeliveryName, d.prdname, a.ItemQtyDelivery, b.Boxsn, b.Lotsn, b.Lotqty,
                IIF(b.IsFix = 0, '已点收未分配', '已点收分配') AS '状态',  '' AS '生产批次','' AS '生产批次2',	res.CreateDate AS '送货日期',
			--IIF(b.isfix = 1,Lotqty,0) AS 已分配数量 ,
                b.Cellid, Cell.CellName, d.ProductDescription
        FROM    dbo.VendorDeliveryItem a
        INNER JOIN dbo.VendorDelivery c ON c.VendorDeliveryId = a.VendorDeliveryId
        INNER  JOIN dbo.TmpDeliveryResItem b ON b.VendordeliveryResid = a.vendordeliveryresid AND b.Vendordeliveryitemid = a.VendorDeliveryItemId
        LEFT JOIN Product d ON d.ProductId = a.ProductId
        LEFT JOIN Cell ON Cell.CellId = b.Cellid
		LEFT JOIN dbo.VendorDeliveryRes res ON res.VendorDeliveryResID=a.vendordeliveryresid
	
        WHERE   a.vendordeliveryresid = @I_ParentPKId;
        --WHERE   a.VendorDeliveryItemId = @I_ParentPKId;
    
        RETURN 0; 
    END;

    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        SELECT  b.Vendordeliveryresitemid, a.Deliveryordername AS '收货单号', c.VendorName, d.ProductName AS productname,
                b.Status, CAST(b.DeliveryQty AS FLOAT) AS 交货单数量, CAST(b.ReceivedQty AS FLOAT) AS 点收数量, 
                CAST(b.RejectQty AS FLOAT) AS ItemQtyRejected, CAST(b.IQCQTY AS FLOAT) AS QC确认数量, f.IQCOrder AS '抽检单',
                a.Vendorname AS VendorDescription, e.ProductDescription,
					--Cell.CellId,
					--Cell.CellName,
                CONVERT(CHAR, a.CreateDate, 23) AS deliverydate,
                CASE WHEN ISNULL(b.ReceivedQty, 0) = 0 THEN '[RowColor:Y4Z]'
                     WHEN ISNULL(b.ReceivedQty, 0) = ISNULL(b.DeliveryQty, 0) THEN '[RowColor:YAZ]'
                END ColorControlId
    FROM    VendorDeliveryRes a
        INNER JOIN Vendordeliveryresitem b ON ( b.Vendordeliveryresid = a.VendorDeliveryResID )
        LEFT JOIN Vendor c ON ( c.VendorId = a.Vendorid )
       LEFT JOIN ProductRoot d ON ( d.DefaultProductId = b.Productid )
        LEFT JOIN Product e ON ( e.ProductId = b.Productid )
        LEFT JOIN IQCOrder f ON ( f.IQCOrderid = b.iqcorderid )

			--left join Cell on Cell.CellId = b.CellId
        WHERE   b.Vendordeliveryresitemid = @I_PKId
        ORDER BY a.CreateDate DESC;
        RETURN 0;
    END;
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			--if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			--begin
			--	set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
			--	SELECT   COUNT(*) AS CountId
			--			FROM      dbo.Vendordeliveryresitem INNER JOIN
			--			dbo.WorkflowStep ON dbo.Vendordeliveryresitem.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.Vendordeliveryresitem.WorkflowStepId =@I_Parameter 
			--	return 0
			--end
			
			--if ltrim(@I_Parameter)<>''
			--begin
			--	SELECT  * 
			--			FROM         dbo.Vendordeliveryresitem INNER JOIN
			--			  dbo.WorkflowStep ON dbo.Vendordeliveryresitem.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			  dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.Vendordeliveryresitem.WorkflowStepId =@I_Parameter			
			--	return 0
			--end 
			
			--向前台返回所有的数据时执行
    SELECT  b.Vendordeliveryresitemid, a.Deliveryordername AS '收货单号', c.VendorName, d.ProductName AS productname,
            b.Status, CAST(b.DeliveryQty AS FLOAT) AS 交货单数量, CAST(b.ReceivedQty AS FLOAT) AS 点收数量,
            CAST(b.RejectQty AS FLOAT) AS ItemQtyRejected, CAST(b.IQCQTY AS FLOAT) AS QC确认数量, f.IQCOrder AS '抽检单',
            a.Vendorname AS VendorDescription, e.ProductDescription, CONVERT(CHAR, a.CreateDate, 23) AS deliverydate,
            CASE WHEN ISNULL(b.ReceivedQty, 0) = 0 THEN '[RowColor:Y4Z]'
                 WHEN ISNULL(b.ReceivedQty, 0) = ISNULL(b.DeliveryQty, 0) THEN '[RowColor:YAZ]'
            END ColorControlId
    FROM    VendorDeliveryRes a
    INNER JOIN Vendordeliveryresitem b ON ( b.Vendordeliveryresid = a.VendorDeliveryResID )
    LEFT JOIN Vendor c ON ( c.VendorId = a.Vendorid )
    LEFT JOIN ProductRoot d ON ( d.DefaultProductId = b.Productid )
    LEFT JOIN Product e ON ( e.ProductId = b.Productid )
    LEFT JOIN IQCOrder f ON ( f.IQCOrderid = b.iqcorderid )
    ORDER BY a.CreateDate DESC;

    RETURN 0;
END;




