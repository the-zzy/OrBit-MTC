 
create PROCEDURE [dbo].[FromWorkshopName_ViewList] ----得到车间 元对象EquipmentMove使用
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
 
 SELECT WorkshopId AS FromWorkshopId,WorkshopNM AS FromWorkshopName FROM dbo.Workshop 
			 
	 
END


