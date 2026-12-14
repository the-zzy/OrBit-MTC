
-- =============================================
-- Author:		<andraw>
-- Create date: <08 23 2016  5:45PM>
-- Description:	为Mailbox创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MailboxMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			SELECT     
                MailboxId,
				mailboxName,
				Mailbox.IsActivity,
				Description,
                m.UserName ModifyUserName,
                ModifyDate,
				     n.UserName CreateUserName ,
					 Mailbox.CreateDate
              
			FROM    Mailbox
			    inner join SysUser  m on m.UserId=Mailbox.modifyUserId
				      inner join SysUser  n on n.UserId=Mailbox.CreateUserId
			where MailboxId=@I_PKId
			return 0

			select * from Mailbox

END