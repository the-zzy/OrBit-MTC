-- =============================================
-- Author:		<Andraw>
-- Create date: <11 10 2016 10:51PM>
-- Description:	为PredictInStorage创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE dbo.PredictInStorageTreeView
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_FiltCondition NVARCHAR(MAX) = '' ,	--过滤条件表达式
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKId CHAR(12) = '' ,				--主键
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(100) = ''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView

    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        SELECT  TA.PredictInStorageId, TA.PredictInStorageDate,
                [dbo].[RemoveZero](MO.MOName) + '->' + CASE WHEN TA.AffirmResult = '1' THEN '已确认'
                                                            ELSE '未确认'
                                                       END MOName, TA.SOName, TA.PredictInStorageQty, TA.OrderName,
                Product.prdname AS ProductName, Product.ProductDescription, PredictInStorageOperator
        FROM    PredictInStorage TA ( NOLOCK )
        LEFT JOIN Product (NOLOCK) ON Product.ProductId = TA.ProductId
		--inner join ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId
        LEFT JOIN MO (NOLOCK) ON MO.MOId = TA.MOId
        LEFT JOIN (
                    SELECT DISTINCT
                            AffirmResult, PredictInStorageId
                    FROM    PredictInStorageItemPalletSN (NOLOCK)
                    WHERE   AffirmResult = '0'
                  ) T2 ON T2.PredictInStorageId = TA.PredictInStorageId
        WHERE   TA.PredictInStorageId = @I_PKId
        ORDER BY TA.CreateDate DESC;

        RETURN 0;
    END;

	--向前台返回所有的数据时执行
    SELECT DISTINCT TA.PredictInStorageId, TA.PredictInStorageDate,  MO.MOName AS Moname,
            CASE WHEN TA.PredictInStorage = 0 THEN '未确认'
	             WHEN TA.PredictInStorage >= TA.PredictInStorageQty  THEN '入库成功'
				 WHEN TA.PredictInStorage < TA.PredictInStorageQty THEN '部分入库'
                 --WHEN T2.AffirmResult = '0' THEN '未确认'
                 --WHEN TA.AffirmResult = '1' THEN '已确认'
                 ELSE '未确认'
            END Status,ta.CreateDate,
			TA.SOName, TA.PredictInStorageQty, Product.prdname AS ProductName, Product.ProductDescription,
            PredictInStorageOperator,ta.Remark AS '备注', CASE WHEN TA.PredictInStorage >= TA.PredictInStorageQty THEN '[RowColor:YDZ]'
                                           WHEN TA.PredictInStorage < TA.PredictInStorageQty THEN '[RowColor:YAZ]'
                                      END ColorControlId 
    FROM    PredictInStorage TA ( NOLOCK )
    LEFT JOIN Product(NOLOCK) ON Product.ProductId = TA.ProductId
    LEFT JOIN (	SELECT DISTINCT PredictInStorageId
					  ,(STUFF((SELECT ','+ExecStatus FROM (SELECT DISTINCT ExecStatus,PredictInStorageId FROM dbo.Interface_MOInStorage WITH(NOLOCK) GROUP BY ExecStatus,PredictInStorageId) Interface_MOInStorage WHERE PredictInStorageId=im.PredictInStorageId ORDER BY ExecStatus FOR XML PATH('')), 1, 1, '') ) AS ExecStatus
					FROM dbo.Interface_MOInStorage im WITH(NOLOCK) GROUP BY PredictInStorageId
			) t3 ON t3.PredictInStorageId = TA.PredictInStorageId 
    LEFT JOIN MO (NOLOCK) ON MO.MOId = TA.MOId
    LEFT JOIN (
                SELECT DISTINCT
                        AffirmResult, PredictInStorageId
                FROM    PredictInStorageItemPalletSN(NOLOCK)
                WHERE   AffirmResult = '0'
              ) T2 ON T2.PredictInStorageId = TA.PredictInStorageId AND ISNULL(T2.PredictInStorageId,'') <>''
    WHERE   TA.PredictInStorageDate >= CONVERT(VARCHAR(4), GETDATE(), 120) + '-01-01' 
  ORDER BY ta.CreateDate DESC 

    RETURN 0;
END;



