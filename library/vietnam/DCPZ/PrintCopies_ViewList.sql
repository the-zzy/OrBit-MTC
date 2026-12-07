
-- =============================================
-- Author:		<OBit Team benson>
-- Create date: <2015.12.07>
-- Description:	<打印份数>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[PrintCopies_ViewList] 
@QueryParameter nvarchar(100)=''

AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
	--为工单只显示出自制件以及外协件
	select '0' as PrintCopies
	union all
	select '1' as PrintCopies
	union all
	select '2' as PrintCopies
	union all
	select '3' as PrintCopies
	union all
	select '4' as PrintCopies
	union all
	select '5' as PrintCopies

	return 0
 
END



