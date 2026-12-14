-- =============================================
-- Author:		<terry>
-- Create date: <10 22 2013  4:20PM>
-- Description:	为KanBanItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[KanBanItem_DIP_Setting_MainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView
	declare @LeftName nvarchar(200) 
	SELECT @LeftName=ParameterValueEx FROM SysParameter WHERE ParameterName='[Download Picture URL]' AND ParameterValue='KBIST'

	SELECT     
		ItemName,ItemType,IsHidden, ItemTitle,ItemUrl,SQLDoMethod,PauseTime,
		IsHeaderShow,ExampleImage,@LeftName+ExampleImage as ExampleImageEx,NoticeMesage,
		Background,BackgroundStyle,BackgroundImage
	FROM         KanBanItem
	where KanBanItemId=@I_PKId
	return 0

END