-- =============================================
-- Author:		<henry>
-- Create date: <09  2 2010  2:01PM>
-- Description:	为Label创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[LabelMainView]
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
		dbo.Label.LabelId, 
		dbo.Label.LabelName, 
		dbo.Label.LabelRevision, 		
		dbo.Label.CustomerId, 
		dbo.Customer.CustomerName,label.LabelDataSource,
		dbo.OrderFieldSetting.OrderFieldSettingId,
		dbo.OrderFieldSetting.OrderName,
		dbo.Label.LabelDescription, 
		dbo.Label.LabelFile,
		dbo.Label.DrawingSheet,
		dbo.Label.LabelSQLString as O_SQL_LabelSQLString,
		dbo.Label.ModifyDate,
		dbo.Label.CreateDate
	FROM         dbo.Label 
	LEFT OUTER JOIN dbo.Customer ON dbo.Label.CustomerId = dbo.Customer.CustomerId
	LEFT OUTER JOIN dbo.OrderFieldSetting ON dbo.Label.OrderFieldSettingId = dbo.OrderFieldSetting.OrderFieldSettingId
	where Label.LabelId=@I_PKId 

	return 0


END

