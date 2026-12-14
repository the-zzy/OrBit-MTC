
-- =============================================
-- Author:		<phoenix>
-- Create date: <06 30 2016 11:19PM>
-- Description:	为SOPOrder创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SOPOrderMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView
	declare @SOPOrderUrl nvarchar(100)=''	
	declare @SOPOrderFile nvarchar(100)=''

	select 
		@SOPOrderUrl=SOPOrderUrl,
		@SOPOrderFile=SOPOrderUrl		
		FROM        SOPOrder 
		where SOPOrderId=@I_PKId

	if SUBSTRING(@SOPOrderUrl,1,4)='FTP1'
	begin
		set @SOPOrderUrl=''
	end
	else
	begin
		set @SOPOrderFile=''
	end

			SELECT     
                SOName,
                SOPOrderDescription,
				@SOPOrderFile as SOPOrderFile,
				@SOPOrderUrl as SOPOrderUrl,
                b.UserName as modifyUserName,
                a.ModifyDate,
                a.CreateUserId,
                a.IsActivity
			FROM        SOPOrder a
			left join sysuser b on a.ModifyUserId=b.UserId
			where SOPOrderId=@I_PKId
			return 0

END