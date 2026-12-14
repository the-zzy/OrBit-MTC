

-- =============================================
-- Author:		<hualei01>
-- Create date: <07 15 2020  2:28PM>
-- Description:	为ProductIssueMOItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductIssueMOItemTreeView]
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
        SELECT  PIMI.ProductIssueMOItemId, MOName, P.prdname AS ProductName, P.ProductDescription,
                MI.LGORT AS WareHouseName, CAST(MI.ItemQtyRequired AS FLOAT) ItemQtyRequired,
                CONVERT(FLOAT, PIMI.ItemIssuedQty) AS ItemIssuedQty, PIMI.UOMId, PIMI.IsOK,
                CASE WHEN ISNULL(PIMI.IsSAP, '0') = '0' THEN '未上传'
                     WHEN ISNULL(PIMI.IsSAP, '0') = '1' THEN '已上传'
                     WHEN ISNULL(PIMI.IsSAP, '0') = '2' THEN '上传中'
                     WHEN ISNULL(PIMI.IsSAP, '0') = '3' THEN '传失败'
                END AS '上传SAP状态', PIMI.BillNumber, PIMI.ProveNumber, PIMI.ProveYear, PIMI.UpLoadDate, PIMI.IsCompete,
                PIMI.OperatorId, PIMI.Operator, PIMI.CreateDate
        FROM    ProductIssueMOItem PIMI ( NOLOCK )
        INNER JOIN MO (NOLOCK) ON MO.MOId = PIMI.MOId
        INNER JOIN Product P ( NOLOCK ) ON P.ProductId = PIMI.ProductId
        LEFT JOIN dbo.MOItem MI ( NOLOCK ) ON MI.MOItemId = PIMI.MOItemId
        WHERE   ProductIssueMOItemId = @I_PKId; 
        RETURN 0;
    END;

    IF @I_ParentPKId <> ''
    BEGIN
	--向前台返回所有的数据时执行
        SELECT  PIMI.ProductIssueMOItemId, MOName, PIMI.LineSequence, P.prdname AS ProductName, P.ProductDescription,
                MI.LGORT AS WareHouseName, CAST(MI.ItemQtyRequired AS FLOAT) ItemQtyRequired,
                CONVERT(FLOAT, PIMI.ItemIssuedQty) AS ItemIssuedQty, PIMI.UOMId, PIMI.IsOK,
                CASE WHEN ISNULL(PIMI.IsSAP, '0') = '0' THEN '未上传'
                     WHEN ISNULL(PIMI.IsSAP, '0') = '1' THEN '已上传'
                     WHEN ISNULL(PIMI.IsSAP, '0') = '2' THEN '上传中'
                     WHEN ISNULL(PIMI.IsSAP, '0') = '3' THEN '传失败'
                END AS '上传SAP状态', PIMI.ReMark AS '备注', PIMI.BillNumber, PIMI.ProveNumber, PIMI.ProveYear,
                PIMI.UpLoadDate, PIMI.IsCompete, PIMI.OperatorId, PIMI.Operator, PIMI.CreateDate
        FROM    ProductIssueMOItem PIMI ( NOLOCK )
        INNER JOIN MO (NOLOCK) ON MO.MOId = PIMI.MOId
        INNER JOIN Product P ( NOLOCK ) ON P.ProductId = PIMI.ProductId
        LEFT JOIN dbo.MOItem MI ( NOLOCK ) ON MI.MOItemId = PIMI.MOItemId
        WHERE   MaterialIssuanceId = @I_ParentPKId;

        RETURN 0;

    END;

    RETURN 0;


END;









