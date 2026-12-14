
-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2008.8.8>
-- Description:	<获取SysMetadataMethod主显示字段>
-- =============================================
CREATE PROCEDURE [dbo].[MetadataMethodMainView] 
@I_PKId char(12)=''					--主键
AS
BEGIN
	-- SET NOCOUNT ON added to prMethod extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	declare @LabelFileName nvarchar(100)=''
	declare @LabelFtpFile char(12)=''

	SELECT   @LabelFileName=dbo.SysMetadataMethod.LabelFileName
			FROM      dbo.SysMetadataMethod 
				where  SysMetadataMethod.MetadataMethodId=@I_PKId

	if substring(@LabelFileName,1,4) ='FTP1'
	begin
		set @LabelFtpFile=@LabelFileName
		set @LabelFileName=''
	end


SELECT   dbo.SysMetadataMethod.MethodSequence, dbo.SysMetadataMethod.MethodName, 
                dbo.SysMetadataMethod.SQLDoMethod, dbo.SysMetadataMethod.IsBeforeRunningConfirm, 
                dbo.SysMetadataMethod.IsShowDataSetWindow, dbo.SysMetadataMethod.PromptMessage, 
                dbo.SysMetadataMethod.IsAcceptMainViewAsParameter, dbo.SysMetadataMethod.IsRefreshTreeView, 
                dbo.SysMetadataMethod.DefaultChart, dbo.SysMetadataMethod.MainViewParameter, 
                dbo.SysMetadataMethod.DialogParameter, dbo.SysMetadataMethod.AccessCode, 
                dbo.SysMetadataMethod.IsShowRowIndex, dbo.SysMetadataMethod.IsAutoRunQuery, 
                dbo.SysMetadataMethod.QueryMargedField, dbo.SysMetadataMethod.QuerySummaryField, 
                dbo.SysMetadataMethod.QueryColorControl, dbo.SysMetadataMethod.IsRunSubQuery, 
                dbo.SysMetadataMethod.SubQuerySQLMethod, dbo.SysMetadataMethod.SubQueryParameter, 
                dbo.SysMetadataMethod.SubQueryColorControl, dbo.SysMetadataMethod.IsPrintMethod, 
                dbo.SysMetadataMethod.IsPreview, dbo.SysMetadataMethod.LabelLeftMargin, 
                dbo.SysMetadataMethod.LabelTopMargin, dbo.SysMetadataMethod.LabelFileSP, 
                @LabelFileName as LabelFileName, dbo.Label.LabelName,@LabelFtpFile as LabelFtpFile, 
				dbo.SysMetadataMethod.IsWriteToPort, dbo.SysMetadataMethod.PortNumber, 
                dbo.SysText.Text1, dbo.SysText.Text2, dbo.SysText.Text3, dbo.SysText.Text4, dbo.SysText.Text5, dbo.SysText.Text6, 
                dbo.SysText.Text7, dbo.SysText.Text8
FROM      dbo.SysMetadataMethod LEFT OUTER JOIN
                dbo.Label ON dbo.SysMetadataMethod.LabelFileName = dbo.Label.LabelFile LEFT OUTER JOIN
                dbo.SysText ON dbo.SysMetadataMethod.MethodName = dbo.SysText.TextModule
	where  SysMetadataMethod.MetadataMethodId=@I_PKId

END


