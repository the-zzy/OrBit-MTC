


-- =============================================
-- Author:		<billy>
-- Create date: <2019.12.30>
-- Description:	<客户供应商维护Vendor的导航树>
-- Rev: 10.00
-- =============================================
CREATE PROCEDURE [dbo].[CustomerVendorTreeView]
@I_PlugInCommand varchar(5)='',			--插件命令
@I_OrBitUserId char(12)='',				--用户ID
@I_OrBitUserName nvarchar(100)='',		--用户名
@I_ResourceId	char(12)='',			--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',		--资源名
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_PKId char(12)='',					--主键
@I_ParentPKId char(12)='',				--用于过滤的上级主键
@I_Parameter nvarchar(100)=''			--插件参数
--以上变量为服务固定参数，必须在每一个TreeView过程中进行定义。>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
	if @I_PKId<>''
	begin
	    SELECT     
			Vendor.VendorId,
			Vendor.VendorName,
			Vendor.VendorAbbr,
			Vendor.VendorDescription,
			Vendor.DeleteFlag
	    FROM         Vendor
	    WHERE     (VendorId = @I_PKId)
		ORDER BY VendorName

		return 0
	end

	---VendorType=1 客户供应商
	SELECT     
		VendorId,
		VendorName,
		VendorAbbr,
		VendorDescription,
		UserPassword,
		DeleteFlag
	FROM         Vendor
	 WHERE ISNUMERIC(VendorName) = 0  AND IsVendor = 1 and VendorType=1
	ORDER BY Vendorabbr 

	return 0
END


