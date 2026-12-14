



-- =============================================
-- Author:		<OrBit Team:Joey>
-- Create date: <2009.4.22>
-- Description:	<获取Vendor_Product的主视图>
-- =============================================
CREATE PROCEDURE [dbo].[Vendor_ProductMainView] 
@I_PKId char(12)=''					--主键
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
SELECT     TOP (100) PERCENT dbo.Vendor_Product.Vendor_ProductId, dbo.Vendor_Product.ProductId, 
                      [dbo].[RemoveZero](dbo.ProductRoot.ProductName) as ProductName, dbo.UOM.UOMName AS PurchaseUOM, dbo.Vendor_Product.Vendor_ProductKey,
					  dbo.Product.ProductDescription, Vendor_Product.labelPositionid,Vendor_Product.Labelname,           
					  dbo.Product.PurchaseUOMId, dbo.Vendor_Product.RefPrice, dbo.Vendor_Product.PriceUOMId, UOM_1.UOMName AS PriceUOM, 
                      dbo.Vendor_Product.StandardQtyOfLot, dbo.Vendor_Product.StandardLotQtyOfBox, t1.ReceiveModeId, t1.ReceiveMode, t2.IQCTypeID, t2.IQCType
                      ,dbo.Vendor_Product.SamplingRatio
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
END




