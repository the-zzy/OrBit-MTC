
-- =============================================
-- Author:		<1003153>
-- Create date: <01 29 2026  6:30PM>
-- Description:	为WorkCenterBindCust创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[WorkCenterBindCustMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

	SELECT     w.WorkcenterName,c.CustomerName AS KUNNR,c.CustomerName,a.CreateDate,a.CreateUserName,a.ModifyDate,a.ModifyUserName,a.CustomerId 
	FROM        WorkCenterBindCust  a 
	INNER JOIN dbo.Customer c ON c.CustomerId = a.CustomerId
	INNER JOIN dbo.Workcenter w ON w.WorkcenterId = a.WorkCenterId
	WHERE a.WorkCenterBindCustId=@I_PKId
	return 0

END
