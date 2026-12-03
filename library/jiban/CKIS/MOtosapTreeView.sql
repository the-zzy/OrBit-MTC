
-- =============================================
-- Author:		<administrator>
-- Create date: <09  1 2009  8:04AM>
-- Description:	为MO创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MOtosapTreeView]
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
@I_Parameter nvarchar(100)='',		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
@moname VARCHAR(10) =''
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	DECLARE @soname VARCHAR(30) =''
	DECLARE @PRODUCTID VARCHAR(12)=''
	DECLARE @PredictInStorageId VARCHAR(12)=''


	--SELECT  @I_ParentPKId,@I_Parameter,@moname
	
	--return 0
	



	

	IF ISNULL(@I_ParentPKId,'') <>''
	BEGIN
       SELECT @soname = b.soname,@PRODUCTID = b.ProductId,@PredictInStorageId = PredictInStorageId FROM Interface_MOInStorage a
	   LEFT JOIN mo b ON(b.moname = a.moname) WHERE a.Interface_MOInStorageId = @I_ParentPKId and a.ExecStatus = '2'

	   IF ISNULL(@soname,'') =''
	    SELECT @soname = soname,@PRODUCTID = ProductId FROM dbo.PredictInStorage WHERE PredictInStorageId = @PredictInStorageId

	   SELECT moid,moname AS '工单号',b.prdname AS '产品编码',MOQtyRequired AS '工单数量',MOQtyDone AS '已入数量',
	   (MOQtyRequired - ISNULL(MOQtyDone,0)) AS '可入数量',b.ProductDescription AS '产品描述'
	    FROM mo a  
		LEFT JOIN product b ON(b.productid = a.ProductId AND b.ProductId = @PRODUCTID) 
		INNER JOIN dbo.ProductType c ON(c.ProductTypeId = b.ProductTypeId )
	    WHERE soname = @soname  AND MOQtyRequired > ISNULL(MOQtyDone,0) AND c.ProductTypeName >= 'Z101' AND c.ProductTypeName <= 'Z199'
	end

	return 0
END
--SELECT * FROM Interface_MOInStorage WHERE moname = '1000000000'
--SELECT * FROM dbo.PredictInStorage WHERE PredictInStorageId = 'PTIS00000XYF'
--SELECT * FROM mo WHERE soname = '2010052724'