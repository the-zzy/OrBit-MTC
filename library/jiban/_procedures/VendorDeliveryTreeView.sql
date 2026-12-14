
-- =============================================
-- Author:		<terry>
-- Create date: <02 28 2012  9:53AM>
-- Description:	为VendorDelivery创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[VendorDeliveryTreeView]
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_LanguageId char(1)='1',			--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_FiltCondition NVARCHAR(max)='',	--过滤条件表达式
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

	--获取登陆用户的工厂和部门
	declare @UFactoryId char(12)
	declare @UDivisionId char(12)
	Select @UFactoryId=FactoryId,@UDivisionId=DivisionId from SysUser  where UserId=@I_OrBitUserId

	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView
	--获取登陆用户的工厂和部门
	declare @FactoryId char(12),@DivisionId char(12)
	declare @IsVendorUser bit=0
	Select @FactoryId=FactoryId,@DivisionId=DivisionId,@IsVendorUser=IsVendorUser from SysUser  where UserId=@I_OrBitUserId

	if @I_PKId<>''
	begin
		if @IsVendorUser=1
		BEGIN
			SELECT
				VendorDeliveryId ,
				VendorDeliveryName ,
				VendorDeliveryStatus,
				VendorDeliveryType,
				Vendor.VendorName,
				VendorDelivery.CreateDate
			FROM VendorDelivery
			INNER JOIN Vendor ON VendorDelivery.VendorId = Vendor.VendorId
			INNER JOIN Vendor_User ON Vendor.VendorId = Vendor_User.VendorId
			WHERE
				 VendorDeliveryId = @I_PKId
			And VendorDeliveryType = 'VD'
			AND Vendor_User.UserId = @I_OrBitUserId
			And VendorDelivery.CreateDate>getdate()-30
			ORDER by
				VendorDelivery.CreateDate DESC
			return 0
		end

		SELECT
			VendorDeliveryId ,
			VendorDeliveryName ,
			VendorDeliveryStatus,
			case 
			when IsSRM=1 and VendorDeliveryType<>'B102' then '国内交货'
			when IsSRM=1 and VendorDeliveryType='B102' then '港车入库'
			else '客供/免费' end as VendorDeliveryType,
			Vendor.VendorName,
			VendorDelivery.CreateDate
		FROM VendorDelivery
		Left JOIN Vendor ON VendorDelivery.VendorId = Vendor.VendorId
		WHERE
				VendorDeliveryId = @I_PKId
		And VendorDelivery.FactoryId=@FactoryId
		And VendorDelivery.CreateDate>getdate()-30
		ORDER by
			VendorDelivery.CreateDate DESC

		return 0
	end
	
	if @IsVendorUser=1
	BEGIN
		SELECT
			VendorDeliveryId ,
			VendorDeliveryName ,
			VendorDeliveryStatus,
			VendorDeliveryType,
			Vendor.VendorName,
			VendorDelivery.CreateDate
		FROM VendorDelivery
		INNER JOIN Vendor ON VendorDelivery.VendorId = Vendor.VendorId
		INNER JOIN Vendor_User ON Vendor.VendorId = Vendor_User.VendorId
		WHERE
				VendorDeliveryType = 'VD'
		AND Vendor_User.UserId = @I_OrBitUserId
		And VendorDelivery.CreateDate>getdate()-30
		ORDER by
			VendorDelivery.CreateDate DESC

		return 0
	end

	SELECT
		VendorDeliveryId ,
		VendorDeliveryName ,
		VendorDeliveryStatus,
		case 
		when IsSRM=1 and VendorDeliveryType<>'B102' then '国内交货'
		when IsSRM=1 and VendorDeliveryType='B102' then '港车入库'
		else '客供/免费' end as VendorDeliveryType,
		Vendor.VendorName,
		VendorDelivery.CreateDate
	FROM VendorDelivery
	Left JOIN Vendor ON VendorDelivery.VendorId = Vendor.VendorId
	WHERE
			(VendorDelivery.FactoryId=@FactoryId
	And 
	VendorDelivery.CreateDate>getdate()-30)
	ORDER by
		VendorDelivery.CreateDate DESC

	return 0

END

