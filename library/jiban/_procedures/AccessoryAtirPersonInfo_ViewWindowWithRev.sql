

-- =============================================
-- Author:		<OBit Team Andraw>
-- Create date: <2016.10.12>
-- Description:	<获取用户信息>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[AccessoryAtirPersonInfo_ViewWindowWithRev] 
@I_PlugInCommand varchar(5)='',		--插件命令
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKId char(12)='',				--主键ID
@I_ParentPKId char(12)='',			--父元对象主键ID
@QueryParameter nvarchar(100)=''
--以上8个变量为系统服务固定接口参数，必须在每一个ViewWindow过程中实现.>

AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	  --select PersonInfoId ,PersonNumber as  StockScanOperator,PersonNumber as ScanOperator ,PersonName as StockPersonName,PersonDescription,Position from PersonInfo

	  select PersonInfo.PersonInfoId ,PersonInfo.PersonNumber as  AtirScanOperator,PersonNumber as ScanOperator ,PersonName as AtirPersonName,PersonDescription,Position  from UserCode

	                               inner join  PersonInfo on PersonInfo.PersonNumber=UserCode.UserCodeName
	                                    where ParentUserCodeId='URC1000000WN'  

END




