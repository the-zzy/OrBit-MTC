
-- =============================================
-- Author:		<OrBit Team benson>
-- Create date: <2016.04.05>
-- Description:	<产品先进先出管控>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[OKNG_ViewList] 
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	

	select '良品' as IQCRESULT

	union all

	select '不良' as IQCRESULT

	union all

	select '待定' as IQCRESULT

	

	return 0

END


