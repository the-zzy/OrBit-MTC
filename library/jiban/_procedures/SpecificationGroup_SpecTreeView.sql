








-- =============================================
-- Author:		<OBit Team >
-- Create date: <2008.8.8>
-- Description:	<获取SpecificationGroup_Spec导航树>
-- Rev: 10.00
-- =============================================
CREATE PROCEDURE [dbo].[SpecificationGroup_SpecTreeView]
@I_PlugInCommand varchar(5)='',			--插件命令
@I_OrBitUserId char(12)='',				--用户ID
@I_OrBitUserName nvarchar(100)='',		--用户名
@I_ResourceId	char(12)='',			--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',		--资源名
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_PKId char(12)='',					--主键
@I_ParentPKId char(12)='',				--用于过滤的上级主键
@I_Parameter nvarchar(100)=''			--插件参数
--以上8个变量为服务固定参数，必须在每一个TreeView过程中进行定义。
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
    if @I_ParentPKId<>''
	begin
		SELECT     TOP (100) PERCENT dbo.SpecificationGroup_Spec.SpecificationGroup_SpecId, 
							  dbo.SpecificationRoot.SpecificationName + ' ' + dbo.Specification.SpecificationRevision AS SpecificationName, 
							  dbo.Specification.SpecificationDescription, dbo.SpecificationGroup_Spec.SpecificationSequence
		FROM         dbo.SpecificationGroup_Spec INNER JOIN
							  dbo.Specification ON dbo.SpecificationGroup_Spec.SpecificationId = dbo.Specification.SpecificationId INNER JOIN
							  dbo.SpecificationRoot ON dbo.Specification.SpecificationRootId = dbo.SpecificationRoot.SpecificationRootId
		WHERE     (dbo.SpecificationGroup_Spec.SpecificationGroupId = @I_ParentPKId)
		ORDER BY SpecificationSequence, dbo.Specification.SpecificationRevision
		return 0
	end

	if @I_PKId<>''
	begin
		SELECT     TOP (100) PERCENT dbo.SpecificationGroup_Spec.SpecificationGroup_SpecId, 
							  dbo.SpecificationRoot.SpecificationName + ' ' + dbo.Specification.SpecificationRevision AS SpecificationName, 
							  dbo.Specification.SpecificationDescription, dbo.SpecificationGroup_Spec.SpecificationSequence
		FROM         dbo.SpecificationGroup_Spec INNER JOIN
							  dbo.Specification ON dbo.SpecificationGroup_Spec.SpecificationId = dbo.Specification.SpecificationId INNER JOIN
							  dbo.SpecificationRoot ON dbo.Specification.SpecificationRootId = dbo.SpecificationRoot.SpecificationRootId
		WHERE     (dbo.SpecificationGroup_Spec.SpecificationGroup_SpecId = @I_PKId)
			
		return 0
	end

		return 0
END









