

-- =============================================
-- Author:		<administrator>
-- Create date: <06 29 2009  5:31PM>
-- Description:	为MESTxnObject创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MESTxnObjectMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			SELECT     dbo.MESTxnObject.MESTxnObjectName, dbo.MESTxnObject.MESTxnObjectDesc, dbo.MESTxnObject.IsActivity, dbo.MESTxnObject.IsDefaultMESTxn,
						dbo.MESTxnObject.IsStaticRun,dbo.MESTxnObject.IsRunObjectScript,dbo.MESTxnObject.AccessCode,
								  dbo.MESTxnObject.MESTxnObjectType, dbo.MESTxnObject.IsUserUI,dbo.MESTxnObject.BackgroundPicture,dbo.MESTxnObject.MessageBoxLine,
								  dbo.SysParameter.ParameterDescription AS MESTxnObjectTypeDesc,
								  dbo.MESTxnObject.AutoRefreshSec,dbo.MESTxnObject.ScriptImportDll, 
								  dbo.MESTxnObject.ColumnCount, dbo.MESTxnObject.FieldWidth, dbo.MESTxnObject.FieldSpace, 
								  dbo.MESTxnObject.IsThirdDllUsage,dbo.MESTxnObject.ThirdDllFileName,
								  dbo.MESTxnObject.DTxnSubmitParameter,
								  dbo.MESTxnObject.DTxnSubmitTxn,
								  dbo.SysText.Text1, 
								  dbo.SysText.Text2, dbo.SysText.Text3, dbo.SysText.Text4, dbo.SysText.Text5, dbo.SysText.Text6, dbo.SysText.Text7, dbo.SysText.Text8 								  
			FROM         dbo.MESTxnObject LEFT OUTER JOIN
								  dbo.SysParameter ON dbo.MESTxnObject.MESTxnObjectType = dbo.SysParameter.ParameterValue LEFT OUTER JOIN
								  dbo.SysText ON dbo.MESTxnObject.MESTxnObjectName = dbo.SysText.TextModule
			WHERE     (dbo.SysParameter.ParameterName = '[MES Events]') AND MESTxnObjectId=@I_PKId
			return 0

END


