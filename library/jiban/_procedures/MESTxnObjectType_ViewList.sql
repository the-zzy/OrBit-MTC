

-- =============================================
-- Author:		<OBit Team Henry >
-- Create date: <2009.6.30>
-- Description:	<获取MES插件类型清单>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[MESTxnObjectType_ViewList] 
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	SELECT     TOP (100) PERCENT ParameterValue AS MESTxnObjectType, ParameterDescription AS MESTxnObjectTypeDesc
	FROM         dbo.SysParameter
	WHERE     (ParameterName = '[MES Events]')
	ORDER BY MESTxnObjectType
END


