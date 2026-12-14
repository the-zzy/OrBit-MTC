
-- =============================================
-- Author:		<andraw>
-- Create date: <08 23 2016  5:45PM>
-- Description:	为MailboxItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MailboxItemTreeView]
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



	if @I_ParentPKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
			SELECT     
                MailboxItem. MailboxItemId,
				MailboxItem.MailboxId,
                MailboxItem.PersonInfoId,
				PersonInfo.PersonNumber,
				PersonInfo.PersonName,
				PersonInfo.PersonDescription,
				PersonInfo.Position,
			    MailboxItem.MailAddress,
				m.UserName  ModifyUserName,
                MailboxItem.ModifyDate,
                n.UserName  CreateUserName,
				MailboxItem.CreateDate

			FROM        MailboxItem
			     inner join PersonInfo on PersonInfo.PersonInfoId=MailboxItem.PersonInfoId
				       inner join SysUser m on  m.UserId=MailboxItem.ModifyUserId
					               inner join SysUser n on n.UserId=MailboxItem.CreateUserId
			where MailboxId=@I_ParentPKId 
			return 0
	end
	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
			SELECT     
                MailboxItem. MailboxItemId,
				MailboxItem.MailboxId,
                MailboxItem.PersonInfoId,
				PersonInfo.PersonNumber,
				PersonInfo.PersonName,
				PersonInfo.PersonDescription,
				PersonInfo.Position,
			    MailboxItem.MailAddress,
				m.UserName  ModifyUserName,
                MailboxItem.ModifyDate,
                n.UserName  CreateUserName,
				MailboxItem.CreateDate

			FROM        MailboxItem
			     inner join PersonInfo on PersonInfo.PersonInfoId=MailboxItem.PersonInfoId
				       inner join SysUser m on  m.UserId=MailboxItem.ModifyUserId
					               inner join SysUser n on n.UserId=MailboxItem.CreateUserId
			where MailboxItemId=@I_PKId 
			return 0
	end
		
		
		
		
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			--if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			--begin
			--	set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
			--	SELECT   COUNT(*) AS CountId
			--			FROM      dbo.MailboxItem INNER JOIN
			--			dbo.WorkflowStep ON dbo.MailboxItem.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.MailboxItem.WorkflowStepId =@I_Parameter 
			--	return 0
			--end
			
			--if ltrim(@I_Parameter)<>''
			--begin
			--	SELECT  * 
			--			FROM         dbo.MailboxItem INNER JOIN
			--			  dbo.WorkflowStep ON dbo.MailboxItem.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			  dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.MailboxItem.WorkflowStepId =@I_Parameter			
			--	return 0
			--end 
			
			--向前台返回所有的数据时执行
						SELECT     
                MailboxItem. MailboxItemId,
				MailboxItem.MailboxId,
                MailboxItem.PersonInfoId,
				PersonInfo.PersonNumber,
				PersonInfo.PersonName,
				PersonInfo.PersonDescription,
				PersonInfo.Position,
			    MailboxItem.MailAddress,
				m.UserName  ModifyUserName,
                MailboxItem.ModifyDate,
                n.UserName  CreateUserName,
				MailboxItem.CreateDate

			FROM        MailboxItem
			     inner join PersonInfo on PersonInfo.PersonInfoId=MailboxItem.PersonInfoId
				       inner join SysUser m on  m.UserId=MailboxItem.ModifyUserId
					               inner join SysUser n on n.UserId=MailboxItem.CreateUserId
			return 0
END