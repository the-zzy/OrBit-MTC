 
-- =============================================
-- Author:		<administrator>
-- Create date: <05 11 2010 10:51AM>
-- Description:	为EquipmentRepairOrder创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[EquipmentRepairOrder1TreeView]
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
	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
			SELECT   EquipmentRepairOrder.EquipmentRepairOrderId, EquipmentRepairOrder.RepairOrderName, 
                EquipmentRepairOrder.RegistrationDate, EquipmentRepairOrder.CreateUser, Equipment.EquipmentNumber, 
                Equipment.FixedAssetNumber, EquipmentRepairOrder.FailureDescription, 
                IIF(EquipmentRepairOrder.Acceptance='1','已受理','未受理') AS Acceptance
FROM      EquipmentRepairOrder LEFT OUTER JOIN
                Equipment ON EquipmentRepairOrder.EquipmentId = Equipment.EquipmentId
			where EquipmentRepairOrderId=@I_PKId  
			return 0
	end
	 if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			BEGIN
			SELECT   COUNT(*) AS CountId
						FROM      dbo.EquipmentRepairOrder INNER JOIN
						dbo.WorkflowStep ON dbo.EquipmentRepairOrder.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
						dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
						WHERE     dbo.Spec_User.UserId = @I_OrBitUserId AND EquipmentRepairOrder.WorkflowStepId=@I_Parameter
						RETURN 0 
			end

 if ltrim(@I_Parameter)<>''
			BEGIN
			SELECT   EquipmentRepairOrder.EquipmentRepairOrderId, EquipmentRepairOrder.RepairOrderName, 
                EquipmentRepairOrder.RegistrationDate, EquipmentRepairOrder.CreateUser, Equipment.EquipmentNumber, 
                Equipment.FixedAssetNumber, EquipmentRepairOrder.FailureDescription, 
                IIF(EquipmentRepairOrder.Acceptance='1','已受理','未受理') AS Acceptance
FROM      EquipmentRepairOrder INNER JOIN
                WorkflowStep ON EquipmentRepairOrder.workflowstepid = WorkflowStep.WorkflowStepId INNER JOIN
                Spec_User ON WorkflowStep.SpecificationId = Spec_User.SpecificationId LEFT OUTER JOIN
                Equipment ON EquipmentRepairOrder.EquipmentId = Equipment.EquipmentId
						WHERE     dbo.Spec_User.UserId = @I_OrBitUserId AND EquipmentRepairOrder.WorkflowStepId=@I_Parameter
			return 0
			end
			 
			
END
