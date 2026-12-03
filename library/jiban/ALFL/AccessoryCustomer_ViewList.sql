

-- =============================================
-- Author:		<Wang AL>
-- Create date: <2019.03.12>
-- Description:	<获取Customer清单>
-- Rev:1.00
-- =============================================
CREATE  PROCEDURE [dbo].[AccessoryCustomer_ViewList] 
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED	
	
	SELECT     CustomerId, CustomerName, CustomerAbbr
	FROM         Customer(NOLOCK)
	ORDER BY CustomerId

	return 0

END




