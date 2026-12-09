
-- =============================================
-- Author:		<Andraw>
-- Create date: <11 10 2016 10:51PM>
-- Description:	为PredictInStorage创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
create PROCEDURE [dbo].[PredictInStorageAVMainView]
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
			    PredictInStorage.PredictInStorageId,   
				[dbo].[RemoveZero](MO.MOName) MOName,
				PredictInStorage.PredictInStorageQty,
				PredictInStorage.OrderName,
			    PredictInStorage.SOName,
				[dbo].[RemoveZero](ProductRoot.ProductName) as ProductName,
				Product.ProductDescription,
               PersonInfo.PersonName as PredictInStorageOperator
			FROM        PredictInStorage
			       inner join Product on Product.ProductId=PredictInStorage.ProductId
				      inner join ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId 
					   inner join PersonInfo on PersonInfo.PersonNumber=PredictInStorage.PredictInStorageOperator 
                                         inner join MO on MO.MOId=PredictInStorage.MOId
			          where PredictInStorageId=@I_PKId
			return 0

END