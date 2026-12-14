



-- =============================================
-- Author:		<OBit Team >
-- Create date: <2008.8.8>
-- Description:	<获取SpecificationRoot导航树>
-- Rev: 10.00
-- =============================================
CREATE PROCEDURE [dbo].[SpecificationRootTreeView] 
@I_PlugInCommand varchar(5)='',			--插件命令
@I_OrBitUserId char(12)='',				--用户ID
@I_OrBitUserName nvarchar(100)='',		--用户名
@I_ResourceId	char(12)='',			--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',		--资源名
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_PKId char(12)='',					--主键
@I_ParentPKId char(12)='',				--用于过滤的上级主键
@I_Parameter nvarchar(100)=''			--插件参数
--以上变量为服务固定参数，必须在每一个TreeView过程中进行定义。>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	if @I_PKId<>''
	begin
			SELECT     TOP (100) PERCENT DefaultSpecificationId AS SpecificationId,SpecificationRootId, SpecificationName
			FROM         dbo.SpecificationRoot
			WHERE     (DefaultSpecificationId = @I_PKId)
			ORDER BY SpecificationName

			return 0
	end
			--清理孤儿数据
			if exists(select top 1 SpecificationId from Specification where 
					SpecificationRootId not in (select SpecificationRootId from SpecificationRoot))
			begin
				begin tran
					delete from Specification where 
					SpecificationRootId not in (select SpecificationRootId from SpecificationRoot)
				commit tran
			end
		
			if @I_PlugInCommand='MSPEC'
			begin
				SELECT   DISTINCT   dbo.SpecificationRoot.DefaultSpecificationId AS SpecificationId, dbo.SpecificationRoot.SpecificationRootId, dbo.SpecificationRoot.SpecificationName
							FROM         dbo.SpecificationRoot INNER JOIN
							dbo.Specification ON dbo.SpecificationRoot.SpecificationRootId = dbo.Specification.SpecificationRootId
							WHERE     (dbo.Specification.IsMetadataFlowStep = 1)
							ORDER BY SpecificationName
			end
			else
			begin
				SELECT   DISTINCT    dbo.SpecificationRoot.DefaultSpecificationId AS SpecificationId, dbo.SpecificationRoot.SpecificationRootId, dbo.SpecificationRoot.SpecificationName
							FROM         dbo.SpecificationRoot INNER JOIN
							dbo.Specification ON dbo.SpecificationRoot.SpecificationRootId = dbo.Specification.SpecificationRootId
							WHERE     (dbo.Specification.IsMetadataFlowStep is null or dbo.Specification.IsMetadataFlowStep =0)
							ORDER BY SpecificationName
			
			end
			return 0

END




