 
create PROCEDURE [dbo].[userworkshop_ViewList] ---得到设备的使用单位，AssetRegister元对象
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
 
 SELECT   WorkshopId, WorkshopNM AS userworkshop
FROM      Workshop 
				 
 
END

 




