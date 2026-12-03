
-- =============================================
-- Author:		<OrBit benson>
-- Create date: <2016.05.04>
-- Description:	<标签模板清单_自定义标签打印>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[LabelNameByCutom_ViewList]
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	select distinct Label.LabelId,Label.LabelName as LabelName,Label.LabelDescription as LabelDescription ,FtpFile.FtpFileName as FtpFileName,Label.LabelFile as LabelFile
	                           from Label
								inner join LabelItem on LabelItem.LabelId=Label.LabelId
								    inner join FtpFile on FtpFile.FtpFileId=Label.LabelFile
									   inner join LabelUser on LabelUser.LabelId=Label.LabelId
	                                               where  Label.IsActivity=1
	                                                    order by Label.LabelName

END

 




