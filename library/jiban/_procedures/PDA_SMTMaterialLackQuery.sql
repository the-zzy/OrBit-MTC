

-- =============================================
-- Author:                <Zheng WeiBin>
-- Create date: <2023.01.04>
-- Description:        <上料缺漏查询>
-- =============================================
CREATE PROCEDURE [dbo].[PDA_SMTMaterialLackQuery]
    @I_Sender NVARCHAR(200) = '' , --客户端执行按钮
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT , --向客户端报告引起冲突的字段
    @I_LanguageId CHAR(1) = '1' ,                                --客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,                --插件命令
    @I_OrBitUserId CHAR(12) = '' ,                        --用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,        --用户名
    @I_ResourceId CHAR(12) = '' ,                --资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,        --资源名
    @I_PKid CHAR(12) = '' ,                                --主键
    @I_ParentPKId CHAR(12) = '' ,                        --父级主键
    @I_Parameter NVARCHAR(100) = '' ,                --插件参数
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
    @WorkcenterName NVARCHAR(50) = '' ,
    @MOId NVARCHAR(50) = '' ,
    @WorkcenterId NVARCHAR(50) = ''
AS
BEGIN

    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
        
        DECLARE @Side CHAR(5)=''
        --查询 
    SELECT TOP 1
            @MOId = MOId ,@Side = Side  
    FROM    MOLotOnRecord
    WHERE   WorkcenterId = @WorkcenterId AND UnLoadDate IS NULL
    ORDER BY CreateDate DESC;
        

        --- 新建临时表1,
    SELECT DISTINCT
            MO.MOId, MO.MOName, Product.prdname, MOItem.ItemQtyRequired 需求数量, @WorkcenterName 线体,MOLotOnRecord.Side
    INTO    #TempMOInfo1
    FROM    MO
    INNER JOIN MOItem ON MO.MOId = MOItem.MOId
    LEFT JOIN MOLotOnRecord ON MO.MOId = MOLotOnRecord.MOId AND MOItem.ProductId = MOLotOnRecord.BOMProductId
    LEFT JOIN Workcenter ON Workcenter.WorkcenterId = MOLotOnRecord.WorkcenterId
    LEFT JOIN Product ON MOLotOnRecord.LotProductId = Product.ProductId
    WHERE   (
              prdname LIKE '314%' OR prdname LIKE 'K314%' OR prdname LIKE 'N314%'
            ) AND MO.MOId = @MOId;

        --- 新建临时表2,
    SELECT  MO.MOId, MO.MOName, Product.prdname, SUM(MOLotOnRecord.BeginQty - MOLotOnRecord.UnLoadQty) 已上料数量
    INTO    #TempMOInfo2
    FROM    MO
    INNER JOIN MOItem ON MO.MOId = MOItem.MOId
    INNER JOIN MOLotOnRecord ON MO.MOId = MOLotOnRecord.MOId AND MOItem.ProductId = MOLotOnRecord.BOMProductId
    INNER JOIN Product ON MOItem.ProductId = Product.ProductId
    WHERE   (
              prdname LIKE '314%' OR prdname LIKE 'K314%' OR prdname LIKE 'N314%'
            ) AND MO.MOId = @MOId
    GROUP BY MO.MOName, MO.MOId, Product.prdname;


        --- 临时表连接查询
    SELECT  #TempMOInfo1.prdname 料号, CONVERT(INT, 需求数量) 需求数量,
                        CASE WHEN 已上料数量 IS NULL THEN 0 ELSE CONVERT(INT, 已上料数量) END 已上料数量,
            CASE WHEN ( 需求数量 - 已上料数量 ) < 0 OR ( 需求数量 - 已上料数量 ) IS NULL  THEN 0
                 ELSE CONVERT(INT, ( 需求数量 - 已上料数量 ))
            END 剩余数量,#TempMOInfo1.Side AB面
    FROM    #TempMOInfo1
    LEFT JOIN #TempMOInfo2 ON #TempMOInfo1.prdname = #TempMOInfo2.prdname AND #TempMOInfo2.MOName = #TempMOInfo1.MOName
    WHERE   需求数量 > 0 AND Side = @Side;


        --线体旁边的只读框MOName
    DECLARE @MOName CHAR(20);
    SELECT TOP 1
            @MOName = #TempMOInfo1.MOName
    FROM    #TempMOInfo1
    LEFT JOIN #TempMOInfo2 ON #TempMOInfo1.prdname = #TempMOInfo2.prdname AND #TempMOInfo2.MOName = #TempMOInfo1.MOName;

    SELECT  @MOName AS MOName;
        

                        
        

END;