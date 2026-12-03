


-- =============================================
-- Author:		<henry>
-- Create date: <08 25 2009 10:22PM>
-- Description:	为DataChainQuery创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[DataChainQueryMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			SELECT     dbo.DataChainQuery.DataChainQueryName, dbo.DataChainQuery.IsActivity,dbo.DataChainQuery.DataChainQueryDesc, dbo.DataChainQuery.QuerySQLString as O_SQL_QuerySQLString, 
								  dbo.DataChainQuery.SummarySQLString as O_SQL_SummarySQLString, dbo.DataChainQuery.QueryParameterName, dbo.DataChainQuery.QueryFieldName, 
								  dbo.DataChainQuery.LinkFieldName, dbo.DataChainQuery.IsCardView, dbo.DataChainQuery.IconId, dbo.DataChainQuery.AccessCode, 
								  dbo.DataChainQuery.ParentDataChainQueryId, dbo.SysText.Text1, dbo.SysText.Text2, dbo.SysText.Text3, dbo.SysText.Text4, dbo.SysText.Text5, 
								  dbo.SysText.Text6, dbo.SysText.Text7, dbo.SysText.Text8, DataChainQuery_1.DataChainQueryName AS ParentDataChainQueryName
			FROM         dbo.DataChainQuery LEFT OUTER JOIN
								  dbo.SysText ON dbo.DataChainQuery.QueryParameterName = dbo.SysText.TextModule LEFT OUTER JOIN
								  dbo.DataChainQuery AS DataChainQuery_1 ON dbo.DataChainQuery.ParentDataChainQueryId = DataChainQuery_1.DataChainQueryId	
			where dbo.DataChainQuery.DataChainQueryId=@I_PKId
			return 0

END

