
-- =============================================
-- Author:		<Gavin>
-- Create date: <03  2 2012 10:18AM>
-- Description:	为PickingList创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[PickingListSTDTreeView]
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
			
			SELECT     dbo.PickingList.PickingListId, dbo.PickingList.PickingListName, StatusTable.BillStates as PickingListStates, dbo.PickingList.CreateDate, 
			dbo.PickingList.PickingListDescription, dbo.PickingList.WorkcenterId, dbo.PickingList.PickingListType,  
			dbo.PickingList.IssueDateRequired, dbo.PickingList.CreateUserId
			FROM         dbo.PickingList left outer join(SELECT     BillStates as BillStatesId,  BillStates.BillStates+' '+BillStates.BillStatesDescription as BillStates
			FROM         Bill INNER JOIN
			BillStates ON Bill.BillId = BillStates.BillId
			where Bill.BillName = 'PickingList') as StatusTable on  PickingList.PickingListStates =  StatusTable.BillStatesId
			where PickingListId=@I_PKId and PickingListType='00'
			order by dbo.PickingList.PickingListName
			return 0
	end
	
	
			--SELECT     dbo.PickingList.PickingListId, dbo.PickingList.PickingListName, StatusTable.BillStates as PickingListStates, dbo.PickingList.CreateDate, 
			--dbo.PickingList.PickingListDescription, dbo.PickingList.WorkcenterId, dbo.PickingList.PickingListType,  
			--dbo.PickingList.IssueDateRequired, dbo.PickingList.CreateUserId
			--FROM         dbo.PickingList left outer join(SELECT     BillStates as BillStatesId,  BillStates.BillStates+' '+BillStates.BillStatesDescription as BillStates
			--FROM         Bill INNER JOIN
			--BillStates ON Bill.BillId = BillStates.BillId
			--where Bill.BillName = 'PickingList') as StatusTable on  PickingList.PickingListStates =  StatusTable.BillStatesId
   --         where PickingListType='00'
			--order by dbo.PickingList.PickingListName

			
			SELECT     dbo.PickingList.PickingListId, dbo.PickingList.PickingListName,  dbo.PickingList.CreateDate, 
			dbo.PickingList.PickingListDescription, dbo.PickingList.WorkcenterId, dbo.PickingList.PickingListType,  
			dbo.PickingList.IssueDateRequired, dbo.PickingList.CreateUserId
			FROM   dbo.PickingList  
			   inner join sysuser on (sysuser.DivisionId = dbo.PickingList.Divisionid )--and sysuser.UserId = @I_OrBitUserId)
			    where PickingList.CreateDate >= GETDATE() - 90 ---and PickingList.Divisionid = DIV10000000T
			order by dbo.PickingList.CreateDate desc

			return 0
END