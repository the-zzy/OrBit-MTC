
-- =============================================
-- Author:		<OrBit Team benson>
-- Create date: <2015.10.28>
-- Description:	<获取 SMT 料站表面别>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[SMTMountSide_ViewList] 
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	SELECT  ParameterValue AS Side FROM dbo.SysParameter
	where ParameterName='[SMTMount Side]'
	order by ParameterValue

	return 0

END



