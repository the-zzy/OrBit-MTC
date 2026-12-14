
-- =============================================
-- Author:		<terry>
-- Create date: <02 29 2012 10:49AM>
-- Description:	为Workcenter_ProductFamily创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[Workcenter_ProductFamilyMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

		SELECT   dbo.Workcenter_ProductFamily.Workcenter_ProductFamilyId,  dbo.Workcenter_ProductFamily.WorkcenterId, dbo.Workcenter_ProductFamily.ProductFamilyId, dbo.ProductFamily.ProductFamilyName, 
                      dbo.ProductFamily.ProductFamilyShortName, dbo.ProductFamily.ProductFamilyDescription
FROM         dbo.Workcenter_ProductFamily INNER JOIN
                      dbo.ProductFamily ON dbo.Workcenter_ProductFamily.ProductFamilyId = dbo.ProductFamily.ProductFamilyId
			where Workcenter_ProductFamilyId=@I_PKId
			return 0

END