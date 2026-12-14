
-- =============================================
-- Author:		<OBit Team benson>
-- Create date: <2015.12.04>
-- Description:	<获取不良代码类别>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[DefectCodeType_ViewList] 
@QueryParameter nvarchar(100)=''

AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
	select usercodeid as DefectTypeId,usercodename as DefectTypeName,UserCodeDescription as DefectTypeDescription from UserCode 
	where ParentUserCodeId IN ('URC1000000OD','URC1000000SH','URC1000000SG')		--基板，AV，TV不良代码类别
 
END


