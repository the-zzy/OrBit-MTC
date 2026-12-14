-- =============================================
-- Author:		<HUALEI01>
-- Create date: <06  4 2020  1:45PM>
-- Description:	为ProductAdjustmentItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductAdjustmentItemTreeView]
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


	SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
		select
			PA.ProductAdjustmentItemId,
			PA.ProductAdjustmentId,
			PR.ProductName as BeProductName,
			PD.ProductDescription as BeProductDescription,
			UOM1.UOMName as BeUOMName,
			WK.WorkcenterName as BeWareHouseName,
			PA.TransferQty,
			PA.IssueTransferQty,
			PA.IssueIQCCheckQty,
			PA.IssuePutWayQty,
			PA.IsIQCOK,
			PR1.ProductName as AFProductName,
			PD1.ProductDescription as AFProductDescription,
			UOM2.UOMName as AFUOMName,
			WK1.WorkcenterName as AFWareHouseName,
			PA.IsOK ,
			PA.BillNumber ,
			PA.ProveNumber ,
			PA.ProveYear ,
			PA.UpLoadDate ,
			PA.IsCompete 
		from ProductAdjustmentItem PA
		inner join Product PD on PA.BeProductId=PD.ProductId
		inner join ProductRoot PR on PD.ProductId=PR.DefaultProductId
		left join UOM UOM1 ON PA.BeUOMId=UOM1.UOMId
		inner join Product PD1 on PA.AFProductId=PD1.ProductId
		inner join ProductRoot PR1 on PD1.ProductId=PR1.DefaultProductId
		left join UOM UOM2 ON PA.AFUOMId=UOM2.UOMId
		left join Workcenter WK on PA.BEWareHouseId=WK.WorkcenterId
		left join Workcenter WK1 on PA.AFWareHouseId=WK1.WorkcenterId
		where PA.ProductAdjustmentItemId=@I_PKId 
	    return 0
	end

	if @I_ParentPKId<>''
	begin
	    select
			PA.ProductAdjustmentItemId,
			PA.ProductAdjustmentId,
			PR.ProductName as BeProductName,
			PD.ProductDescription as BeProductDescription,
			UOM1.UOMName as BeUOMName,
			WK.WorkcenterName as BeWareHouseName,
			PA.TransferQty,
			PA.IssueTransferQty,
			PA.IssueIQCCheckQty,
			PA.IssuePutWayQty,
			PA.IsIQCOK,
			PR1.ProductName as AFProductName,
			PD1.ProductDescription as AFProductDescription,
			UOM2.UOMName as AFUOMName,
			WK1.WorkcenterName as AFWareHouseName,
			PA.IsOK ,
			PA.BillNumber ,
			PA.ProveNumber ,
			PA.ProveYear ,
			PA.UpLoadDate ,
			PA.IsCompete 
		from ProductAdjustmentItem PA
		inner join Product PD on PA.BeProductId=PD.ProductId
		inner join ProductRoot PR on PD.ProductId=PR.DefaultProductId
		left join UOM UOM1 ON PA.BeUOMId=UOM1.UOMId
		inner join Product PD1 on PA.AFProductId=PD1.ProductId
		inner join ProductRoot PR1 on PD1.ProductId=PR1.DefaultProductId
		left join UOM UOM2 ON PA.AFUOMId=UOM2.UOMId
		left join Workcenter WK on PA.BEWareHouseId=WK.WorkcenterId
		left join Workcenter WK1 on PA.AFWareHouseId=WK1.WorkcenterId
	    where PA.ProductAdjustmentId=@I_ParentPKId
	    return 0
	end
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			--if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			--begin
			--	set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
			--	SELECT   COUNT(*) AS CountId
			--			FROM      dbo.ProductAdjustmentItem INNER JOIN
			--			dbo.WorkflowStep ON dbo.ProductAdjustmentItem.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.ProductAdjustmentItem.WorkflowStepId =@I_Parameter 
			--	return 0
			--end
			
			--if ltrim(@I_Parameter)<>''
			--begin
			--	SELECT  * 
			--			FROM         dbo.ProductAdjustmentItem INNER JOIN
			--			  dbo.WorkflowStep ON dbo.ProductAdjustmentItem.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			  dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.ProductAdjustmentItem.WorkflowStepId =@I_Parameter			
			--	return 0
			--end 
			
			--向前台返回所有的数据时执行
		 select
			PA.ProductAdjustmentItemId,
			PA.ProductAdjustmentId,
			PR.ProductName as BeProductName,
			PD.ProductDescription as BeProductDescription,
			UOM1.UOMName as BeUOMName,
			WK.WorkcenterName as BeWareHouseName,
			PA.TransferQty,
			PA.IssueTransferQty,
			PA.IssueIQCCheckQty,
			PA.IssuePutWayQty,
			PA.IsIQCOK,
			PR1.ProductName as AFProductName,
			PD1.ProductDescription as AFProductDescription,
			UOM2.UOMName as AFUOMName,
			WK1.WorkcenterName as AFWareHouseName,
			PA.IsOk,
			PA.ProveNumber,
			PA.CreateDate 
		from ProductAdjustmentItem PA
		inner join Product PD on PA.BeProductId=PD.ProductId
		inner join ProductRoot PR on PD.ProductId=PR.DefaultProductId
		left join UOM UOM1 ON PA.BeUOMId=UOM1.UOMId
		inner join Product PD1 on PA.AFProductId=PD1.ProductId
		inner join ProductRoot PR1 on PD1.ProductId=PR1.DefaultProductId
		left join UOM UOM2 ON PA.AFUOMId=UOM2.UOMId
		left join Workcenter WK on PA.BEWareHouseId=WK.WorkcenterId
		left join Workcenter WK1 on PA.AFWareHouseId=WK1.WorkcenterId
		return 0
END

