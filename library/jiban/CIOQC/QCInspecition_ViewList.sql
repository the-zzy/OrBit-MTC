


-- =============================================
-- Author:		<OBit Team benson>
-- Create date: <2016.03.23>
-- Description:	<Yes Or NO>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[QCInspecition_ViewList] 
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	select 'TV'as 'OrderType'
	union all
	select 'AV'as 'OrderType'
	union all
	SELECT 'SKD'as 'OrderType'
	
	
	return 0

END




