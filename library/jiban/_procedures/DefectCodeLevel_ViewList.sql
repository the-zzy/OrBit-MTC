
-- =============================================
-- Author:		<OBit Team phoenix>
-- Create date: <2016.3.28>
-- Description:	<获取不良等级>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[DefectCodeLevel_ViewList] 
@QueryParameter nvarchar(100)=''

AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
	select usercodeid as DefectLevelId,usercodename as DefectlevelName,UserCodeDescription as DefectLevelDescription from UserCode where ParentUserCodeId='URC1000000OE'
 
END


