 
 
CREATE PROCEDURE  [dbo].[PrintCheckBoxOrderDoMethod]  ---打印设备验货单
 
@I_Sender nvarchar(200)='', --客户端执行按钮
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_IsNewRow bit = 0 output,				--向客户端报告是否是新行
@I_ExceptionFieldName nvarchar(100)='' output, --向客户端报告引起冲突的字段
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKId char(12) = '',				--主键事务
@I_SourcePKId char(12)='',			--执行拷贝时传入的源主键  
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)=''			--插件参数
 
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
--- EquipmentName
 ---TypeNumber
 SELECT   Product.ProductDescription AS EquipmentName, Product.ProductDescription_1 AS TypeNumber,  CheckOutOfTheBox.Manufacturer, CheckOutOfTheBox.ManufacturingNumber, 
                CONVERT(NVARCHAR(10), CheckOutOfTheBox.DateOfProduction, 120) AS DateOfProduction, 
                CheckOutOfTheBox.MainSpec, CONVERT(NVARCHAR(10), CheckOutOfTheBox.FactoryDate, 120) AS FactoryDate, 
                CONVERT(NVARCHAR(10), CheckOutOfTheBox.OpeningDate, 120) AS OpeningDate, CheckOutOfTheBox.CheckSection1, 
                CheckOutOfTheBox.CheckSectionRemark1, CheckOutOfTheBox.CheckSection2, 
                CheckOutOfTheBox.CheckSectionRemark2, CheckOutOfTheBox.CheckSection3, 
                CheckOutOfTheBox.CheckSectionRemark3, CheckOutOfTheBox.CheckSection4, 
                CheckOutOfTheBox.CheckSectionRemark4, CheckOutOfTheBox.CheckSection5, 
                CheckOutOfTheBox.CheckSectionRemark5, CheckOutOfTheBox.DataName, CheckOutOfTheBox.Conclusion,CheckOutOfTheBox.CheckOutOfTheBoxSN
               
FROM      ProductRoot INNER JOIN
                Product ON ProductRoot.ProductRootId = Product.ProductRootId INNER JOIN
                CheckOutOfTheBox ON Product.ProductId = CheckOutOfTheBox.CheckOutOfEquipmentId WHERE  CheckOutOfTheBoxid=@I_PKId
  RETURN 0
END

















