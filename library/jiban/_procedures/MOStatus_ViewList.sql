

-- =============================================
-- Author:		<OrBit Team Bill>
-- Create date: <2008.8.8>
-- Description:	<获取MES单据状态清单>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[MOStatus_ViewList] 
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	 SELECT  ParameterId, ParameterValue as MOStatusId, isnull(ParameterValue +' '+ ParameterDescription,'') as MOStatus FROM dbo.SysParameter
	 where ParameterName='[Order Status]'

END


