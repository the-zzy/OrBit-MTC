
-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2008.8.8>
-- Description:	<获取元对象表主显示字段>
-- =============================================
CREATE PROCEDURE [dbo].[MetadataMainView] 
@I_PKId char(12)=''					--主键
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
SELECT     dbo.SysMetadata.MetadataName, dbo.SysMetadata.MetadataDescription, dbo.SysMetadata.MetadataMajorVersion, 
                      dbo.SysMetadata.MetadataMinorVersion, dbo.SysMetadata.Sequence,dbo.SysMetadata.IsActivity, dbo.SysMetadata.IsFullReadOnly, dbo.SysMetadata.IsTreeViewStyle, 
                      dbo.SysMetadata.ObjectId, dbo.SysMetadata.IsMultiPageSupport,dbo.SysMetadata.TreeView, dbo.SysMetadata.SubTreeView, dbo.SysMetadata.TreeViewColorControl,dbo.SysMetadata.MainView, dbo.SysMetadata.MainSave, 
                      dbo.SysMetadata.MainDelete, dbo.SysMetadata.IsEnterKeySupport, dbo.SysMetadata.IsShowModifyHistory,dbo.SysMetadata.IsMergeSameCell,dbo.SysMetadata.TreeViewMargedField , dbo.SysMetadata.ParentMetadataId, 
                      SysMetadata_1.MetadataName AS ParentMetadataName, dbo.SysObject.ObjectName, 
					  dbo.SysMetadata.IsRunObjectScript,dbo.SysMetadata.ScriptImportDll,
					  dbo.SysText.Text1, dbo.SysText.Text2, dbo.SysText.Text3, 
                      dbo.SysText.Text4, dbo.SysText.Text5, dbo.SysText.Text6, dbo.SysText.Text7, dbo.SysText.Text8, dbo.SysMetadata.TreeWidth, 
                      dbo.SysMetadata.TreeColumnCount,dbo.SysMetadata.FilterField
FROM         dbo.SysMetadata INNER JOIN
                      dbo.SysObject ON dbo.SysMetadata.ObjectId = dbo.SysObject.ObjectId LEFT OUTER JOIN
                      dbo.SysText ON dbo.SysMetadata.MetadataName = dbo.SysText.TextModule LEFT OUTER JOIN
                      dbo.SysMetadata AS SysMetadata_1 ON dbo.SysMetadata.ParentMetadataId = SysMetadata_1.MetadataId
WHERE     (dbo.SysMetadata.MetadataId = @I_PKId)
END

