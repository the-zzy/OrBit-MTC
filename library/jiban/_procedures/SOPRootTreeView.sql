



-- =============================================
-- Author:		<OBit Team >
-- Create date: <2008.8.8>
-- Description:	<获取SOPRoot导航树>
-- Rev: 10.00
-- =============================================
CREATE PROCEDURE [dbo].[SOPRootTreeView] 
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
			SELECT     TOP (100) PERCENT DefaultSOPId AS SOPId,SOPRootId, SOPName
			FROM         dbo.SOPRoot
			WHERE     (DefaultSOPId = @I_PKId)
			ORDER BY SOPName

			return 0
	end
			--清理孤儿数据
			if exists(select SOPId from SOP where SOPRootId not in (select SOPRootId from SOPRoot))
			begin
				begin tran
					delete from SOP where SOPRootId not in (select SOPRootId from SOPRoot)
				commit tran
			end

			SELECT     TOP (100) PERCENT DefaultSOPId AS SOPId,SOPRootId, SOPName
			FROM         dbo.SOPRoot
			ORDER BY SOPName

			return 0

END




