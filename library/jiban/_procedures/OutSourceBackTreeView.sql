
-- =============================================
-- Author:		<HUALEI02>
-- Create date: <06 18 2020  9:43PM>
-- Description:	为OutSourceBack创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[OutSourceBackTreeView]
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
			SELECT 
				OutSourceBackId,
				OutSourceBackName,
				OutSourceBackDescription,
				OutSourceBackType,
				OSB.FactoryId,
				FactoryName + ' ' +	FactoryDescription AS FactoryName ,
				OSB.VendorID,
				VendorName +' '+ VendorDescription AS VendorName,
				OSB.WorkcenterId,
				WorkcenterDescription AS BackWorkcenterName,
				OutSourceBackStatus,
				OSB.ApproveUser,
				ApproveDate,
				OSB.Operator,
				OSB.CreateDate,
				ProveNumber,
				ProveYear
			FROM        OutSourceBack OSB
			INNER JOIN   Factory on Factory.FactoryId = OSB.FactoryId
			inner join  Division on Division.DivisionId = OSB.DivisionId
			INNER JOIN  Vendor ON OSB.VendorID = Vendor.VendorId
			INNER JOIN Workcenter on Workcenter.WorkcenterId = OSB.WorkcenterId
			LEFT JOIN( SELECT BillStates.BillStatesId,BillStates.BillStates,BillStates.BillStatesDescription FROM Bill
				 INNER JOIN BillStates ON Bill.BillId = BillStates.BillId
				WHERE Bill.BillName = N'OutSourceBack')   AS BillState ON OSB.OutSourceBackStatus = BillState.BillStates
			where OutSourceBackId=@I_PKId 
			ORDER BY OSB.CreateDate DESC

			return 0
	end

			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			--if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			--begin
			--	set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
			--	SELECT   COUNT(*) AS CountId
			--			FROM      OutSourceBack INNER JOIN
			--			WorkflowStep ON OutSourceBack.WorkflowStepId = WorkflowStep.WorkflowStepId INNER JOIN
			--			Spec_User ON WorkflowStep.SpecificationId = Spec_User.SpecificationId
			--			WHERE     Spec_User.UserId = @I_OrBitUserId and OutSourceBack.WorkflowStepId =@I_Parameter 
			--	return 0
			--end
			
			--if ltrim(@I_Parameter)<>''
			--begin
			--	SELECT  * 
			--			FROM         OutSourceBack INNER JOIN
			--			  WorkflowStep ON OutSourceBack.WorkflowStepId = WorkflowStep.WorkflowStepId INNER JOIN
			--			  Spec_User ON WorkflowStep.SpecificationId = Spec_User.SpecificationId
			--			WHERE     Spec_User.UserId = @I_OrBitUserId and OutSourceBack.WorkflowStepId =@I_Parameter			
			--	return 0
			--end 
			
			--向前台返回所有的数据时执行
			SELECT 
				OutSourceBackId,
				OutSourceBackName,
				OutSourceBackDescription,
				OutSourceBackType,
				OSB.FactoryId,
				FactoryName + ' ' +	FactoryDescription AS FactoryName ,
				OSB.VendorID,
				VendorName +' '+ VendorDescription AS VendorName,
				dbo.ProductAllot.ProductAllotName,
				OSB.WorkcenterId,
				WorkcenterDescription AS BackWorkcenterName,
				OutSourceBackStatus + BillState.BillStatesDescription AS ProductBackStatus,
				--OSB.ApproveUser,
				--OSB.ApproveDate,
				OSB.Operator,
				OSB.CreateDate
				--ProveNumber,
				--ProveYear
			FROM        OutSourceBack(NOLOCK) OSB
			INNER JOIN   Factory on Factory.FactoryId = OSB.FactoryId
			inner join  Division on Division.DivisionId = OSB.DivisionId
			INNER JOIN  Vendor ON OSB.VendorID = Vendor.VendorId
			INNER JOIN Workcenter on Workcenter.WorkcenterId = OSB.WorkcenterId
			LEFT JOIN dbo.ProductAllot ON OSB.ProductAllotId = dbo.ProductAllot.ProductAllotId
			LEFT JOIN( SELECT BillStates.BillStatesId,BillStates.BillStates,BillStates.BillStatesDescription FROM Bill
				 INNER JOIN BillStates ON Bill.BillId = BillStates.BillId
				WHERE Bill.BillName = N'OutSourceBack')   AS BillState ON OSB.OutSourceBackStatus = BillState.BillStates
			where OSB.FactoryId=@FactoryId and OSB.DivisionId=@DivisionId
			ORDER BY OSB.CreateDate DESC

			return 0
END