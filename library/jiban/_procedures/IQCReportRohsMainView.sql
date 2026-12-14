
-- =============================================
-- Author:		<yf1002>
-- Create date: <01 24 2019  4:51PM>
-- Description:	为IQCReportRohs创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[IQCReportRohsMainView]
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
                a.IQCReportRohsid,
                a.RohsReportName,
				a.productid,
				a.TestType,
				b.prdname AS productname,
				c.VendorAbbr,
				
				a.MaxName,
				a.MinName,
				a.RohsFlag,
				a.TestResult,
				a.WorkPath,
				a.[Weight],
				a.DeliveryDate,
				a.TestDate,
				a.EnableDate,
                a.cippm,
				a.crppm,a.asppm,a.cdppm,a.HGppm,A.BRppm,a.PBppm,Note,b.SafeMaterial
			FROM        IQCReportRohs a
			    INNER JOIN dbo.Product b ON b.ProductId = a.Productid
				LEFT JOIN vendor c ON c.VendorId = a.Vendorid
			where IQCReportRohsId=@I_PKId
			return 0

END

