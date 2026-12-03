

-- =============================================
-- Author:		<Billy>
-- Create date: <2019.04.02>
-- Description:	<自制/外购板类型>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[BrazilPickingList_ViewList] 
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--SELECT @QueryParameter
  --  IF @QueryParameter =''
	 --  RETURN 0
	 SELECT a.MatIssueNo AS Pickinlistname,b.CustomerAbbr AS CustomerName,a.BrazilMatIssueId  FROM dbo.BrazilMatIssue a
	    INNER JOIN customer b ON b.CustomerId = a.CustomerId WHERE a.IssueFlag = 0 AND a.IsCancel = 0
	

END


--SELECT * FROM so WHERE SOid = 'SO0100000EGO'

