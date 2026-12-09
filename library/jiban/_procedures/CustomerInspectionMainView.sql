
-- =============================================
-- Author:		<Andraw>
-- Create date: <12  1 2016  2:51PM>
-- Description:	为CustomerInspection创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[CustomerInspectionMainView]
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
			    CustomerInspectionId, 
                --FactoryName,
                --InStorageDate,
                CustomerName,
                ProductName,
                ProductDescription,
                SOName,
                SaleQty,
                FirstInStorageTime,
                StatementDate,
                IntradayInStorageQty,
                AccumulatedInStorageQty,
                IntradayAWQty,
                AccumulatedAWQty,
                IntradayOutStorageQty,
                AccumulatedOutStorageQty,
                AllowDeliveringQty,
                DetectedQty,
                NotInStorageQty,
                --InStoragePlace,
               PersonInfo.PersonName InStorageOperator,
                BadnessQty
			FROM        CustomerInspection
			   inner join PersonInfo on PersonInfo.PersonNumber=CustomerInspection.InStorageOperator 
			where CustomerInspectionId=@I_PKId
			return 0

END