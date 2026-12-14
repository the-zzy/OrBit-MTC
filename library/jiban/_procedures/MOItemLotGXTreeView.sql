
-- =============================================
-- Author:		<administrator>
-- Create date: <09 17 2009  2:12PM>
-- Description:	为MOItemLot创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MOItemLotGXTreeView]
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
	DECLARE @maxlotsn NVARCHAR(80)=''
	DECLARE @minlotsn NVARCHAR(80)=''

	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView
	if @I_ParentPKId<>''
	BEGIN
 		SELECT	
				a.MOItemLotId,
				a.LotSN,
				a.LotQty,
			    a.StockStatus,a.MacNo,a.MacType
			FROM moitemlot  a WITH(NOLOCK)
			where a.DipFgLotid=@I_ParentPKId and a.DeleteFlag<>'X'
			order by LotSN	
			return 0
		return 0
	end

	if @I_PKId<>''
	begin
		SELECT	
			a.MOItemLotId,
			a.MOId,
			a.MOItemTaskId,
			a.MOItemId,
			a.LotId,
			a.LotSN,
			d.WorkflowName,
			c.SpecificationName,
			a.LotQty,
			a.PrintCount,
			CONVERT(CHAR,a.CreateDate,120)
		from MOItemLot a WITH(NOLOCK)
		 LEFT JOIN lot b WITH(NOLOCK) ON b.lotid = a.lotid
		 LEFT JOIN dbo.SpecificationRoot c ON c.DefaultSpecificationId= b.SpecificationId
		 LEFT JOIN dbo.WorkflowRoot d ON d.DefaultWorkflowId = b.WorkflowId
		where a.MOItemId=@I_PKId and a.DeleteFlag<>'X'
		order by LotSN	

		return 0
	end

	SELECT	
			a.MOItemLotId,
			a.MOId,
			a.MOItemTaskId,
			a.MOItemId,
			a.LotId,
			a.LotSN,
			d.WorkflowName,
			c.SpecificationName,
			a.LotQty,
			a.PrintCount,
			a.CreateDate
		from MOItemLot a WITH(NOLOCK)
		 LEFT JOIN lot b WITH(NOLOCK) ON b.lotid = a.lotid
		 LEFT JOIN dbo.SpecificationRoot c ON c.DefaultSpecificationId= b.SpecificationId
		 LEFT JOIN dbo.WorkflowRoot d ON d.DefaultWorkflowId = b.WorkflowId
		where   a.DeleteFlag<>'X'
		order by LotSN	

	return 0
END
