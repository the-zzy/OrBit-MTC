






-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2008.8.8>
-- Description:	<获取元字段组的主显示字段>
-- =============================================
CREATE PROCEDURE [dbo].[MetadataFieldGroupMainView] 
@I_PKId char(12)=''					--主键
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
SELECT     dbo.SysMetadataFieldGroup.FieldGroupName, dbo.SysMetadataFieldGroup.MetadataId, dbo.SysMetadataFieldGroup.FieldGroupSequence, 
                      dbo.SysMetadataFieldGroup.IsActivity, dbo.SysMetadataFieldGroup.AccessCode, dbo.SysMetadataFieldGroup.FieldGroupHeight, dbo.SysMetadataFieldGroup.ColumnCount, 
                      dbo.SysMetadataFieldGroup.FieldWidth, dbo.SysMetadataFieldGroup.FieldSpace, dbo.SysMetadataFieldGroup.IsCollapsed, dbo.SysText.Text1, 
                      dbo.SysText.Text2, dbo.SysText.Text3, dbo.SysText.Text4, dbo.SysText.Text5, dbo.SysText.Text6, dbo.SysText.Text7, dbo.SysText.Text8, 
                      dbo.SysMetadataFieldGroup.MetadataFieldGroupId, dbo.SysMetadata.MainView
FROM         dbo.SysMetadataFieldGroup INNER JOIN
                      dbo.SysMetadata ON dbo.SysMetadataFieldGroup.MetadataId = dbo.SysMetadata.MetadataId LEFT OUTER JOIN
                      dbo.SysText ON dbo.SysMetadataFieldGroup.FieldGroupName = dbo.SysText.TextModule
WHERE     (dbo.SysMetadataFieldGroup.MetadataFieldGroupId = @I_PKId)


END







