-- =============================================
-- Author:<Orbit Team Andraw>
-- Create date: <2016.08.12>
-- Description:	删除TVLabel表的数据
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[LabelTVTreeView]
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
	DECLARE @Divisionid VARCHAR(12)=''
	SELECT @Divisionid = DivisionId FROM dbo.SysUser WHERE UserName = @I_OrBitUserName

	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView

	                     
	if @I_PKId<>''
	begin
		SELECT 
			Label.LabelId,
			Label.LabelName,
			Label.IsActivity
		FROM        Label
		
		where LabelId=@I_PKId  and  LabelType='TV'
		
		return 0
	END
    IF @I_OrBitUserName IN('YF1002','Liaodm','1001942','1001714','YF1004','1001570')
	BEGIN
      SELECT 
			a.LabelId,
			a.LabelName,
			a.IsActivity
		FROM    Label a 
		INNER JOIN dbo.SysUser b ON b.UserId = a.CreateUserId
		
		where   LabelType='TV'
		return 0

	end
	SELECT 
			a.LabelId,
			a.LabelName,
			a.IsActivity
		FROM    Label a 
		INNER JOIN dbo.SysUser b ON b.UserId = a.CreateUserId		
		where    LabelType='TV' AND b.DivisionId = @Divisionid
		return 0

		return 0

END





