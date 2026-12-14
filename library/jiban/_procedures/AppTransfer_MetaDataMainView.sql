-- =============================================
-- Author:		<Henry>
-- Create date: <02 15 2020  6:30PM>
-- Description:	为AppTransfer_MetaData创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[AppTransfer_MetaDataMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			SELECT   AppTransfer_MetaData.AppTransferId, SysMetadata.MetadataName,isnull(SysText.Text2,SysText.Text1) as MetadataDescription, 
                AppTransfer_MetaData.MetadataId, AppTransfer_MetaData.IsSubMetadataIn, AppTransfer_MetaData.CreateUserName
			FROM      AppTransfer_MetaData INNER JOIN
                SysMetadata ON AppTransfer_MetaData.MetadataId = SysMetadata.MetadataId LEFT OUTER JOIN
                SysText ON SysMetadata.MetadataName = SysText.TextModule
			where AppTransfer_MetaDataId=@I_PKId
			return 0

END