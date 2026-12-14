
-- =============================================
-- Author:		<1002873>
-- Create date: <01  4 2024 11:02AM>
-- Description:	为EquipmentRepair创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[EquipmentRepairTreeView]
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
			SELECT EquipmentRepairId, LotSN, ProductType, 
				CASE WHEN Status = 10 THEN '已报修'
					 WHEN Status = 20 THEN '维修中'
					 WHEN Status = 30 THEN '维修完成' ELSE '' END AS Status, 
				FaultDesc, b.PersonName AS SenderOperator, SenderDate, 
				c.PersonName AS ReceiveOperator, ReceiveDate, d.PersonName AS RepairOperator, RepairDate, FaultType, Remark,
				CASE WHEN Status = 20 THEN '[RowColor:YA]'
					 WHEN Status = 30 THEN '[RowColor:YD]'
					 ELSE '' END AS ColorControlId
			FROM EquipmentRepair a
			LEFT JOIN PersonInfo b WITH (NOLOCK) ON a.SenderOperator = b.PersonNumber
			LEFT JOIN PersonInfo c WITH (NOLOCK) ON a.ReceiveOperator = c.PersonNumber
			LEFT JOIN PersonInfo d WITH (NOLOCK) ON a.RepairOperator = d.PersonNumber
			WHERE a.IsCancel = 0
			AND a.EquipmentRepairId=@I_PKId 
			ORDER BY a.CreateDate DESC;
			
			RETURN 0;
	end
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			--if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			--begin
			--	set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
			--	SELECT   COUNT(*) AS CountId
			--			FROM      dbo.EquipmentRepair INNER JOIN
			--			dbo.WorkflowStep ON dbo.EquipmentRepair.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.EquipmentRepair.WorkflowStepId =@I_Parameter 
			--	return 0
			--end
			
			--if ltrim(@I_Parameter)<>''
			--begin
			--	SELECT  * 
			--			FROM         dbo.EquipmentRepair INNER JOIN
			--			  dbo.WorkflowStep ON dbo.EquipmentRepair.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			  dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.EquipmentRepair.WorkflowStepId =@I_Parameter			
			--	return 0
			--end 
			
			--向前台返回所有的数据时执行
			SELECT EquipmentRepairId, LotSN, ProductType, 
				CASE WHEN Status = 10 THEN '已报修'
					 WHEN Status = 20 THEN '维修中'
					 WHEN Status = 30 THEN '维修完成' ELSE '' END AS Status, 
				FaultDesc, b.PersonName AS SenderOperator, SenderDate, 
				c.PersonName AS ReceiveOperator, ReceiveDate, d.PersonName AS RepairOperator, RepairDate, FaultType, Remark,
				CASE WHEN Status = 20 THEN '[RowColor:YA]'
					 WHEN Status = 30 THEN '[RowColor:YD]'
					 ELSE '' END AS ColorControlId
			FROM EquipmentRepair a
			LEFT JOIN PersonInfo b WITH (NOLOCK) ON a.SenderOperator = b.PersonNumber
			LEFT JOIN PersonInfo c WITH (NOLOCK) ON a.ReceiveOperator = c.PersonNumber
			LEFT JOIN PersonInfo d WITH (NOLOCK) ON a.RepairOperator = d.PersonNumber
			WHERE a.IsCancel = 0
			ORDER BY a.CreateDate DESC;
			
			RETURN 0;
END