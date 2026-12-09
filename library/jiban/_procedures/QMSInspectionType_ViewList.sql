-- =============================================
-- Author:		<1002873>
-- Create Date: <2023.07.28>
-- Description:	<巡检类型列表>
-- Rev:1.00 
-- =============================================
CREATE PROCEDURE [dbo].[QMSInspectionType_ViewList] 
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED	

	SELECT DISTINCT InspectionType
	FROM dbo.InspectionConfig
	
	
END




