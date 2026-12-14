
-- =============================================
-- Author:		<MTC m.h.y>
-- Create date: <2008.8.8>
-- Description:	<获取ProductRoot导航树>
-- Rev: 10.00
-- =============================================
CREATE PROCEDURE [dbo].[ProductVendorTreeView] 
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
	DECLARE @Vendorid VARCHAR(12)=''

	IF NOT EXISTS(SELECT TOP 1 1 FROM dbo.User_Vendor WITH(NOLOCK) WHERE UserId = @I_OrBitUserId)
	BEGIN
	  SELECT '没有定义自已的供应商' AS remark
       RETURN 0
	end
	--SELECT @Vendorid = vendorid FROM dbo.User_Vendor WITH(NOLOCK) WHERE User_VendorId = @I_ParentPKId

	if @I_PKId<>''
	begin
		SELECT b.POName,c.ItemSequence,d.prdname AS Productname,c.ItemQtyRequired,c.ItemQtyReceived,
		   c.ItemQtyRejected,c.ItemStartQty,b.ERPDate AS 计划日期 FROM dbo.User_Vendor a WITH(NOLOCK)
		   INNER JOIN po b WITH(NOLOCK) ON b.VendorId = a.Vendorid 
		   INNER JOIN poitem c WITH(NOLOCK) ON c.poid = b.poid AND c.POItemStatus ='交货未完成' AND c.ItemQtyRequired > ISNULL(c.ItemQtyReceived,0)
		   INNER JOIN product d WITH(NOLOCK)ON d.ProductId =c.productid 
		   WHERE  a.UserId = @I_OrBitUserId

		return 0
	END
    
	if @I_ParentPKId<>''
	begin
		SELECT b.POName,c.ItemSequence,d.prdname AS Productname,c.ItemQtyRequired,c.ItemQtyReceived,
		   c.ItemQtyRejected,c.ItemStartQty,b.ERPDate AS 计划日期,f.VendorDeliveryName,e.LineSequence,
		   e.ItemQtyDelivery,e.ItemQtyReceived,e.ItemQtyRejected,f.CreateDate  FROM dbo.User_Vendor a WITH(NOLOCK)
		   INNER JOIN po b WITH(NOLOCK) ON b.VendorId = a.Vendorid 
		   INNER JOIN poitem c WITH(NOLOCK) ON c.poid = b.poid AND c.POItemStatus ='交货未完成'  AND c.ItemQtyRequired > ISNULL(c.ItemQtyReceived,0)
		   LEFT JOIN dbo.VendorDeliveryitem e ON e.POItemId = c.POItemId 
		   LEFT JOIN dbo.VendorDelivery f ON f.VendorDeliveryId = e.VendorDeliveryId
		   INNER JOIN product d WITH(NOLOCK)ON d.ProductId =c.productid 
		   WHERE  a.UserId = @I_OrBitUserId

		return 0
	end

	SELECT b.POName,c.ItemSequence,d.prdname AS Productname,c.ItemQtyRequired,c.ItemQtyReceived,
		   c.ItemQtyRejected,c.ItemStartQty,b.ERPDate AS 计划日期 FROM dbo.User_Vendor a WITH(NOLOCK)
		   INNER JOIN po b WITH(NOLOCK) ON b.VendorId = a.Vendorid 
		   INNER JOIN poitem c WITH(NOLOCK) ON c.poid = b.poid AND c.POItemStatus ='交货未完成'  AND c.ItemQtyRequired > ISNULL(c.ItemQtyReceived,0)
		   INNER JOIN product d WITH(NOLOCK)ON d.ProductId =c.productid 
		   WHERE  a.UserId = @I_OrBitUserId
	return 0

END





