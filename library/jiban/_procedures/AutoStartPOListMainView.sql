
-- =============================================
-- Author:		<benson>
-- Create date: <10 31 2016  5:58PM>
-- Description:	为AutoStartPOList创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[AutoStartPOListMainView]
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
		AutoStartPOList.AutoStartPOListId,
		AutoStartPOList.POId,
		PO.POName,
		AutoStartPOList.IsExe,
		AutoStartPOList.CreateDate
	FROM        AutoStartPOList
	inner join PO on PO.POId=AutoStartPOList.POId
	where AutoStartPOListId=@I_PKId
	return 0

END