
-- =============================================
-- Author:		<billy>
-- Create date: <2018.09.13>
-- Description:	基板盘点树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[StocktakePdFGTreeView]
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

	DECLARE @InventoryCheckNo VARCHAR(20)='';

	DECLARE @InventoryCheck TABLE
	(InventoryCheckNo VARCHAR(20),
	InventoryCheckId CHAR(12),
	StockNum VARCHAR(500),
	lgort VARCHAR(100))

	DECLARE @TempInventoryCheck TABLE
	(InventoryCheckNo VARCHAR(20),
	InventoryCheckId CHAR(12),
	StockNum VARCHAR(500),
	lgort VARCHAR(100))

	DECLARE @InventoryCheckLgort TABLE
	(InventoryCheckNo VARCHAR(20),
	lgort VARCHAR(100))

	DECLARE @InventoryCheckStockNum TABLE
	(InventoryCheckNo VARCHAR(20),
	StockNum VARCHAR(500))

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
	INSERT INTO @InventoryCheck ( InventoryCheckNo ,InventoryCheckId)
	SELECT a.InventoryCheckNo,MAX(a.InventoryCheckId) FROM dbo.InventoryCheck a
	WHERE a.InventoryCheckId=@I_PKId 
	GROUP BY a.InventoryCheckNo

	INSERT INTO @TempInventoryCheck ( InventoryCheckNo, InventoryCheckId, StockNum, lgort )
	SELECT a.InventoryCheckNo,a.InventoryCheckId,a.znum,a.lgort FROM dbo.InventoryCheck a
	INNER JOIN @InventoryCheck b ON b.InventoryCheckNo = a.InventoryCheckNo

	INSERT INTO @InventoryCheckStockNum ( InventoryCheckNo, StockNum )
	SELECT  InventoryCheckNo ,
        STUFF(( SELECT  ',' + StockNum
                FROM    @TempInventoryCheck
                WHERE   InventoryCheckNo = a.InventoryCheckNo
              FOR
                XML PATH('')
              ), 1, 1, '') AS value
		FROM    @TempInventoryCheck a
		GROUP BY a.InventoryCheckNo

	INSERT INTO @InventoryCheckLgort ( InventoryCheckNo, lgort )
	SELECT  InventoryCheckNo ,
        STUFF(( SELECT  ',' + lgort
                FROM    @TempInventoryCheck
                WHERE   InventoryCheckNo = a.InventoryCheckNo
              FOR
                XML PATH('')
              ), 1, 1, '') AS value
		FROM    @TempInventoryCheck a
		GROUP BY a.InventoryCheckNo

	SELECT a.InventoryCheckId,a.InventoryCheckNo,[@InventoryCheckLgort].lgort,[@InventoryCheckStockNum].StockNum ,
	zuser AS '创建账号',CreateDate
	FROM dbo.InventoryCheck a
	INNER JOIN @InventoryCheck ON [@InventoryCheck].InventoryCheckId = a.InventoryCheckId
	INNER JOIN @InventoryCheckLgort ON [@InventoryCheckLgort].InventoryCheckNo = [@InventoryCheck].InventoryCheckNo
	INNER JOIN @InventoryCheckStockNum ON [@InventoryCheckStockNum].InventoryCheckNo = [@InventoryCheck].InventoryCheckNo
	end

            

	--取单行
	INSERT INTO @InventoryCheck ( InventoryCheckNo ,InventoryCheckId)
	SELECT a.InventoryCheckNo,MAX(a.InventoryCheckId) FROM dbo.InventoryCheck a
	WHERE zstatu='1'  
	GROUP BY a.InventoryCheckNo

	INSERT INTO @TempInventoryCheck ( InventoryCheckNo, InventoryCheckId, StockNum, lgort )
	SELECT a.InventoryCheckNo,a.InventoryCheckId,a.znum,a.lgort FROM dbo.InventoryCheck a
	INNER JOIN @InventoryCheck b ON b.InventoryCheckNo = a.InventoryCheckNo
	WHERE a.zstatu='1'

	INSERT INTO @InventoryCheckStockNum ( InventoryCheckNo, StockNum )
	SELECT  InventoryCheckNo ,
        STUFF(( SELECT  ',' + StockNum
                FROM    @TempInventoryCheck
                WHERE   InventoryCheckNo = a.InventoryCheckNo
              FOR
                XML PATH('')
              ), 1, 1, '') AS value
		FROM    @TempInventoryCheck a
		GROUP BY a.InventoryCheckNo

	INSERT INTO @InventoryCheckLgort ( InventoryCheckNo, lgort )
	SELECT  InventoryCheckNo ,
        STUFF(( SELECT  ',' + lgort
                FROM    @TempInventoryCheck
                WHERE   InventoryCheckNo = a.InventoryCheckNo
              FOR
                XML PATH('')
              ), 1, 1, '') AS value
		FROM    @TempInventoryCheck a
		GROUP BY a.InventoryCheckNo

	SELECT a.InventoryCheckId,a.InventoryCheckNo,[@InventoryCheckLgort].lgort,[@InventoryCheckStockNum].StockNum ,
	zuser AS '创建账号',CreateDate
	FROM dbo.InventoryCheck a
	INNER JOIN @InventoryCheck ON [@InventoryCheck].InventoryCheckId = a.InventoryCheckId
	INNER JOIN @InventoryCheckLgort ON [@InventoryCheckLgort].InventoryCheckNo = [@InventoryCheck].InventoryCheckNo
	INNER JOIN @InventoryCheckStockNum ON [@InventoryCheckStockNum].InventoryCheckNo = [@InventoryCheck].InventoryCheckNo
	WHERE a.zstatu='1'

	return 0

END



