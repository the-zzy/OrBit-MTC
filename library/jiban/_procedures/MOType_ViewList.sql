

-- =============================================
-- Author:		<OBit Team  H.R.>
-- Create date: <2008.8.8>
-- Description:	<为元字段获取Product清单>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[MOType_ViewList] 
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	SELECT UsercodeId as MOTypeId,UsercodeName as MOType
	FROM         Usercode 
    where ParentUsercodeid='URC1000000DR'
END


