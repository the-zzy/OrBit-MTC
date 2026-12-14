
-- =============================================
-- Author:		<andraw>
-- Create date: <08 23 2016  5:45PM>
-- Description:	为MailboxItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MailboxItemMainView]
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
                MailboxItemId,
				MailboxItem.MailboxId,
                MailboxItem.PersonInfoId,
				PersonInfo.PersonNumber,
			    MailboxItem.MailAddress,
				PersonInfo.PersonName,
				PersonInfo.PersonDescription,
				PersonInfo.Position
	

			FROM        MailboxItem
			     inner join PersonInfo on PersonInfo.PersonInfoId=MailboxItem.PersonInfoId
				       inner join SysUser m on  m.UserId=MailboxItem.ModifyUserId
					               inner join SysUser n on n.UserId=MailboxItem.CreateUserId
				   
			where MailboxItemId=@I_PKId
			return 0

END