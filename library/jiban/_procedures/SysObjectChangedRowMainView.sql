









-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2008.8.8>
-- Description:	<获取表对象SysObject的主视图>
-- =============================================
CREATE PROCEDURE [dbo].[SysObjectChangedRowMainView] 
@I_PKId varchar(20)=''					--主键
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

		SELECT     dbo.SysModifyHistory.TablePKId as TablePK, dbo.SysModifyHistory.ModifyType,dbo.SysModifyHistory.UserName, dbo.SysModifyHistory.ModifyDate, 
							  dbo.SysModifyHistory.ModifyHistory 
		FROM         dbo.SysModifyHistory INNER JOIN
							  dbo.SysObject ON dbo.SysModifyHistory.ObjectName = dbo.SysObject.ObjectName
		WHERE     (dbo.SysModifyHistory.ModifyHistoryId = @I_PKId)

END










