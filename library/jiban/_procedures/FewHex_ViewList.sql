


-- =============================================
-- Author:		<OrBit Team benson>
-- Create date: <2016.08.24>
-- Description:	<取得所有UserCode中的订单字段进制>
-- Rev:1.00
-- =============================================
Create PROCEDURE [dbo].[FewHex_ViewList] 
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	SELECT UserCode.UserCodeName as FewHex, UserCode.UserCodeDescription as FexHexDesc
	FROM         UserCode 
	where UserCode.ParentUserCodeId='URC1000000VC'
	ORDER BY UserCode.UserCodeName

END



