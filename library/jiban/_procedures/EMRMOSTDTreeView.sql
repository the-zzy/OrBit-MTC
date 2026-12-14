
-- =============================================
-- Author:		<Billy>
-- Create date: <2018.03.29>
-- Description:	为EMR MO创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[EMRMOSTDTreeView]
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

	if @I_PKId<>''
	begin
		SELECT       
			MOId, 
			[dbo].[RemoveZero](MOName) as MOName, 
			MOTypeId,
			MOType.UserCodeDescription as MOType,
			[dbo].[RemoveZero](ProductRoot.ProductName) as ProductName,
			SoName
		FROM        MO 
		left join Product on Product.ProductId=MO.ProductId
		left join ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId
		left join UserCode MOType on MOType.UserCodeId=MO.MOTypeId and MOType.ParentUserCodeId='URC1000000DR'
		left join Factory on Factory.FactoryId=MO.FactoryId
		left outer join (SELECT     dbo.BillStates.BillStates, dbo.BillStates.BillStatesDescription
			FROM         dbo.Bill LEFT OUTER JOIN
                      dbo.BillStates ON dbo.Bill.BillId = dbo.BillStates.BillId
			WHERE     (dbo.Bill.BillName = N'MO')) as MOStatusTable on MO.MOStatus = MOStatusTable.BillStates 
		where MOId=@I_PKId

		return 0
	end
	
	SELECT       
		MOId, 
		[dbo].[RemoveZero](MOName) as MOName,
		MOTypeId,
		MOType.UserCodeDescription as MOType,
		[dbo].[RemoveZero](ProductRoot.ProductName) as ProductName,
		SoName
	FROM        MO 
	left join Product on Product.ProductId=MO.ProductId
	left join ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId
	left join UserCode MOType on MOType.UserCodeId=MO.MOTypeId and MOType.ParentUserCodeId='URC1000000DR'
	left outer join (SELECT     dbo.BillStates.BillStates, dbo.BillStates.BillStatesDescription
		FROM         dbo.Bill LEFT OUTER JOIN
                    dbo.BillStates ON dbo.Bill.BillId = dbo.BillStates.BillId
		WHERE     (dbo.Bill.BillName = N'MO')) as MOStatusTable on MO.MOStatus = MOStatusTable.BillStates 
	inner join SysUser_Factory on SysUser_Factory.FactoryId=MO.FactoryId
	where MOType.UserCodeName in ('Z108','Z109') and SysUser_Factory.UserId=@I_OrBitUserId
	and   LEFT(ProductRoot.ProductName,10)<>'9999999999'
	order by MO.SOName desc

	return 0
END