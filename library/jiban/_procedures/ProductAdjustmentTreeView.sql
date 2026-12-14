
-- =============================================
-- Author:		<HUALEI01>
-- Create date: <06  4 2020 11:20AM>
-- Description:	为ProductAdjustment创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductAdjustmentTreeView]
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

	--获取登陆用户的工厂和部门
	declare @FactoryId char(12),@DivisionId char(12)
	Select @FactoryId=FactoryId,@DivisionId=DivisionId from SysUser  where UserId=@I_OrBitUserId

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
		    SELECT  ProductAdjustment.ProductAdjustmentId,ProductAdjustment.ProductAjustBillNO,
			ProductAdjustment.OANumber,
			StatusTable.BillStates as ProductAjustBillStatus,ProductAdjustment.CreateDate
			FROM        ProductAdjustment
			left outer join(SELECT     BillStates as BillStatesId,  BillStates.BillStates+' '+BillStates.BillStatesDescription as BillStates
			FROM         Bill INNER JOIN
			BillStates ON Bill.BillId = BillStates.BillId
			where Bill.BillName = 'ProductAdjustment') as StatusTable on ProductAdjustment.ProductAjustBillStatus=  StatusTable.BillStatesId
			where ProductAdjustment.ProductAdjustmentId=@I_PKId 
			order by ProductAdjustment.ProductAjustBillNO
			 
			return 0
	end
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			--if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			--begin
			--	set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
			--	SELECT   COUNT(*) AS CountId
			--			FROM      dbo.ProductAdjustment INNER JOIN
			--			dbo.WorkflowStep ON dbo.ProductAdjustment.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.ProductAdjustment.WorkflowStepId =@I_Parameter 
			--	return 0
			--end
			
			--if ltrim(@I_Parameter)<>''
			--begin
			--	SELECT  * 
			--			FROM         dbo.ProductAdjustment INNER JOIN
			--			  dbo.WorkflowStep ON dbo.ProductAdjustment.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			  dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.ProductAdjustment.WorkflowStepId =@I_Parameter			
			--	return 0
			--end 
			
			--向前台返回所有的数据时执行
			SELECT  ProductAdjustment.ProductAdjustmentId,ProductAdjustment.ProductAjustBillNO,
			ProductAdjustment.OANumber,
			Factory.FactoryName,
			ProductAdjustment.CreateDate,
			StatusTable.BillStates as ProductAjustBillStatus,
			Division.DivisionName			
			FROM        ProductAdjustment
			inner join Factory on Factory.FactoryId = ProductAdjustment.FactoryId
			left join Division on Division.DivisionId=ProductAdjustment.DivisionId
			left outer join(SELECT     BillStates as BillStatesId,  BillStates.BillStates+' '+BillStates.BillStatesDescription as BillStates
			FROM         Bill INNER JOIN
			BillStates ON Bill.BillId = BillStates.BillId
			where Bill.BillName = 'ProductAdjustment') as StatusTable on ProductAdjustment.ProductAjustBillStatus=StatusTable.BillStatesId
			--where ProductAdjustment.FactoryId=@FactoryId --and ProductAdjustment.DivisionId=@DivisionId
			order by ProductAdjustment.ProductAjustBillNO

			return 0
END




