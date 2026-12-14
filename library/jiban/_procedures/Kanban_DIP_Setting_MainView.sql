-- =============================================
-- Author:		<terry>
-- Create date: <10 22 2013  4:20PM>
-- Description:	为Kanban创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[Kanban_DIP_Setting_MainView]
@I_PKId char(12) =''	--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

	SELECT KanBanName,KanBanImage,IsActivity,KanBanDescription,RefreshTime,StatusPosition,StatuStyle,MarqueeText,ReportUrl,
	MusicName,Transition,IsEnableMarquee,IsDateFixed,StatusShowDate,DateStyle,KanBanRevision,dbo.SysText.Text1,dbo.SysText.Text2,
	dbo.SysText.Text3,dbo.SysText.Text4,dbo.SysText.Text5,dbo.SysText.Text6,dbo.SysText.Text7,dbo.SysText.Text8
	FROM Kanban LEFT OUTER JOIN	dbo.SysText ON dbo.Kanban.KanBanName = dbo.SysText.TextModule
	where KanbanId=@I_PKId 
	
	RETURN 0
END