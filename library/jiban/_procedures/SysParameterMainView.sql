

-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2008.8.8>
-- Description:	<获取SysParameter表主显示字段>
-- =============================================
CREATE PROCEDURE [dbo].[SysParameterMainView] 
@I_PKId char(12)=''					--主键>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	SELECT    ParameterName, ParameterValue, ParameterValueEx,ParameterDescription
	FROM         SysParameter
	WHERE     (ParameterId <> 'SPR100000000') and ParameterId=@I_PKId

END


