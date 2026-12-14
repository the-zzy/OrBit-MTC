

-- =============================================
-- Author:		<administrator>
-- Create date: <07  1 2009  9:41PM>
-- Description:	为MESTxnObjectMethod创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MESTxnObjectMethodMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	declare @LabelFileName nvarchar(100)=''
	declare @LabelFtpFile char(12)=''

	SELECT   
		@LabelFileName=dbo.MESTxnObjectMethod.LabelFileName
	FROM      dbo.MESTxnObjectMethod
	where MESTxnObjectMethodId=@I_PKId

	if substring(@LabelFileName,1,4) ='FTP1'
	begin
		set @LabelFtpFile=@LabelFileName
		set @LabelFileName=''
	end

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

	SELECT   dbo.MESTxnObjectMethod.MethodSequence, dbo.MESTxnObjectMethod.MESTxnObjectMethodName, 
		dbo.MESTxnObjectMethod.SQLDoTxn, dbo.MESTxnObjectMethod.TxnParameter, dbo.MESTxnObjectMethod.IsHidden, 
		dbo.MESTxnObjectMethod.RefreshGridParameter, dbo.MESTxnObjectMethod.AccessCode, 
		dbo.MESTxnObjectMethod.IsPlaySound, dbo.MESTxnObjectMethod.IsBeforeRunningConfirm, 
		dbo.MESTxnObjectMethod.IsResetWhenDone, dbo.MESTxnObjectMethod.IsAutoRunWhenTabActive, 
		dbo.MESTxnObjectMethod.IsShowDataSetWindow, dbo.MESTxnObjectMethod.ButtonPicture, 
		dbo.MESTxnObjectMethod.PromptMessage, dbo.MESTxnObjectMethod.IsPreview, 
		dbo.MESTxnObjectMethod.LabelCopies, dbo.MESTxnObjectMethod.LabelLeftMargin, 
		dbo.MESTxnObjectMethod.LabelTopMargin, dbo.MESTxnObjectMethod.LabelFileSP, dbo.MESTxnObjectMethod.LabelFileName,
		dbo.Label.LabelName as LabelName,dbo.MESTxnObjectMethod.IsWriteToPort, 
		@LabelFtpFile as LabelFtpFile, 
		dbo.MESTxnObjectMethod.PortNumber, dbo.SysText.Text1, dbo.SysText.Text2, dbo.SysText.Text3, dbo.SysText.Text4, 
		dbo.SysText.Text5, dbo.SysText.Text6, dbo.SysText.Text7, dbo.SysText.Text8
	FROM      dbo.MESTxnObjectMethod 
	LEFT JOIN dbo.Label ON dbo.MESTxnObjectMethod.LabelFileName = dbo.Label.LabelFile
	LEFT JOIN dbo.SysText ON dbo.MESTxnObjectMethod.MESTxnObjectMethodName = dbo.SysText.TextModule
	where MESTxnObjectMethodId=@I_PKId
	return 0

END


