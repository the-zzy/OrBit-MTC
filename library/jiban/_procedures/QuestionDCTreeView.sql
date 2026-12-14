
-- =============================================
-- Author:		<terry>
-- Create date: <08 10 2012 10:38AM>
-- Description:	为QuestionDC创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[QuestionDCTreeView]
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
	declare @SiteId char(12) 
	select @SiteId = SiteId from SysUser where UserId = @I_OrBitUserId

  
	
	
	
	if @I_PKId<>''
	begin
			SELECT     QuestionDC.QuestionDCId, t.QuestionStatus, QuestionDC.QuestionNo, QuestionDC.QuestionSimple, Site.SiteName
			FROM         QuestionDC LEFT OUTER JOIN
			Site ON QuestionDC.SiteId = Site.SiteId
			left outer join
	(SELECT BillStates.BillStates as BillStatesId, BillStates.BillStates+' '+BillStates.BillStatesDescription as QuestionStatus
	FROM         Bill INNER JOIN
	BillStates ON Bill.BillId = BillStates.BillId
	WHERE     (Bill.BillName = N'QuestionDC')) as t on t.BillStatesId = QuestionDC.QuestionStatus
			where QuestionDCId=@I_PKId

			return 0
	end
	
	 
	if exists(select 1 from SysUser_UserGroup where UserId=@I_OrBitUserId and (UserGroupId = 'SUG100000001' or UserGroupId ='SUG1000000TY'))
	begin
		SELECT     QuestionDCId, t.QuestionStatus, QuestionNo, QuestionSimple, Site.SiteName
		FROM         QuestionDC LEFT OUTER JOIN
		Site ON QuestionDC.SiteId = Site.SiteId
		left outer join
	(SELECT BillStates.BillStates as BillStatesId, BillStates.BillStates+' '+BillStates.BillStatesDescription as QuestionStatus
	FROM         Bill INNER JOIN
	BillStates ON Bill.BillId = BillStates.BillId
	WHERE     (Bill.BillName = N'QuestionDC')) as t on t.BillStatesId = QuestionDC.QuestionStatus
		order by QuestionStatus desc
		return 0
	
	end
	
	
	
	
			SELECT     QuestionDC.QuestionDCId, t.QuestionStatus, QuestionDC.QuestionNo, QuestionDC.QuestionSimple, Site.SiteName
			FROM         Site RIGHT OUTER JOIN
			QuestionDC ON Site.SiteId = QuestionDC.SiteId
			left outer join
	(SELECT BillStates.BillStates as BillStatesId, BillStates.BillStates+' '+BillStates.BillStatesDescription as QuestionStatus
	FROM         Bill INNER JOIN
	BillStates ON Bill.BillId = BillStates.BillId
	WHERE     (Bill.BillName = N'QuestionDC')) as t on t.BillStatesId = QuestionDC.QuestionStatus
			WHERE     (CreateUserId = @I_OrBitUserId or IsAllSee = 1
			or (Site.SiteId = @SiteId and QuestionDC.QuestionStatus = '20')
			)
			order by QuestionStatus desc
			return 0
			
			
			
			
END

