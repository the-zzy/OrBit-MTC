-- =============================================
-- Author:		<Alick>
-- Create date: <2020 07 25 >
-- Description:	显示物料库位
-- Revision: 1.00
-- Update comment:
-- =============================================
CREATE PROCEDURE [dbo].[VDItemLotCellTreeView]
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKId char(12) ='',				--主键
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)=''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN

     SET NOCOUNT ON;
	 SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	declare @UFactoryId char(12),@UDivisionId char(12)
	Select @UFactoryId=FactoryId,@UDivisionId=DivisionId from SysUser  where UserId=@I_OrBitUserId

	 IF ISNULL(@I_ParentPKId, '') = ''
	 BEGIN
	 SELECT 
		 DISTINCT
			 VDIL.CellId,
			 cell.CellName
	  FROM VendorDelivery VD
		inner join VendorDeliveryItem VDI (nolock) on VDI.VendorDeliveryId = VD.VendorDeliveryId
		inner join VendorDeliveryItemLot VDIL (nolock) on VDIL.VendorDeliveryItemId = VDI.VendorDeliveryItemId
		INNER join cell(nolock) on Cell.CellId = VDIL.CellID
		inner join IQCCheckinLot (nolock) on VDI.VendorDeliveryItemId=IQCCheckinLot.VendorDeliveryItemId
	 WHERE  VDI.VendorDeliveryITEMId = @I_ParentPKId
	 RETURN 0
	 END

	 IF ISNULL(@I_PKId, '') = ''
	 BEGIN
	 SELECT 
		 DISTINCT
			 VDIL.CellId,
			 cell.CellName
	  FROM VendorDelivery VD
		inner join VendorDeliveryItem VDI (nolock) on VDI.VendorDeliveryId = VD.VendorDeliveryId
		inner join VendorDeliveryItemLot VDIL (nolock) on VDIL.VendorDeliveryItemId = VDI.VendorDeliveryItemId
		INNER join cell(nolock) on Cell.CellId = VDIL.CellID
		inner join IQCCheckinLot (nolock) on VDI.VendorDeliveryItemId=IQCCheckinLot.VendorDeliveryItemId
	 WHERE  VDIL.VendorDeliveryItemLotId = @I_PKId
	 RETURN 0
	 END
	 

	  SELECT 
		 DISTINCT
			 VDIL.CellId,
			 cell.CellName
	  FROM VendorDelivery VD
		inner join VendorDeliveryItem VDI (nolock) on VDI.VendorDeliveryId = VD.VendorDeliveryId
		inner join VendorDeliveryItemLot VDIL (nolock) on VDIL.VendorDeliveryItemId = VDI.VendorDeliveryItemId
		INNER join cell(nolock) on Cell.CellId = VDIL.CellID
		inner join IQCCheckinLot (nolock) on VDI.VendorDeliveryItemId=IQCCheckinLot.VendorDeliveryItemId
      where VD.FactoryId=@UFactoryId
	  And
		IsNull (VDIL.CellID, '') <> ''
	And VDI.ItemQtyReceived>0
	And VDIL.IsConfirm=0
	ANd IQCCheckinLot.IsSAP=1
	And IQCCheckinLot.CreateDate >= GETDATE () - 90
	  

   RETURN 0

END


