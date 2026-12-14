
-- =============================================
-- Author:		<phoenix>
-- Create date: <07 12 2016 12:12PM>
-- Description:	为ECN创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ECNMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView
	declare @ECNUrl char(12)='',@ECNFile nvarchar(100)=''

			SELECT     
                @ECNUrl=ECNUrl,
				@ECNFile=ECNUrl
			FROM        ECN			where ECNId=@I_PKId

			if SUBSTRING(@ECNUrl,1,4)='FTP1'
			begin
				set @ECNUrl=''
			end
			else
			begin
				set @ECNFile=''
			end

			SELECT     
                ECNName,
                ECNDescription,
               @ECNUrl as ECNUrl,
			   @ECNFile as ECNFile,
          		b.UserName as modifyUserName,
                a.ModifyDate,
                a.CreateUserId
			FROM        ECN a
			left join sysuser b on a.ModifyUserId=b.UserId
			where ECNId=@I_PKId
			return 0

END