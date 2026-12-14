
-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2008.8.8>
-- Description:	<获取元字段的主显示字段>
-- =============================================
CREATE PROCEDURE [dbo].[MetadataFieldMainView] 
@I_PKId char(12)=''					--主键
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
SELECT     dbo.SysMetadataField.FieldName, dbo.SysText.Text1, dbo.SysText.Text2, dbo.SysText.Text3, dbo.SysText.Text4, dbo.SysText.Text5, 
                      dbo.SysText.Text6, dbo.SysText.Text7, dbo.SysText.Text8, dbo.SysMetadataField.ControlLine, dbo.SysMetadataField.IsValueListUsage, 
                      dbo.SysMetadataField.ValueList,dbo.SysMetadataField.ValueListFilterField, dbo.SysMetadataField.AccessCode, 
		      dbo.SysMetadataField.IsMustInput, dbo.SysMetadataField.IsReadOnly,dbo.SysMetadataField.IsOpenFile, dbo.SysMetadataField.IsHidden, 
                      dbo.SysMetadataField.IsPassword, dbo.SysMetadataField.IsPicture, dbo.SysMetadataField.IsSplitLine, 
                      dbo.SysMetadataField.DecimalDefine,dbo.SysMetadataField.IsShowTime, dbo.SysMetadataField.IsValidation, 
                      dbo.SysMetadataField.IsMustBeUpper, dbo.SysMetadataField.MustValueMoreThan, dbo.SysMetadataField.MustValueLessThan, 
                      dbo.SysMetadataField.MustLengthMoreThan, dbo.SysMetadataField.MustLengthLessThan, dbo.SysMetadataField.MustIncludedChar, 
                      dbo.SysMetadataField.RegularExpression
FROM         dbo.SysMetadataField LEFT OUTER JOIN
                      dbo.SysText ON dbo.SysMetadataField.FieldName = dbo.SysText.TextModule
WHERE     (dbo.SysMetadataField.MetadataFieldId = @I_PKId)

   
END



