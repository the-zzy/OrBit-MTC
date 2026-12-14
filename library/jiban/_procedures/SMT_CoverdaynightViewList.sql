
-- =============================================
-- Author:		<OrBit LZW>
-- Create Date: <2020.3.24>
-- Description:	<班次选择>
-- Rev:1.00 
-- =============================================
create PROCEDURE [dbo].[SMT_CoverdaynightViewList] 
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
	--if ISNUll (@QueryParameter,'')='1001'
	--begin
	--	select '外箱' as SNType
	--	union all
	--	select '栈板' as SNType
	--end
	--if ISNUll (@QueryParameter,'')='1001'
	--begin
	--	select '成品' as SNType
	--	union all
	--	select '栈板' as SNType
	--end
	select '夜班' as workingtime
	union all
	select '白班' as workingtime

	

	return 0
 
END