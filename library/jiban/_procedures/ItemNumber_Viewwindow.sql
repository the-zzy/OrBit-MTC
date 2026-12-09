-- =============================================
-- Author:		<OBit Team >
-- Create date: <2020>
-- Description:	<获取LightControl>
-- =============================================
CREATE PROCEDURE [dbo].[ItemNumber_Viewwindow]
@I_PlugInCommand varchar(5)='',		--插件命令
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKId char(12)='',				--主键ID
@I_ParentPKId char(12)='',			--父元对象主键ID
@QueryParameter nvarchar(100)=''
AS
BEGIN

    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

	--获取登陆用户的工厂和部门
	declare @FactoryId char(12),@DivisionId char(12)
	Select @FactoryId=FactoryId,@DivisionId=DivisionId from SysUser  where UserId=@I_OrBitUserId

	declare @IsMobileCell bit

	If IsNull(@I_PKId,'')<>''
		Select @IsMobileCell=IsMobileCell from cell where CellId=@I_PKId

	if @IsMobileCell is null
		Select
			LightControlItem.LightControlItemId,
			LightControlItem.ItemNumber,
			LightControlBarCode,
			IPAddress,
			Port
		from LightControlItem
		inner join LightControl on LightControl.LightControlID = LightControlItem.LightControlId
		where FactoryId=@FactoryId
	else
		Select
			LightControlItem.LightControlItemId,
			LightControlItem.ItemNumber,
			LightControlBarCode,
			IPAddress,
			Port
		from LightControlItem
		inner join LightControl on LightControl.LightControlID = LightControlItem.LightControlId
		where FactoryId=@FactoryId
		And IsMobile=@IsMobileCell
	       
    RETURN 0
	 
END;



