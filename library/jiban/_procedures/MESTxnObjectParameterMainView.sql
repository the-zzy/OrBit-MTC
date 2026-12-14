
-- =============================================
-- Author:		<administrator>
-- Create date: <07  1 2009  9:49PM>
-- Description:	为MESTxnObjectParameter创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MESTxnObjectParameterMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			SELECT     dbo.MESTxnObjectParameter.ParameterSequence, dbo.MESTxnObjectParameter.TxnParameterName, dbo.MESTxnObjectParameter.DataType, dbo.MESTxnObjectParameter.DefaultValue,
								  dbo.MESTxnObjectParameter.ControlLine, dbo.MESTxnObjectParameter.IsPicture,dbo.MESTxnObjectParameter.IsValueListUsage, dbo.MESTxnObjectParameter.IsGrid,dbo.MESTxnObjectParameter.ValueList, 
								  dbo.MESTxnObjectParameter.DefaultChart,dbo.MESTxnObjectParameter.AccessCode, dbo.MESTxnObjectParameter.IsSplitLine,dbo.MESTxnObjectParameter.IsReadOnly, dbo.MESTxnObjectParameter.IsHidden, 
								  dbo.MESTxnObjectParameter.HiddenCondition, dbo.MESTxnObjectParameter.IsOpenFile,dbo.MESTxnObjectParameter.IsShowTime, 
								  dbo.MESTxnObjectParameter.IsSaveValueToLocal, dbo.MESTxnObjectParameter.IsMustInput, dbo.MESTxnObjectParameter.IsMustBeUpper, 
								  dbo.MESTxnObjectParameter.IsValidation, dbo.MESTxnObjectParameter.MustValueMoreThan, dbo.MESTxnObjectParameter.MustValueLessThan, 
								  dbo.MESTxnObjectParameter.MustLengthMoreThan, dbo.MESTxnObjectParameter.MustLengthLessThan, 
								  dbo.MESTxnObjectParameter.MustIncludedChar, dbo.MESTxnObjectParameter.RegularExpression,dbo.MESTxnObjectParameter.AccessCode, dbo.MESTxnObjectParameter.LinkToValueListParameter,dbo.SysText.Text1, dbo.SysText.Text2, 
								  dbo.SysText.Text3, dbo.SysText.Text4, dbo.SysText.Text5, dbo.SysText.Text6, dbo.SysText.Text7, dbo.SysText.Text8
			FROM         dbo.MESTxnObjectParameter LEFT OUTER JOIN
								  dbo.SysText ON dbo.MESTxnObjectParameter.TxnParameterName = dbo.SysText.TextModule
			where MESTxnObjectParameterId=@I_PKId
			return 0

END



