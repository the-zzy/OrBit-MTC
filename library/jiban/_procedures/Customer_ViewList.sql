

-- =============================================
-- Author:		<OBit Team  H.R.>
-- Create date: <2008.8.8>
-- Description:	<获取Customer清单>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[Customer_ViewList] 
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED	
	
	SELECT     CustomerId,CustomerName AS KUNNR, (isnull(CustomerAbbr,'') +'/'+ISNULL(CustomerName,'')  ) AS CustomerName
	FROM         Customer(NOLOCK)
	ORDER BY CustomerId

	return 0

END

