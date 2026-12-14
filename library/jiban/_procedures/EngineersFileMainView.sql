
-- =============================================
-- Author:		<phoenix>
-- Create date: <07 12 2016 12:11PM>
-- Description:	为EngineersFile创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[EngineersFileMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView
	declare @EngineersUrl char(12)='',@EngineersFile char(12)=''

			SELECT     
                @EngineersUrl=EngineersUrl,
				@EngineersFile=EngineersUrl
			FROM        EngineersFile			where EngineersFileId=@I_PKId

			if SUBSTRING(@EngineersUrl,1,4)='FTP1'
			begin
				set @EngineersUrl=''
			end
			else
			begin
				set @EngineersFile=''
			end

			SELECT     
                EngineersFileName,
                FileDescription,
                @EngineersUrl as EngineersUrl,
				@EngineersFile as EngineersFile,
                b.UserName as modifyUserName,
                a.ModifyDate,
                a.CreateDate
			FROM        EngineersFile a
			left join sysuser b on a.ModifyUserId=b.UserId
			where EngineersFileId=@I_PKId
			return 0

END