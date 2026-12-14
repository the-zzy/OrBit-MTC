











-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2008.8.8>
-- Description:	<获取SysMetadataQuery主显示字段>
-- =============================================
CREATE PROCEDURE [dbo].[MetadataQueryMainView] 
@I_PKId char(12)=''					--主键
AS
BEGIN
	-- SET NOCOUNT ON added to prMethod extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	SELECT     TOP (100) PERCENT dbo.SysMetadataQuery.FieldSequence, dbo.SysMetadataQuery.FieldName, dbo.SysMetadataQuery.DataType, 
						  dbo.SysMetadataQuery.IsValueListUsage, dbo.SysMetadataQuery.ValueList, dbo.SysMetadataQuery.ControlLine, dbo.SysMetadataQuery.IsReadOnly, dbo.SysMetadataQuery.IsOpenFile, 
						  dbo.SysMetadataQuery.IsHidden, dbo.SysMetadataQuery.IsShowTime, dbo.SysMetadataQuery.LinkToValueListField, dbo.SysText.Text1, dbo.SysText.Text2, 
						  dbo.SysText.Text3, dbo.SysText.Text4, dbo.SysText.Text5, dbo.SysText.Text6, dbo.SysText.Text7, dbo.SysText.Text8
	FROM         dbo.SysMetadataQuery LEFT OUTER JOIN
						  dbo.SysText ON dbo.SysMetadataQuery.FieldName = dbo.SysText.TextModule
	WHERE     (dbo.SysMetadataQuery.MetadataQueryId = @I_PKId)

END












