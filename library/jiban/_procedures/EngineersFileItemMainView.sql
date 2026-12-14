
-- =============================================
-- Author:		<phoenix>
-- Create date: <07 18 2016 10:34AM>
-- Description:	为EngineersFileItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[EngineersFileItemMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView
	declare @EngineersFileItemUrl char(12)='',@EngineersItemFile nvarchar(12)=''

			SELECT     
                @EngineersFileItemUrl=EngineersFileItemUrl,
				@EngineersItemFile=EngineersFileItemUrl
			FROM        EngineersFileItem			where EngineersFileItemId=@I_PKId

			if SUBSTRING(@EngineersFileItemUrl,1,4)='FTP1'
			begin
				set @EngineersFileItemUrl=''
			end
			else
			begin
				set @EngineersItemFile=''
			end

			SELECT     
                a.EngineersFileId,
                @EngineersFileItemUrl as EngineersFileItemUrl,
				@EngineersItemFile as EngineersItemFile,
				c.FtpFileName,
				a.modifyDate,
				b.UserName as modifyUserName,
				a.createdate
			FROM        EngineersFileItem a
			left join SysUser b on a.modifyuserId=b.UserId
			left Join FtpFile c on a.EngineersFileItemUrl=c.FtpFileId
			where EngineersFileItemId=@I_PKId
			return 0

END