

-- =============================================
-- Author:		<OrBit Team Neil>
-- Create date: <2013.1.8>
-- Description:	<AQL质量标准>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[UserCodeAQLQualityStandard_ViewListPK] 
@I_PlugInCommand varchar(5)='',		--插件命令
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId char(12)='',			--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKId char(12)='',				--主键ID
@I_ParentPKId char(12)='',			--父元对象主键ID
@QueryParameter nvarchar(100)='' 
--以上个变量为系统服务固定接口参数，必须在每一个ViewListEx过程中实现.>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
    ----根据USERCODE 
   
    
    SELECT UserCodeName as AQLQualityStandard ,UserCodeName AS QualityStandard FROM UserCode 
    where ParentUserCodeId = 'URC1000000KM'
    order by UserCodeName

END


