
-- =============================================
-- Author:		<Andraw>
-- Create date: <11 11 2016 12:25PM>
-- Description:	为PredictInStorageItemPalletSN创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[PredictInStorageItemPalletSNTVTreeView]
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

    IF @I_ParentPKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
	    UPDATE a SET a.CurrentQty = b.currqty   FROM dbo.PredictInStorageItemPalletSN a
		     INNER JOIN (SELECT t1.PredictInStorageItemPalletSNId,COUNT(1) AS currqty FROM   dbo.PredictInStorageItemLot t0 WITH(NOLOCK)
			                 INNER JOIN dbo.PredictInStorageItemPalletSN t1 WITH(NOLOCK) ON t1.PredictInStorageItemPalletSNId = t0.PredictInStorageItemPalletSNId
							  WHERE t1.PredictInStorageId = @I_ParentPKId GROUP BY t1.PredictInStorageItemPalletSNId) b ON b.PredictInStorageItemPalletSNId = a.PredictInStorageItemPalletSNId
        SELECT  PredictInStorageItemPalletSNId, PredictInStorageId, IsSelect, PredictInStorageItemPalletSN.PalletSN,
                CurrentQty, CASE WHEN PredictInStorageItemPalletSN.IsCancel = 1 THEN '返工'
                                 WHEN AffirmResult = '0' THEN '待确认'
                                 WHEN AffirmResult = '1' THEN '已确认入库'
                                 ELSE '确认NG'
                            END AS AffirmResult, CONVERT(VARCHAR(100), AffirmDate, 120) AffirmDate,
                PersonInfo.PersonName AS AffirmOperator, CASE WHEN t.PalletRFID <> '' THEN 'RFID预入库'
                                                              ELSE '人工预入库'
                                                         END AS '预入库分类',Instockqty AS '参考数量'
        FROM    PredictInStorageItemPalletSN
        LEFT JOIN PersonInfo ON PersonInfo.PersonNumber = PredictInStorageItemPalletSN.AffirmOperator
        LEFT JOIN (
                    SELECT  PalletSN, ISNULL(PalletRFID, '') PalletRFID
                    FROM    dbo.ShipPallet(NOLOCK)
                    GROUP BY PalletSN, ISNULL(PalletRFID, '')
                  ) t ON t.PalletSN = PredictInStorageItemPalletSN.PalletSN
        WHERE   PredictInStorageItemPalletSN.PredictInStorageId = @I_ParentPKId
        ORDER BY PredictInStorageItemPalletSN.PalletSN;

        RETURN 0;
    END;
	
    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        SELECT  PredictInStorageItemPalletSNId, PredictInStorageId, IsSelect, PredictInStorageItemPalletSN.PalletSN,
                CurrentQty, CASE WHEN PredictInStorageItemPalletSN.IsCancel = 1 THEN '返工'
                                 WHEN AffirmResult = '0' THEN '待确认'
                                 WHEN AffirmResult = '1' THEN '已确认入库'
                                 ELSE '确认NG'
                            END AS AffirmResult, CONVERT(VARCHAR(100), AffirmDate, 120) AffirmDate,
                PersonInfo.PersonName AS AffirmOperator, CASE WHEN t.PalletRFID <> '' THEN 'RFID预入库'
                                                              ELSE '人工预入库'
                                                         END AS '预入库分类'
        FROM    PredictInStorageItemPalletSN
        LEFT JOIN PersonInfo ON PersonInfo.PersonNumber = PredictInStorageItemPalletSN.AffirmOperator
        LEFT JOIN (
                    SELECT  PalletSN, ISNULL(PalletRFID, '') PalletRFID
                    FROM    dbo.ShipPallet(NOLOCK)
                    GROUP BY PalletSN, ISNULL(PalletRFID, '')
                  ) t ON t.PalletSN = PredictInStorageItemPalletSN.PalletSN
        WHERE   PredictInStorageItemPalletSNId = @I_PKId
        ORDER BY PredictInStorageItemPalletSN.PalletSN;

        RETURN 0;
    END;
	
	--向前台返回所有的数据时执行
    SELECT  PredictInStorageItemPalletSNId, PredictInStorageId, IsSelect, PredictInStorageItemPalletSN.PalletSN,
            CurrentQty, CASE WHEN AffirmResult = '0' THEN '待确认'
                             WHEN AffirmResult = '1' THEN '已确认入库'
                             ELSE '确认NG'
                        END AS AffirmResult, CONVERT(VARCHAR(100), AffirmDate, 120) AffirmDate,
            PersonInfo.PersonName AS AffirmOperator, CASE WHEN t.PalletRFID <> '' THEN 'RFID预入库'
                                                          ELSE '人工预入库'
                                                     END AS '预入库分类'
    FROM    PredictInStorageItemPalletSN(NOLOCK)
    LEFT JOIN PersonInfo(NOLOCK) ON PersonInfo.PersonNumber = PredictInStorageItemPalletSN.AffirmOperator
    LEFT JOIN (
                SELECT  PalletSN, ISNULL(PalletRFID, '') PalletRFID
                FROM    dbo.ShipPallet(NOLOCK)
                GROUP BY PalletSN, ISNULL(PalletRFID, '')
              ) t ON t.PalletSN = PredictInStorageItemPalletSN.PalletSN
    ORDER BY PredictInStorageItemPalletSN.PalletSN; 

    RETURN 0;
END;


--SELECT * FROM dbo.Interface_MOInStorage

--SELECT * FROM dbo.PredictInStorage WHERE SOName ='2010074161'

--SELECT * FROM dbo.PredictInStorageItemPalletSN a
--INNER JOIN dbo.PredictInStorageItemLot b ON b.p