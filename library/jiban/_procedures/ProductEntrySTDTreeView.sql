-- =============================================
-- Author:		<HUALEI02>
-- Create date: <06 18 2020  3:23PM>
-- Description:	为ProductEntrySTD创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductEntrySTDTreeView]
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

	--获取登陆用户的工厂和部门
	declare @FactoryId char(12),@DivisionId char(12)
	Select 
	@FactoryId=FactoryId,
	@DivisionId=DivisionId 
	from SysUser  where UserId=@I_OrBitUserId

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
			SELECT  
				  ProductEntrySTDId,
				  ProductEntryName,
				  BillStates + ' '+BillStatesDescription AS ProductEntryStates,
				  ProductEntryStates,
				  ProductEntryType,
				  PESTD.VendorId,
				  VendorName +''+VendorDescription AS '供应商', 
				  PESTD. VendorDeliveryId,
				  VendorDeliveryName,
				  PESTD.FactoryId,
				  FactoryName +'' + FactoryDescription  AS '工厂',
				  TRXTypeId,
				  PESTD.ApproveUserId,
				  dbo.SysUser.UserName AS ApproveUser, 
				  PESTD.ApproveDate,
				  PESTD.ModifyDate,
				  PESTD.CreateUserId,
				  SY.UserName AS CreateUser,
				  PESTD.CreateDate,
				  ProveNumber,
				  ProveYear,
				  IsOK,
				  IsCompete
			FROM        ProductEntrySTD	   PESTD
			left join  dbo.Vendor on PESTD.VendorId = dbo.Vendor.VendorId
			left join dbo.VendorDelivery on PESTD.VendorDeliveryId = VendorDelivery.VendorDeliveryId
			left join dbo.Factory on PESTD.FactoryId = Factory.FactoryId
			left join dbo.SysUser on PESTD.ApproveUserId = SysUser.UserId
			left join dbo.SysUser sy on  PESTD.CreateUserId= sy.UserId
			INNER JOIN ( SELECT BillStates.BillStatesId,BillStates.BillStates,BillStates.BillStatesDescription FROM Bill
			  INNER  JOIN BillStates ON Bill.BillId = BillStates.BillId
		             WHERE Bill.BillName = N'ProductEntry')   AS BillState ON PESTD.ProductEntryStates = BillState.BillStates
			where ProductEntrySTDId=@I_PKId
			and SY.USERID =  @I_OrBitUserId
			return 0
	end
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			--if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			--begin
			--	set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
			--	SELECT   COUNT(*) AS CountId
			--			FROM      dbo.ProductEntrySTD INNER JOIN
			--			dbo.WorkflowStep ON dbo.ProductEntrySTD.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.ProductEntrySTD.WorkflowStepId =@I_Parameter 
			--	return 0
			--end
			
			--if ltrim(@I_Parameter)<>''
			--begin
			--	SELECT  * 
			--			FROM         dbo.ProductEntrySTD INNER JOIN
			--			  dbo.WorkflowStep ON dbo.ProductEntrySTD.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			  dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.ProductEntrySTD.WorkflowStepId =@I_Parameter			
			--	return 0
			--end 
	


			--向前台返回所有的数据时执行
			SELECT  
				  ProductEntrySTDId,
				  ProductEntryName,
				  --ProductEntryDescription,
				  BillStates + ' '+BillStatesDescription AS ProductEntryStates,
				  ProductEntryType,
				  PESTD.VendorId,
				  VendorName +''+VendorDescription AS '供应商', 
				  PESTD. VendorDeliveryId,
				  VendorDeliveryName,
				  PESTD.FactoryId,
				  FactoryName +'' + FactoryDescription  AS '工厂',
				  TRXTypeId,
				  PESTD.ApproveUserId,
				  dbo.SysUser.UserName AS ApproveUser, 
				  PESTD.ApproveDate,
				  PESTD.ModifyDate,
				  PESTD.CreateUserId,
				  SY.UserName AS CreateUser,
				  PESTD.CreateDate,
				  ProveNumber,
				  ProveYear,
				  IsOK,
				  IsCompete
			FROM        ProductEntrySTD	   PESTD
			left join  dbo.Vendor on PESTD.VendorId = dbo.Vendor.VendorId
			left join dbo.VendorDelivery on PESTD.VendorDeliveryId = VendorDelivery.VendorDeliveryId
			left join dbo.Factory on PESTD.FactoryId = Factory.FactoryId
			left join dbo.SysUser on PESTD.ApproveUserId = SysUser.UserId
			left join dbo.SysUser sy on  PESTD.CreateUserId= sy.UserId
			INNER JOIN ( SELECT BillStates.BillStatesId,BillStates.BillStates,BillStates.BillStatesDescription FROM Bill
			INNER  JOIN BillStates ON Bill.BillId = BillStates.BillId
		             WHERE Bill.BillName = N'ProductEntry')   AS BillState ON PESTD.ProductEntryStates = BillState.BillStates
	     	--WHERE 	PESTD.FactoryId=@FactoryId
	      -- and (PESTD.DivisionId=@DivisionId )
			return 0

	
			
END
