
-- =============================================
-- Author:		<phoenix>
-- Create date: <03  6 2017  9:49PM>
-- Description:	为Interface_MOInStorage创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[Interface_MOInStorageMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

	declare @SumStorageQty decimal(18,4)=0
	declare @CurStorageQty decimal(18,4)=0
	declare  @PredictInStorageId char(12)=''
	declare @SoName nvarchar(50)=''

		SELECT  @PredictInStorageId=PredictInStorageId 	FROM    Interface_MOInStorage
		where Interface_MOInStorageId=@I_PKId

		select @SoName=SOName from PredictInStorage where PredictInStorageId=@PredictInStorageId

		SELECT    @CurStorageQty=sum(InStorageQty)     FROM        Interface_MOInStorage
		where PredictInStorageId=@PredictInStorageId

		SELECT    @SumStorageQty=sum(InStorageQty)     FROM        Interface_MOInStorage a
		 inner join PredictInStorage b on a.PredictInStorageId=b.PredictInStorageId
		 where b.SOName=@SoName and a.ExecStatus=1 group by b.SOName

			SELECT     
                PredictInStorageId,
                MOName,
				MBLNR,
                InStorageQty,LGORT,
				@CurStorageQty as CurStorageQty,
				@SumStorageQty as SumStorageQty,  
				InStorageQty AS checkqty,                      
				 Msg				
			FROM        Interface_MOInStorage
			where Interface_MOInStorageId=@I_PKId
			return 0

END


