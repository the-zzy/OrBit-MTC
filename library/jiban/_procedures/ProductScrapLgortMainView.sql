
-- =============================================
-- Author:		<yf1002>
-- Create date: <12  9 2020  5:13PM>
-- Description:	为ProductScrapLgort创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductScrapLgortMainView]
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
                a.Factoryid,
				a.ProductName,
                a.Lgort,
			    b.FactoryName,
                CONVERT(CHAR,a.Minqty) minqty,
                CONVERT(CHAR,a.Maxqty) maxqty,
				a.Productid,a.Remark
			FROM        ProductScrapLgort a
			    INNER JOIN dbo.Factory b ON b.FactoryId=a.factoryid
			where ProductScrapLgortId=@I_PKId
			return 0

END