
-- =============================================
-- Author:		<1001570>
-- Create date: <10 10 2019  9:14AM>
-- Description:	为DIPSOPUrl创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[DIPSOPUrlMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			--SELECT     
   --             SOPUrl,
   --             ModifyDate,
   --             IsDefaultSOP,
   --             ModifyUserid,
   --             IsActivity,
   --             SOPDescription,
   --             DIPSOPItemId,
   --             IsShowWindow,
   --             SOPUrl2,
   --             CreateUserId
			--FROM        DIPSOPUrl
			--where DIPSOPUrlId=@I_PKId

	declare @SOPUrl nvarchar(100)=''
	declare @SOPUrl2 nvarchar(100)=''
	declare @SOPFtpFile nvarchar(100)=''
	declare @SOPFtpFile2 nvarchar(100)=''

	SELECT     
            @SOPUrl=SOPUrl,
			@SOPFtpFile=SOPUrl,
			@SOPUrl2=SOPUrl2,
        @SOPFtpFile2=SOPUrl2
	FROM        DIPSOPUrl
	where DIPSOPUrlId=@I_PKId

	if SUBSTRING(@SOPUrl,1,4)='FTP1'
	begin
		set @SOPUrl=''
	end
	else
	begin
		set @SOPFtpFile=''
	end

	if SUBSTRING(@SOPUrl2,1,4)='FTP1'
	begin
		set @SOPUrl2=''
	end
	else
	begin
		set @SOPFtpFile2=''
	end

	SELECT     
        DIPSOPItemId,       
		@SOPFtpFile AS SOPFtpFile,
		@SOPFtpFile2 AS SOPFtpFile2,
        @SOPUrl as SOPUrl,
        @SOPUrl2 as SOPUrl2,
		SOPDescription,
        a.IsActivity,
        IsDefaultSOP,
		b.UserName as ModifyUserName,
        ModifyDate
	FROM        DIPSOPUrl a
	left join SysUser b on a.modifyUserid=b.UserId
	where DIPSOPUrlId=@I_PKId

			return 0

END

