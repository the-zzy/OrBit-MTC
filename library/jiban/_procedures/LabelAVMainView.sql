-- =============================================
-- Author:<Orbit Team Andraw>
-- Create date: <2016.08.12>
-- Description:	删除TVLabel表的数据
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[LabelAVMainView]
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
		dbo.Label.LabelDescription, 	
		dbo.Label.CustomerId, 
		dbo.OrderFieldSetting.OrderFieldSettingId,
		dbo.Customer.CustomerName,	
		dbo.OrderFieldSetting.OrderName,
		dbo.Label.ModelSettingId,
		ModelSetting.ModelName,
		dbo.Label.LabelDataSource,
		UserCode.UserCodeDescription as LabelDataSourceDesc,
		dbo.Label.ModifyDate,
		dbo.Label.CreateDate,
		dbo.Label.LabelFile,
		dbo.Label.DrawingSheet,
		dbo.Label.LabelSQLString as O_SQL_LabelSQLString

	FROM         dbo.Label 
	      LEFT OUTER JOIN dbo.Customer ON dbo.Label.CustomerId = dbo.Customer.CustomerId
	         LEFT OUTER JOIN dbo.OrderFieldSetting ON dbo.Label.OrderFieldSettingId = dbo.OrderFieldSetting.OrderFieldSettingId
			       left join ModelSetting on ModelSetting.ModelSettingId=dbo.Label.ModelSettingId
	                 left join UserCode on UserCode.UserCodeName=dbo.Label.LabelDataSource

	where Label.LabelId=@I_PKId and LabelType ='AV'

	return 0


END

