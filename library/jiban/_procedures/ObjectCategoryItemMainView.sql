
-- =============================================
-- Author:		<andraw>
-- Create date: <10 21 2016 12:31PM>
-- Description:	为ObjectCategoryItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ObjectCategoryItemMainView]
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
			    ObjectCategoryItemId,
				ObjectCategoryId,
			    StoredProcedureName,
                StoredProcedureCode O_SQL_StoredProcedureCode
			
			FROM        ObjectCategoryItem
			   where ObjectCategoryItemId=@I_PKId and ObjectCategoryItem.IsCancel=0
			return 0

END