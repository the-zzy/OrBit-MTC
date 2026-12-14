
-- =============================================
-- Author:		<terry>
-- Create date: <02 13 2012  5:14PM>
-- Description:	为PostTestDataParameter创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[PostTestDataParameterMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			--SELECT     
   --             PostTestDataId,
   --             ParameterSequence,
   --             PostParameterName,
   --             DataType,
   --             ParameterLen,
   --             PostParameterDescription 
			--FROM        PostTestDataParameter
			SELECT     PostTestDataParameter.PostTestDataId, PostTestDataParameter.ParameterSequence, PostTestDataParameter.PostParameterName, 
			PostTestDataParameter.IsDatabaseField, PostTestDataParameter.IsInterfaceField, PostTestDataParameter.DataType, PostTestDataParameter.ParameterLen, 
			PostTestDataParameter.PostParameterDescription, SysText.Text1, SysText.Text2, SysText.Text3, SysText.Text4, SysText.Text5, SysText.Text6, SysText.Text7, 
			SysText.Text8, PostTestDataParameter.RefValueA, PostTestDataParameter.RefValueB, PostTestDataParameter.UserDefineData
			FROM         PostTestDataParameter LEFT OUTER JOIN
			SysText ON PostTestDataParameter.PostParameterName = SysText.TextModule
			where PostTestDataParameterId=@I_PKId
			return 0

END