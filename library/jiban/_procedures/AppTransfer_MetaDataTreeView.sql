-- =============================================
-- Author:		<Henry>
-- Create date: <02 15 2020  6:30PM>
-- Description:	为AppTransfer_MetaData创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[AppTransfer_MetaDataTreeView]
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKId char(12) ='',				--主键
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)=''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
	SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView

	if @I_ParentPKId<>''
	begin
		SELECT   AppTransfer_MetaData.AppTransfer_MetaDataId, AppTransfer_MetaData.AppTransferId, SysMetadata.MetadataName, 
                isnull(SysText.Text2,SysText.Text2) as MetadataDescription, AppTransfer_MetaData.IsSubMetadataIn, AppTransfer_MetaData.CreateUserName, 
                AppTransfer_MetaData.CreateDate 
		FROM      AppTransfer_MetaData INNER JOIN
						SysMetadata ON AppTransfer_MetaData.MetadataId = SysMetadata.MetadataId LEFT OUTER JOIN
						SysText ON SysMetadata.MetadataName = SysText.TextModule
		where AppTransfer_MetaData.AppTransferId=@I_ParentPKId
		Order by SysMetadata.MetadataName
		return 0
	end
	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
			SELECT   AppTransfer_MetaData.AppTransfer_MetaDataId, AppTransfer_MetaData.AppTransferId, SysMetadata.MetadataName, 
                isnull(SysText.Text2,SysText.Text2) as MetadataDescription, AppTransfer_MetaData.IsSubMetadataIn, AppTransfer_MetaData.CreateUserName, 
                AppTransfer_MetaData.CreateDate 
		FROM      AppTransfer_MetaData INNER JOIN
						SysMetadata ON AppTransfer_MetaData.MetadataId = SysMetadata.MetadataId LEFT OUTER JOIN
						SysText ON SysMetadata.MetadataName = SysText.TextModule
			where AppTransfer_MetaData.AppTransfer_MetaDataId=@I_PKId 
			return 0
	end
	
END