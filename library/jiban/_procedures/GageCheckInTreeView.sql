 
 
CREATE PROCEDURE [dbo].[GageCheckInTreeView]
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
	IF @I_ParentPKId<>''
	BEGIN 
			SELECT   GageCheckIn.GageCheckInId, GageCheckIn.GageCheckId, GageCheckIn.GageCode, ProductRoot.ProductName AS type, 
                Product.ProductDescription AS GageName,Product.ProductDescription_1 AS GageModel, ProductFamily.ProductFamilyName AS GageType, 
                GageCheckIn.LeaFaNum, GageCheckIn.Maker, GageCheckIn.ABCtype, GageCheckIn.AssetsType, 
                GageCheckIn.AssetsNum, GageCheckIn.BuyDate, GageCheckIn.Price, GageCheckIn.Remark, 
                Product.ProductId AS GageTypeId, UOM.UOMName AS unit
FROM      ProductRoot INNER JOIN
                Product ON ProductRoot.ProductRootId = Product.ProductRootId INNER JOIN
                ProductFamily ON ProductRoot.ProductFamilyId = ProductFamily.ProductFamilyId LEFT OUTER JOIN
                UOM ON Product.UsageUOMId = UOM.UOMId LEFT OUTER JOIN
                GageCheckIn ON Product.ProductId = GageCheckIn.GageTypeId
			WHERE GageCheckId=@I_ParentPKId  and IsDelete=0
			RETURN 0 
	END
	
	if @I_PKId<>''
	begin
			SELECT   GageCheckIn.GageCheckInId, GageCheckIn.GageCheckId, GageCheckIn.GageCode, ProductRoot.ProductName AS type, 
                Product.ProductDescription AS GageName,Product.ProductDescription_1 AS GageModel, ProductFamily.ProductFamilyName AS GageType,
                GageCheckIn.LeaFaNum, GageCheckIn.Maker, GageCheckIn.ABCtype, GageCheckIn.AssetsType, 
                GageCheckIn.AssetsNum, GageCheckIn.BuyDate, GageCheckIn.Price, GageCheckIn.Remark, 
                Product.ProductId AS GageTypeId, UOM.UOMName AS unit
FROM      ProductRoot INNER JOIN
                Product ON ProductRoot.ProductRootId = Product.ProductRootId INNER JOIN
                ProductFamily ON ProductRoot.ProductFamilyId = ProductFamily.ProductFamilyId LEFT OUTER JOIN
                UOM ON Product.UsageUOMId = UOM.UOMId LEFT OUTER JOIN
                GageCheckIn ON Product.ProductId = GageCheckIn.GageTypeId
			where GageCheckInId=@I_PKId and IsDelete=0
			
			return 0
	end
	 
END





