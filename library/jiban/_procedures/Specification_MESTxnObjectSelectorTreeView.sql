
-- =============================================
-- Author:		<henry>
-- Create date: <01 29 2010  2:57PM>
-- Description:	为Specification_MESTxnObjectSelector创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[Specification_MESTxnObjectSelectorTreeView]
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKId char(12) ='',				--主键
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)=''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView

	if @I_ParentPKId<>''
	begin
			SELECT     dbo.Specification_MESTxnObjectSelector.Specification_MESTxnObjectSelectorId, dbo.Specification_MESTxnObjectSelector.Specification_MESTxnObjectId, 
								  dbo.Specification_MESTxnObjectSelector.LinkCondition, 
								  '[' + dbo.MESTxnObjectParameter.DataType + ']' + dbo.MESTxnObject.MESTxnObjectName + '.' + dbo.MESTxnObjectParameter.TxnParameterName AS TxnParameterName,
								   dbo.Specification_MESTxnObjectSelector.CompareMethod, dbo.Specification_MESTxnObjectSelector.CompareValue
			FROM         dbo.Specification_MESTxnObjectSelector INNER JOIN
								  dbo.MESTxnObjectParameter ON 
								  dbo.Specification_MESTxnObjectSelector.MESTxnObjectParameterId = dbo.MESTxnObjectParameter.MESTxnObjectParameterId INNER JOIN
								  dbo.MESTxnObject ON dbo.MESTxnObjectParameter.MESTxnObjectId = dbo.MESTxnObject.MESTxnObjectId
			Where Specification_MESTxnObjectId=@I_ParentPKId
			return 0
	end


	if @I_PKId<>''
	begin

			SELECT     dbo.Specification_MESTxnObjectSelector.Specification_MESTxnObjectSelectorId, dbo.Specification_MESTxnObjectSelector.Specification_MESTxnObjectId, 
								  dbo.Specification_MESTxnObjectSelector.LinkCondition, 
								  '[' + dbo.MESTxnObjectParameter.DataType + ']' + dbo.MESTxnObject.MESTxnObjectName + '.' + dbo.MESTxnObjectParameter.TxnParameterName AS TxnParameterName,
								   dbo.Specification_MESTxnObjectSelector.CompareMethod, dbo.Specification_MESTxnObjectSelector.CompareValue
			FROM         dbo.Specification_MESTxnObjectSelector INNER JOIN
								  dbo.MESTxnObjectParameter ON 
								  dbo.Specification_MESTxnObjectSelector.MESTxnObjectParameterId = dbo.MESTxnObjectParameter.MESTxnObjectParameterId INNER JOIN
								  dbo.MESTxnObject ON dbo.MESTxnObjectParameter.MESTxnObjectId = dbo.MESTxnObject.MESTxnObjectId
			where Specification_MESTxnObjectSelectorId=@I_PKId

			return 0
	end
			SELECT     dbo.Specification_MESTxnObjectSelector.Specification_MESTxnObjectSelectorId, dbo.Specification_MESTxnObjectSelector.Specification_MESTxnObjectId, 
								  dbo.Specification_MESTxnObjectSelector.LinkCondition, 
								  '[' + dbo.MESTxnObjectParameter.DataType + ']' + dbo.MESTxnObject.MESTxnObjectName + '.' + dbo.MESTxnObjectParameter.TxnParameterName AS TxnParameterName,
								   dbo.Specification_MESTxnObjectSelector.CompareMethod, dbo.Specification_MESTxnObjectSelector.CompareValue
			FROM         dbo.Specification_MESTxnObjectSelector INNER JOIN
								  dbo.MESTxnObjectParameter ON 
								  dbo.Specification_MESTxnObjectSelector.MESTxnObjectParameterId = dbo.MESTxnObjectParameter.MESTxnObjectParameterId INNER JOIN
								  dbo.MESTxnObject ON dbo.MESTxnObjectParameter.MESTxnObjectId = dbo.MESTxnObject.MESTxnObjectId
			return 0
END