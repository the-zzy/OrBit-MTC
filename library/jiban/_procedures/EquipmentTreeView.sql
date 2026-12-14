 
-- =============================================
-- Author:		<administrator>
-- Create date: <05 11 2010 10:51AM>
-- Description:	为Equipment创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[EquipmentTreeView]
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
	-- This Stored Procedure is created by OrBit-MetaObject engine	
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView
	if @I_PKId<>''
	begin
 
SELECT   Equipment.EquipmentId, Equipment.FixedAssetNumber, ProductRoot.ProductName AS '设备代码' , 
                Equipment.EquipmentNumber, Product.ProductDescription AS EquipmentName, 
                Product.ProductDescription_1 AS EquipmentTypeNO, UserCode.UserCodeName AS EquipmentStatus, 
                Equipment.EquipmentLocation, Equipment.Vendor, Equipment.WarrantyEndDate, Equipment.ResponsibilityUser
FROM      UserCode RIGHT OUTER JOIN
                Equipment INNER JOIN
                ProductRoot INNER JOIN
                Product ON ProductRoot.ProductRootId = Product.ProductRootId ON 
                Equipment.EquipmentNOId = Product.ProductId INNER JOIN
                ProductFamily ON ProductRoot.ProductFamilyId = ProductFamily.ProductFamilyId LEFT OUTER JOIN
                REGEquipment ON Equipment.REGEquipmentId = REGEquipment.REGEquipmentId LEFT OUTER JOIN
                Workshop ON Equipment.WorkshopId = Workshop.WorkshopId ON 
                UserCode.UserCodeId = Equipment.EquipmentStatusId LEFT OUTER JOIN
                UserCode AS UserCode_1 ON Equipment.EquipmentTypeId = UserCode_1.UserCodeId
              WHERE EquipmentId=@I_PKId
			return 0
	end
			SELECT   Equipment.EquipmentId, Equipment.FixedAssetNumber, ProductRoot.ProductName AS '设备代码', 
                Equipment.EquipmentNumber, Product.ProductDescription AS EquipmentName, 
                Product.ProductDescription_1 AS EquipmentTypeNO, UserCode.UserCodeName AS EquipmentStatus, 
                Equipment.EquipmentLocation, Equipment.Vendor, Equipment.WarrantyEndDate, Equipment.ResponsibilityUser
FROM      UserCode RIGHT OUTER JOIN
                Equipment INNER JOIN
                ProductRoot INNER JOIN
                Product ON ProductRoot.ProductRootId = Product.ProductRootId ON 
                Equipment.EquipmentNOId = Product.ProductId INNER JOIN
                ProductFamily ON ProductRoot.ProductFamilyId = ProductFamily.ProductFamilyId LEFT OUTER JOIN
                REGEquipment ON Equipment.REGEquipmentId = REGEquipment.REGEquipmentId LEFT OUTER JOIN
                Workshop ON Equipment.WorkshopId = Workshop.WorkshopId ON 
                UserCode.UserCodeId = Equipment.EquipmentStatusId LEFT OUTER JOIN
                UserCode AS UserCode_1 ON Equipment.EquipmentTypeId = UserCode_1.UserCodeId
              WHERE 
                ProductFamily.TotalTypeId='URC1000000MV' AND  equipment.IsAvalid =1

				
			return 0
END