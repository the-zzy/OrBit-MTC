-- =============================================
-- Author:		<Chay>
-- Create date: <2017-07-17 09:21:32.870>
-- Description:	为SOPProduct创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SOPProductMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView
	declare @SOPProductUrl nvarchar(100)=''	
	declare @SOPProductFile nvarchar(100)=''

	select 
		@SOPProductUrl=SOPProductUrl,
		@SOPProductFile=SOPProductUrl		
		FROM        SOPProduct 
		where SOPProductId=@I_PKId

	if SUBSTRING(@SOPProductUrl,1,4)='FTP1'
	begin
		set @SOPProductUrl=''
	end
	else
	begin
		set @SOPProductFile=''
	end

			SELECT     
                ProductName,
                SOPProductDescription,
				@SOPProductFile as SOPProductFile,
				@SOPProductUrl as SOPProductUrl,
                b.UserName as modifyUserName,
                a.ModifyDate,
                a.CreateUserId,
                a.IsActivity
			FROM        SOPProduct a
			left join sysuser b on a.ModifyUserId=b.UserId
			where SOPProductId=@I_PKId
			return 0

END