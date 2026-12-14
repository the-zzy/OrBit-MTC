
-- =============================================
-- Author:		<yf1002>
-- Create date: <11 18 2017 11:27AM>
-- Description:	为LabelPosition创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[LabelPositionMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			SELECT  
			    b.prdname AS productname,
			    a.vendorid,
			    a.LabelName, 
				a.preChar,
				a.BarcodeLen,
			    a.MaterialPositfrom,
                a.MaterialPositto,
                a.DateCodePositFrom,
                a.DateCodePositTo,
				a.LotNoPositionFrom,
                a.LotNoPositionTo,
                a.QtyPositionfrom,
                a.QtyPositionTo,
                a.IsScanMaterial,
                a.IsScanLable,
                a.IsScanDatecode,
                a.IsScanQty,
                a.CreateUserId
			FROM        LabelPosition a
			     INNER JOIN dbo.Product b ON b.ProductId = a.productid
			where a.LabelPositionId=@I_PKId
			return 0

END