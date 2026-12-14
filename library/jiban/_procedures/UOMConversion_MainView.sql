


-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2008.8.8>
-- Description:	<获取UOMConversion的主显示字段>
-- =============================================
CREATE PROCEDURE [dbo].[UOMConversion_MainView]  
@I_PKId char(12)=''					--主键>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	SELECT     UOM.UOMName,UOMConversion.TargetUOMId, UOMConversion.ConversionRate
	FROM         UOMConversion INNER JOIN
						  UOM ON UOMConversion.TargetUOMId = UOM.UOMId
	WHERE     (UOMConversion.UOMConversionId = @I_PKId )

END



