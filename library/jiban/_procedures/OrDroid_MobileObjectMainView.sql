
-- =============================================
-- Author:		<henry>
-- Create date: <06 18 2016  8:22AM>
-- Description:	为OrDroid_MobileObject创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[OrDroid_MobileObjectMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			SELECT   dbo.OrDroid_MobileObject.MobileObjectSequence, dbo.OrDroid_MobileObject.MobileObjectId, 
                dbo.MobileObject.MobileObjectName, dbo.MobileObject.MobileObjectDesc
			FROM      dbo.OrDroid_MobileObject INNER JOIN
                dbo.MobileObject ON dbo.OrDroid_MobileObject.MobileObjectId = dbo.MobileObject.MobileObjectId
			where OrDroid_MobileObjectId=@I_PKId
			return 0

END