-- =============================================
-- Author:		<OBit Team  DAVID>
-- Create date: <2022.07.23>
-- Description:	<获取箱类型>
-- Rev:15.00
-- =============================================
CREATE PROCEDURE dbo.HalfBoxType_ViewList 
@I_PlugInCommand varchar(5)='',		--插件命令
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@QueryParameter nvarchar(100)=''	--值列表级联时使用
--以上6个变量为系统服务固定接口参数，必须在每一个ViewListEx过程中实现.>

AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	SELECT  Remark02  AS BoxTypeDescription,Remark01 AS BoxType		  
	FROM  Sa_WPC_ExtendItem WHERE Class='BoxType'AND Tag=0
	ORDER BY Remark01



END

