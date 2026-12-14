
-- =============================================
-- Author:		<HENRY>
-- Create date: <10  4 2015  8:00PM>
-- Description:	为ProductBarcodeDC创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductBarcodeDCMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			SELECT   TOP (100) PERCENT dbo.ProductBarcodeDC.ProductBarcodeDCId, dbo.ProductBarcodeDC.ProductBarcodeId, 
								dbo.ProductBarcodeDC.SpecificationId, dbo.ProductBarcodeDC.MESTxnObjectParameterId, 
								dbo.SpecificationRoot.SpecificationName + ' ' + dbo.Specification.SpecificationRevision AS SpecificationName, 
								dbo.ProductBarcodeDC.IsMoveInDC,dbo.ProductBarcodeDC.ScanSequence, 
								dbo.MESTxnObjectParameter.TxnParameterName + ' (' + dbo.SysText.Text2 + ')' AS TxnParameterName,CheckRuleSP
				FROM      dbo.ProductBarcodeDC INNER JOIN
								dbo.MESTxnObjectParameter ON 
								dbo.ProductBarcodeDC.MESTxnObjectParameterId = dbo.MESTxnObjectParameter.MESTxnObjectParameterId INNER JOIN
								dbo.SysText ON dbo.MESTxnObjectParameter.TxnParameterName = dbo.SysText.TextModule INNER JOIN
								dbo.Specification ON dbo.ProductBarcodeDC.SpecificationId = dbo.Specification.SpecificationId INNER JOIN
								dbo.SpecificationRoot ON dbo.Specification.SpecificationRootId = dbo.SpecificationRoot.SpecificationRootId
			where ProductBarcodeDCId=@I_PKId
			return 0

END