
-- =============================================
-- Author:		<YF1002>
-- Create date: <11 21 2018  7:44PM>
-- Description:	为IQCReportProduct创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[IQCReportProductMainView]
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
               
                a.IqcReportSetupid,
                a.Productid,
				b.prdname,
				c.Value,
                a.UOM,
                a.CreateUserid,
				a.MinValue,
                a.MaxValue,
				StdValue
			FROM        IQCReportProduct a
			  INNER JOIN product b ON b.ProductId =a.Productid
			  INNER JOIN dbo.IQCReportSetup c ON c.IQCReportSetupid = a.IqcReportSetupid
			where IQCReportProductId=@I_PKId
			return 0

END

