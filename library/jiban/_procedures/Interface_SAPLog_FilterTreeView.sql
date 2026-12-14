
-- =============================================
-- Author:		<hualei01>
-- Create date: <01 10 2022 10:11AM>
-- Description:	为Interface_SAPLog_Filter创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[Interface_SAPLog_FilterTreeView]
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


	DECLARE @StockListId CHAR(12) = @I_ParentPKId
	DECLARE @StockListName NVARCHAR(50) = ''

	SELECT
		@StockListName = StockList.StockListName	
	FROM dbo.StockList
	WHERE StockList.StockListId = @StockListId


	IF ISNULL(@I_ParentPKId,'')<>''
	BEGIN
		SELECT 
			Interface_SAPLog_Filter.Interface_SAPLog_FilterId ,
			Interface_SAPLog_Filter.BillNumber AS StockListName ,
			Interface_SAPLog_Filter.MOItemId ,
			Interface_SAPLog_Filter.MOName ,
			Interface_SAPLog_Filter.ProductId ,
			Interface_SAPLog_Filter.ProductName ,
			Interface_SAPLog_Filter.InterfaceMsg ,
			CONVERT(NVARCHAR(50),Interface_SAPLog_Filter.CreateDate,120) AS CreateDate
		FROM        Interface_SAPLog_Filter
		INNER JOIN dbo.StockList ON Interface_SAPLog_Filter.BillNumber = StockList.StockListName
		where Interface_SAPLog_Filter.BillNumber = @StockListName
		ORDER BY Interface_SAPLog_Filter.CreateDate
		return 0

	end

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
			SELECT 
				Interface_SAPLog_Filter.Interface_SAPLog_FilterId ,
				Interface_SAPLog_Filter.BillNumber AS StockListName ,
				Interface_SAPLog_Filter.MOItemId ,
				Interface_SAPLog_Filter.MOName ,
				Interface_SAPLog_Filter.ProductId ,
				Interface_SAPLog_Filter.ProductName ,
				Interface_SAPLog_Filter.InterfaceMsg ,
				CONVERT(NVARCHAR(50),Interface_SAPLog_Filter.CreateDate,120) AS CreateDate
			FROM        Interface_SAPLog_Filter
			INNER JOIN dbo.StockList ON Interface_SAPLog_Filter.BillNumber = StockList.StockListName
			where Interface_SAPLog_FilterId=@I_PKId 
			AND Interface_SAPLog_Filter.BillNumber = @StockListName
			ORDER BY Interface_SAPLog_Filter.CreateDate
			return 0
	end
		 
			
			--向前台返回所有的数据时执行
			SELECT     *
			FROM        Interface_SAPLog_Filter
			return 0
END