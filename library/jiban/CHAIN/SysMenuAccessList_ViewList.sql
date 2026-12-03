-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2008.8.8>
-- Description:	<获取SysMenu的可用权限带码清单>
-- =============================================
CREATE PROCEDURE [dbo].[SysMenuAccessList_ViewList]  
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	SELECT     ParameterValue AS AccessCode, ParameterDescription as AccessCodeDesc
	FROM         SysParameter
	WHERE     (ParameterName = '[Access Code]') and ParameterValue<>'(0)'
	ORDER BY AccessCode
END
