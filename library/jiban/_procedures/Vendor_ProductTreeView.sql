




-- =============================================
-- Author:		<OBit Team:Joey >
-- Create date: <2009.4.22>
-- Description:	<获取Vendor_Product导航树>
-- Rev: 10.00
-- =============================================
CREATE PROCEDURE [dbo].[Vendor_ProductTreeView]
@I_PlugInCommand varchar(5)='',			--插件命令
@I_OrBitUserId char(12)='',				--用户ID
@I_OrBitUserName nvarchar(100)='',		--用户名
@I_ResourceId	char(12)='',			--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',		--资源名
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_PKId char(12)='',					--主键
@I_ParentPKId char(12)='',				--用于过滤的上级主键
@I_Parameter nvarchar(100)=''			--插件参数
--以上8个变量为服务固定参数，必须在每一个TreeView过程中进行定义。
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
    if @I_ParentPKId<>''
	begin

		SELECT	TOP (100) PERCENT 
			A.Vendor_ProductId , 
			A.ProductId, 
			b.PrdName as ProductName, 
			a.vendor_productkey as '原厂品号', 
			b.ProductDescription,
			b.PurchaseUOMId, 
			c.UOMName AS PurchaseUOM, 
			d.Labelqty AS '标签数量',
			a.RefPrice, 
			a.Labelname,			
			a.StandardQtyOfLot, 
			a.StandardLotQtyOfBox,
	       a.Vendor_ProductKey,
	       a.StandardBoxQty,
	       a.StandardBoxGrossWeight,
	       a.UnitNetWeight,
	       a.Brand,
	       a.Country AS '产地'
			--t1.ReceiveModeId, 
			--t1.ReceiveMode, 
			--t2.IQCTypeID, t2.IQCType
		FROM       dbo.Vendor_Product a
		     LEFT JOIN product b  ON b.productid = a.productid
			 LEFT JOIN uom c ON c.uomid = b.PurchaseUOMId	
			 LEFT JOIN (SELECT Vendor_Productid,COUNT(1) AS Labelqty  FROM dbo.LabelPosition 
			     WHERE vendorid = @I_ParentPKId GROUP BY Vendor_Productid) AS d ON d.Vendor_Productid = a.Vendor_ProductId	

		WHERE     (a.VendorId = @I_ParentPKId)
		ORDER BY b.PrdName

		return 0
	end

	if @I_PKId<>''
	begin

		SELECT     TOP (100) PERCENT dbo.Vendor_Product.Vendor_ProductId , dbo.Vendor_Product.ProductId, 
							 -- dbo.ProductRoot.ProductName + '  ' + dbo.Product.ProductRevision AS ProductName, 
							  [dbo].[RemoveZero](dbo.ProductRoot.ProductName) as ProductName, 
							  dbo.Product.ProductDescription, 
							  dbo.Vendor_Product.vendor_productkey as VendorProductname, 
							  dbo.Product.PurchaseUOMId, dbo.UOM.UOMName AS PurchaseUOM, dbo.Vendor_Product.RefPrice, 
							  dbo.Vendor_Product.Labelname,
							  dbo.Vendor_Product.PriceUOMId, 
							  UOM_1.UOMName AS PriceUOM, dbo.Vendor_Product.StandardQtyOfLot, dbo.Vendor_Product.StandardLotQtyOfBox,
							  dbo.Vendor_Product.Vendor_ProductKey, t1.ReceiveModeId, t1.ReceiveMode, t2.IQCTypeID, t2.IQCType
		FROM         dbo.Vendor_Product LEFT OUTER JOIN
                          (SELECT     ParameterValue AS IQCTypeID, ParameterDescription AS IQCType
                            FROM          dbo.SysParameter AS SysParameter_1
                            WHERE      (ParameterName = '[IQC Type]')) AS t2 ON dbo.Vendor_Product.IQCType = t2.IQCTypeID LEFT OUTER JOIN
                          (SELECT     ParameterValue AS ReceiveModeId, ParameterDescription AS ReceiveMode
                            FROM          dbo.SysParameter
                            WHERE      (ParameterName = '[Receive Mode]')) AS t1 ON dbo.Vendor_Product.ReceiveMode = t1.ReceiveModeId LEFT OUTER JOIN
							  dbo.UOM AS UOM_1 ON dbo.Vendor_Product.PriceUOMId = UOM_1.UOMId LEFT OUTER JOIN
							  dbo.UOM RIGHT OUTER JOIN
							  dbo.ProductRoot INNER JOIN
							  dbo.Product ON dbo.ProductRoot.ProductRootId = dbo.Product.ProductRootId ON dbo.UOM.UOMId = dbo.Product.PurchaseUOMId ON 
							  dbo.Vendor_Product.ProductId = dbo.Product.ProductId
		WHERE     (dbo.Vendor_Product.Vendor_ProductId = @I_PKId)
		ORDER BY dbo.ProductRoot.ProductName

		return 0
	end


		SELECT     TOP (100) PERCENT dbo.Vendor.VendorId, dbo.Vendor.VendorName, dbo.Vendor_Product.Vendor_ProductId, dbo.Vendor_Product.ProductId,
							  dbo.ProductRoot.ProductName + '  ' + dbo.Product.ProductRevision AS ProductName, dbo.Product.ProductDescription,
							  dbo.Vendor_Product.vendor_productkey as VendorProductname,  dbo.Product.PurchaseUOMId, dbo.UOM.UOMName AS PurchaseUOM, 
							  dbo.Vendor_Product.RefPrice,dbo.Vendor_Product.Labelname, dbo.Vendor_Product.PriceUOMId, UOM_1.UOMName AS PriceUOM, dbo.Vendor_Product.StandardQtyOfLot, dbo.Vendor_Product.StandardLotQtyOfBox,
							   dbo.Vendor_Product.Vendor_ProductKey, t1.ReceiveModeId, t1.ReceiveMode, t2.IQCTypeID, t2.IQCType
		FROM         dbo.Vendor_Product LEFT OUTER JOIN
                          (SELECT     ParameterValue AS IQCTypeID, ParameterDescription AS IQCType
                            FROM          dbo.SysParameter AS SysParameter_1
                            WHERE      (ParameterName = '[IQC Type]')) AS t2 ON dbo.Vendor_Product.IQCType = t2.IQCTypeID LEFT OUTER JOIN
                          (SELECT     ParameterValue AS ReceiveModeId, ParameterDescription AS ReceiveMode
                            FROM          dbo.SysParameter
                            WHERE      (ParameterName = '[Receive Mode]')) AS t1 ON dbo.Vendor_Product.ReceiveMode = t1.ReceiveModeId INNER JOIN
							  dbo.Vendor ON dbo.Vendor_Product.VendorId = dbo.Vendor.VendorId LEFT OUTER JOIN
							  dbo.UOM AS UOM_1 ON dbo.Vendor_Product.PriceUOMId = UOM_1.UOMId LEFT OUTER JOIN
							  dbo.UOM RIGHT OUTER JOIN
							  dbo.ProductRoot INNER JOIN
							  dbo.Product ON dbo.ProductRoot.ProductRootId = dbo.Product.ProductRootId ON dbo.UOM.UOMId = dbo.Product.PurchaseUOMId ON 
							  dbo.Vendor_Product.ProductId = dbo.Product.ProductId
		ORDER BY dbo.Vendor.VendorName


		return 0
END





