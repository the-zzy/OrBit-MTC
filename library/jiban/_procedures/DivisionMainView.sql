-- =============================================
-- Author:		<OrBit Team：Joey>
-- Create date: <2009.4.21>
-- Description:	<获取Division的主视图>
-- =============================================
CREATE PROCEDURE [dbo].[DivisionMainView] 
@I_PKId char(12)=''					--主键>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	SELECT
		D.DivisionName ,
		D.DivisionDescription ,
		D.Secperson ,
		D.ServiceDivisionid ,
		PD.DivisionName AS Servicename ,
		D.MainPerson,
		D.CellIsMultiWareHouse
	FROM
		Division       D
	inner JOIN Factory F ON F.FactoryId = D.FactoryId
	Left join Division PD on D.ServiceDivisionid = PD.DivisionId
	WHERE
		D.DivisionId = @I_PKId

END

