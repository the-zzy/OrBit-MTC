-- =============================================
-- Author:		<hualei01>
-- Create date: <08 13 2020  2:06PM>
-- Description:	为ProductIssue创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductIssueWTreeView]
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
	declare @UFactoryId char(12),@UDivisionId char(12)
	Select @UFactoryId=FactoryId,@UDivisionId=DivisionId from SysUser  where UserId=@I_OrBitUserId

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
		SELECT DISTINCT
			   ProductIssue.ProductIssueId ,
			   Factory.FactoryName ,
			   CONVERT (varchar(100), ProductIssue.CreateDate, 112) as BillsDate ,
			   BillsNumber ,
			   PA.ProductAllotName,
			   BPA.ProductAllotName as BackProductAllotName,
			   BillsDescription,
			   BillsType ,
			   Division.DivisionName ,			   
			   TW.WorkcenterName as ToWorkcenterName,
			   --TD.DivisionName as ToDivisionName,
			   TV.VendorName as ToVendorName ,
			   ProductIssue.CreateUser ,
			   ProductIssue.CreateDate ,
			   ProductIssue.ModifyUser ,
			   ProductIssue.ModifyDate ,
			   ProductIssue.ApproveUser ,
			   ProductIssue.ApproveDate
		FROM ProductIssue (nolock)
		INNER join Division(nolock) on Division.DivisionId = ProductIssue.DivisionId
		inner join Workcenter TW(nolock) on ProductIssue.ToWorkcenterId=TW.WorkcenterId
		--inner Join Division TD(nolock) on TW.Divisionid=TD.DivisionId
		inner Join Vendor TV(nolock) on TV.VendorId = TW.VendorId
		Left Join ProductAllot PA(nolock) on ProductIssue.ProductAllotId = PA.ProductAllotId
		Left Join ProductAllot BPA(nolock) on ProductIssue.BackProductAllotId=BPA.ProductAllotId
		LEFT JOIN dbo.Factory ON ProductIssue.FactoryId = dbo.Factory.FactoryId
		 inner JOIN ( SELECT BillStates.BillStatesId,BillStates.BillStates,BillStates.BillStatesDescription FROM Bill(nolock)
			inner  JOIN BillStates(nolock) ON Bill.BillId = BillStates.BillId
			WHERE Bill.BillName = N'ProductIssueW')   AS BillState ON ProductIssue.BillsStatus = BillState.BillStates
		where ProductIssueId=@I_PKId 
		ORDER BY dbo.ProductIssue.CreateDate DESC
			return 0
	end

	--向前台返回所有的数据时执行
	SELECT DISTINCT
		   ProductIssue.ProductIssueId ,
		   Factory.FactoryName ,
		   CONVERT (varchar(100), ProductIssue.CreateDate, 112) as BillsDate ,
		   BillsNumber ,
		   PA.ProductAllotName,
		   BPA.ProductAllotName as BackProductAllotName,
		   BillsDescription,
		   BillsType ,
		   Division.DivisionName ,
		   TW.WorkcenterName as ToWorkcenterName,
		   --TD.DivisionName as ToDivisionName,
		   TV.VendorName as ToVendorName ,
		   ProductIssue.BillsStatus + ' ' + BillState.BillStatesDescription AS MaterialIssuanceState,
		   ProductIssue.CreateUser ,
		   ProductIssue.CreateDate ,
		   ProductIssue.ModifyUser ,
		   ProductIssue.ModifyDate ,
		   ProductIssue.ApproveUser ,
		   ProductIssue.ApproveDate
	FROM ProductIssue (nolock)
	INNER join Division(nolock) on Division.DivisionId = ProductIssue.DivisionId
	inner join Workcenter TW(nolock) on ProductIssue.ToWorkcenterId=TW.WorkcenterId
	inner Join Vendor TV(nolock) on TV.VendorId = TW.VendorId
	Left Join ProductAllot PA(nolock) on ProductIssue.ProductAllotId = PA.ProductAllotId
	Left Join ProductAllot BPA(nolock) on ProductIssue.BackProductAllotId=BPA.ProductAllotId
	LEFT JOIN dbo.Factory ON ProductIssue.FactoryId = dbo.Factory.FactoryId
	--LEFT JOIN InterfaceProjectExeReocrd re ON ProductIssue.BillsNumber = re.BillNumber
	 inner JOIN ( SELECT BillStates.BillStatesId,BillStates.BillStates,BillStates.BillStatesDescription FROM Bill(nolock)
		inner  JOIN BillStates(nolock) ON Bill.BillId = BillStates.BillId
		WHERE Bill.BillName = N'ProductIssueW')   AS BillState ON ProductIssue.BillsStatus = BillState.BillStates
	where 
	--  ProductIssue.FactoryId=@UFactoryId
	ProductIssue.CreateDate > getdate()-365
	Order By 
		ProductIssue.CreateDate desc



	return 0
END



