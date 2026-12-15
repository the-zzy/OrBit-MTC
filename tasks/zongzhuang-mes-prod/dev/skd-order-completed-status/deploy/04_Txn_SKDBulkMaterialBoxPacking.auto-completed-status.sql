-- =====================================================================
-- 总装 SKD4（装箱流程）：装箱完成后自动更新 SKD 订单状态为「已完成」
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
-- 对象：dbo.Txn_SKDBulkMaterialBoxPacking
--
-- 改动：GenerateBoxSN 分支在写完 KDBoxItem、更新库存后、返回成功前，
--   针对当前订单做一次集合判断：非 508 开头的明细全部「已包装数量 = 元件总数」，
--   且至少有一条元件总数 > 0 的明细，则把 SKDOrderInfo.MainState 置 '7'。
--   已是 '7' 的订单先跳过；查询走 KDOrderItem.SKDOrderItemId / KDBoxItem.KDOrderItemId 索引。
-- 回滚：rollback/04_Txn_SKDBulkMaterialBoxPacking.auto-completed-status.rollback.sql
-- =====================================================================
-- =============================================

-- Author:		<Wang RT>

-- Create date: <2022-09-22>

-- Description:	执行_SampleProject元数据的示例事件

-- =============================================

ALTER PROCEDURE [dbo].[Txn_SKDBulkMaterialBoxPacking]

    @I_Sender NVARCHAR(200) = '' , --客户端执行按钮

    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言

    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT , --向客户端报告引起冲突的字段

    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID

    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令

    @I_OrBitUserId CHAR(12) = '' ,			--用户ID

    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名

    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)

    @I_ResourceName NVARCHAR(100) = '' ,	--资源名

    @I_PKid CHAR(12) = '' ,				--主键

    @I_ParentPKId CHAR(12) = '' ,			--父级主键

    @I_Parameter NVARCHAR(100) = '' ,		--插件参数

--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.

    @OrderName NVARCHAR(50) = '' ,

    @Operator NVARCHAR(50) = '' ,

    @BoxType NVARCHAR(50) = '' ,

    @Length DECIMAL(18, 5) = 0 ,

    @Width DECIMAL(18, 5) = 0 ,

    @Height DECIMAL(18, 5) = 0 ,

    @Weight DECIMAL(18, 5) = 0 ,

    @ScanSN NVARCHAR(50) = '' ,

    @BoxSN NVARCHAR(50) = '' ,

    @LotSNStr NVARCHAR(MAX) = '' ,

    @ModuleSNN INT = 0

	--@StorageLocation NVARCHAR(50)=''

AS

BEGIN



    SET NOCOUNT ON;

    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

	

    DECLARE @KdOrderInfoId CHAR(12) = '';

    DECLARE @SKDOrderInfoId CHAR(12) = '';

    DECLARE @KDBoxInfoId CHAR(12) = '';

    DECLARE @ProductId CHAR(12) = '';

    DECLARE @ProductName NVARCHAR(50) = '';

    DECLARE @LotQty DECIMAL(18, 4) = 0;																	  

    DECLARE @CounterType NVARCHAR(50) = '';

    DECLARE @BoxCounter BIGINT = 0;

    DECLARE @BoxNumber NVARCHAR(50) = '';

    DECLARE @Seq INT = 0;

    DECLARE @BoxNetWeight DECIMAL(18, 5) = 0;

    DECLARE @ModuleSN INT = 0;

    DECLARE @KdOrderItemId CHAR(12) = '';

    DECLARE @PartsWeightUpdateId CHAR(12) = '';

	

    DECLARE @KdBoxItem TABLE

        (

          KDOrderItemId CHAR(12) DEFAULT '' ,

          ModuleSN INT ,

          MtcComponentId CHAR(12) DEFAULT '' ,

          MtcComponent NVARCHAR(50) DEFAULT '' ,

          ProductId CHAR(12) ,

          ProductName NVARCHAR(50) ,

          ProductDescription NVARCHAR(200) ,

          ItemQtyRequired DECIMAL(18, 4) ,

          ProductWeight DECIMAL(18, 4) ,

          DosageQty DECIMAL(18, 4) ,

          RealQty DECIMAL(18, 4) DEFAULT 0 ,

          IsModule BIT DEFAULT 0

        );



    DECLARE @ScanList TABLE

        (

          Seq INT ,

          KDOrderItemId CHAR(12) ,

          ModuleSN NVARCHAR(50) ,

          ProductId CHAR(12) ,

          ProductName NVARCHAR(50) ,

          MtcComponentId CHAR(12) DEFAULT '' ,

          MtcComponent NVARCHAR(50) DEFAULT '' ,

          RealQty DECIMAL(18, 4) ,

          ProductWeight DECIMAL(18, 6)

        );



    DECLARE @ScanSNTable TABLE

        (

          Seq INT DEFAULT 0 ,

          LotSN NVARCHAR(50) DEFAULT '' ,

          LotQty DECIMAL(18, 4) DEFAULT 0 ,

          ProductId CHAR(12) DEFAULT ''

        );



    DECLARE @TempPKId TABLE ( Seq INT, PKId CHAR(12) );



    IF @ScanSN = 'SUBMIT' AND @I_Sender = 'BoxPackingScan'

        RETURN 0;

	

	--清空缓存数据

    IF @I_Sender = 'WipeCachePartition'

    BEGIN

		

        SELECT  ProductName, RealQty

        FROM    @ScanList

        WHERE   1 = 0;



        SELECT  '' AS ScanSN, '' AS LotSNStr;

        SET @I_ExceptionFieldName = 'ScanSN';

        RETURN 0;

    END;



	--获取订单装箱明细

    IF @I_Sender = 'GetOrderItemList'

    BEGIN

		

        IF NOT EXISTS ( SELECT  1

                        FROM    dbo.KDOrderInfo

                        WHERE   OrderName = 'SL' + @OrderName )

        BEGIN

            SELECT  *

            FROM    @KdBoxItem;



            SELECT  '' AS OrderName;

            SET @I_ExceptionFieldName = 'OrderName';

            SET @I_ReturnMessage = 'ServerMessage:订单号[' + @OrderName + ']在系统中不存在！';

            RETURN -1;

        END;



        SELECT  @KdOrderInfoId = KDOrderInfoId

        FROM    dbo.KDOrderInfo

        WHERE   OrderName = 'SL' + @OrderName;



        SELECT  @SKDOrderInfoId = SKDOrderInfoId

        FROM    dbo.SKDOrderInfo

        WHERE   OrderNo = 'SL' + @OrderName;



        INSERT  INTO @KdBoxItem ( KDOrderItemId, ModuleSN, ProductId, MtcComponent, ProductName, ProductDescription,

                                  ItemQtyRequired, ProductWeight, DosageQty, RealQty )

                SELECT  a.KDOrderItemId, a.ModuleSN, a.ProductId, c.MtcComponent, b.prdname, b.ProductDescription,

                        a.ItemQtyRequired, d.ProductWeight, a.DosageQty, 0

                FROM    dbo.KDOrderItem a

                INNER JOIN dbo.Product b ON b.ProductId = a.ProductId

                LEFT JOIN dbo.ProductRoot d ON d.DefaultProductId = b.ProductId

                INNER JOIN dbo.SKDOrderItem c ON c.SKDOrderItemId = a.SKDOrderItemId

                WHERE   a.KDOrderInfoId = @KdOrderInfoId AND a.IsULinePrd = 0;



        UPDATE  a

        SET     a.RealQty = b.RealQty

        FROM    @KdBoxItem a

        INNER JOIN (

                     SELECT KDOrderItemId, SUM(RealQty) AS RealQty

                     FROM   dbo.KDBoxItem

                     WHERE  KDOrderInfoId = @KdOrderInfoId AND IsCancel = 0

                     GROUP BY KDOrderItemId

                   ) b ON b.KDOrderItemId = a.KDOrderItemId;



        IF NOT EXISTS ( SELECT  1

                        FROM    @KdBoxItem

                        WHERE   ItemQtyRequired <> RealQty )

        BEGIN

            SELECT  *

            FROM    @KdBoxItem

            WHERE   1 = 0;



            SELECT  '' AS OrderName;

            SET @I_ExceptionFieldName = 'OrderName';

            SET @I_ReturnMessage = 'ServerMessage:订单号[' + @OrderName + ']已装箱完成！';

            RETURN -1; 

        END;



        SELECT  ModuleSN, MtcComponent, ProductName, ProductDescription, ItemQtyRequired, ProductWeight, DosageQty,

                RealQty AS '已装箱数量'

        FROM    @KdBoxItem

        WHERE   ItemQtyRequired <> RealQty

        ORDER BY ModuleSN;



        SET @I_ExceptionFieldName = 'Operator';

        RETURN 0;

    END;



	--装箱扫描

    IF @I_Sender = 'BoxPackingScan'

    BEGIN

		

        IF NOT EXISTS ( SELECT  1

                        FROM    dbo.KDOrderInfo

                        WHERE   OrderName = 'SL' + @OrderName )

        BEGIN

            SET @I_ExceptionFieldName = 'OrderName';

            SET @I_ReturnMessage = 'ServerMessage:订单号[' + @OrderName + ']在系统中不存在！';

            RETURN -1;

        END;



        IF NOT EXISTS ( SELECT  1

                        FROM    dbo.PersonInfo

                        WHERE   PersonNumber = @Operator AND IsActivity = 1 )

        BEGIN

            SET @I_ExceptionFieldName = 'Operator';

            SET @I_ReturnMessage = 'ServerMessage:员工号[' + @OrderName + ']在系统中无效！';

            RETURN -1;

        END;



		 IF ISNULL(@BoxSN, '') <> ''

            AND EXISTS ( SELECT  1

                         FROM    dbo.KDBoxInfo kb

                         INNER JOIN dbo.KDBoxItem kbi ON kbi.KDBoxInfoId = kb.KDBoxInfoId AND kbi.IsCancel = 0

                         WHERE   kb.BoxSN = @BoxSN AND kb.IsCancel = 0 AND kbi.remark = N'人工装箱' )

        BEGIN

            SET @I_ExceptionFieldName = 'BoxSN';

            SET @I_ReturnMessage = 'ServerMessage:外箱[' + @BoxSN + ']为人工装箱箱号，不允许在散件装箱中使用！';

            RETURN -1;

        END;





        IF CHARINDEX(@ScanSN, @LotSNStr) > 0

        BEGIN

            SET @I_ExceptionFieldName = 'ScanSN';

            SET @I_ReturnMessage = 'ServerMessage:条码' + @ScanSN + ']已扫描，请勿重复扫描！';

            RETURN -1;

        END;



        INSERT  INTO @ScanSNTable ( LotSN, LotQty, ProductId )

                SELECT  LotSN, LotQty, ProductId

                FROM    dbo.WW_RMInventory

                WHERE   LotSN = @ScanSN AND IsIssueToPickingList = 1 AND IsCancel = 0;



        IF NOT EXISTS ( SELECT  1

                        FROM    @ScanSNTable )

        BEGIN

            INSERT  INTO @ScanSNTable ( LotSN, LotQty, ProductId )

                    SELECT  LotSN, LotQty, ProductId

                    FROM    dbo.WW_RMInventory

                    WHERE   BoxSN = @ScanSN AND IsIssueToPickingList = 1 AND IsCancel = 0;

        END;



        IF NOT EXISTS ( SELECT  1

                        FROM    @ScanSNTable )

        BEGIN

            SET @I_ExceptionFieldName = 'ScanSN';

            SET @I_ReturnMessage = 'ServerMessage:条码[' + @ScanSN + ']在系统中不存在！';

            RETURN -1;

        END;



        IF EXISTS ( SELECT  1

                    FROM    @ScanSNTable a

                    INNER JOIN dbo.ShipBox b ON b.LotSN = a.LotSN

                    WHERE   b.IsCancel = 0 )

        BEGIN

            SELECT TOP 1

                    @BoxSN = b.BoxSN

            FROM    @ScanSNTable a

            INNER JOIN dbo.ShipBox b ON b.LotSN = a.LotSN

            WHERE   b.IsCancel = 0;



            SET @I_ExceptionFieldName = 'ScanSN';

            SET @I_ReturnMessage = 'ServerMessage:条码[' + @ScanSN + ']已装箱[' + @BoxSN + ']！';

            RETURN -1;

        END;



        IF EXISTS ( SELECT  1

                    FROM    @ScanSNTable

                    HAVING  COUNT(DISTINCT ProductId) > 1 )

        BEGIN

            SET @I_ExceptionFieldName = 'ScanSN';

            SET @I_ReturnMessage = 'ServerMessage:条码[' + @ScanSN + ']存在多个料号！';

            RETURN -1;

        END;



        SELECT TOP 1

                @ProductId = a.ProductId, @ProductName = b.prdname

        FROM    @ScanSNTable a

        INNER JOIN dbo.Product b ON b.ProductId = a.ProductId;

		

        SELECT  @LotQty = SUM(LotQty)

        FROM    @ScanSNTable;



        IF ISNULL(@LotQty, 0) = 0

        BEGIN

            SET @I_ExceptionFieldName = 'ScanSN';

            SET @I_ReturnMessage = 'ServerMessage:条码[' + @ScanSN + ']数量为0，请检查！';

            RETURN -1;

        END;





		--yxy1



		-- 检查扫描的物料是否为组件（MtcComponent）

IF EXISTS (

    SELECT 1

    FROM dbo.KDOrderItem a

    INNER JOIN dbo.SKDOrderItem c ON c.SKDOrderItemId = a.SKDOrderItemId

    WHERE a.KDOrderInfoId = @KdOrderInfoId

    AND c.MtcComponent = @ProductName

    

)

BEGIN

    PRINT '检测到扫描的是组件：' + @ProductName;





DECLARE @ComponentProductId CHAR(12)='',@ComponentWeight DECIMAL (18,4)='',@CalculatedWeight DECIMAL (18,4)=''



    -- 获取组件对应的 ProductId

    SELECT @ComponentProductId = ProductId

    FROM Product

    WHERE prdname = @ProductName;



    -- 检查组件重量是否为空

    SELECT @ComponentWeight = ISNULL(ProductWeight, 0)

    FROM ProductRoot

    WHERE DefaultProductId = @ComponentProductId;



    PRINT '组件当前重量：' + CAST(ISNULL(@ComponentWeight, 0) AS NVARCHAR(50));



    -- 如果组件重量为空或为0，则计算下阶物料重量汇总

    IF ISNULL(@ComponentWeight, 0) = 0

    BEGIN

        PRINT '组件[' + @ProductName + ']重量为空，开始计算下阶物料重量汇总...';



        -- 从 KDOrderItem 获取该组件的所有下阶物料及重量

        -- 计算公式：组件重量 = Σ(下阶物料重量 × 用量)

        SELECT @CalculatedWeight = ISNULL(SUM(d.ProductWeight * a.DosageQty), 0)

        FROM dbo.KDOrderItem a

        INNER JOIN dbo.Product b ON b.ProductId = a.ProductId

        LEFT JOIN dbo.ProductRoot d ON d.DefaultProductId = b.ProductId

        INNER JOIN dbo.SKDOrderItem c ON c.SKDOrderItemId = a.SKDOrderItemId

        WHERE a.KDOrderInfoId = @KdOrderInfoId

        AND c.MtcComponent = @ProductName

        AND a.IsULinePrd = 0;



        PRINT '计算得到的组件重量：' + CAST(@CalculatedWeight AS NVARCHAR(50));



        -- 输出详细的计算明细（调试用）

        IF @I_OrBitUserName IN ('1003076')  -- 仅对特定用户输出详细日志

        BEGIN

            SELECT

                c.MtcComponent AS '组件号',

                b.prdname AS '下阶物料',

                d.ProductWeight AS '物料单重',

                a.DosageQty AS '用量',

                d.ProductWeight * a.DosageQty AS '重量贡献'

            FROM dbo.KDOrderItem a

            INNER JOIN dbo.Product b ON b.ProductId = a.ProductId

            LEFT JOIN dbo.ProductRoot d ON d.DefaultProductId = b.ProductId

            INNER JOIN dbo.SKDOrderItem c ON c.SKDOrderItemId = a.SKDOrderItemId

            WHERE a.KDOrderInfoId = @KdOrderInfoId

            AND c.MtcComponent = @ProductName

            AND a.IsULinePrd = 0;

        END;



        -- 如果计算出的重量大于0，则更新 ProductRoot

        IF @CalculatedWeight > 0

        BEGIN

            -- 检查 ProductRoot 是否存在

            IF EXISTS (

                SELECT 1

                FROM ProductRoot

                WHERE DefaultProductId = @ComponentProductId

            )

            BEGIN

                -- 更新现有记录

                UPDATE ProductRoot

                SET ProductWeight = @CalculatedWeight,

                    CreateDate = GETDATE()

                WHERE DefaultProductId = @ComponentProductId;



                PRINT '已更新组件[' + @ProductName + ']重量：' + CAST(@CalculatedWeight AS NVARCHAR(50)) + ' kg';

            END

          



            -- 更新当前变量，用于后续计算

            SET @ComponentWeight = @CalculatedWeight;

        END

        ELSE

        BEGIN

            -- 如果下阶物料重量也为空，则报错

            PRINT '错误：组件[' + @ProductName + ']的下阶物料重量未维护！';



            -- 输出未维护重量的下阶物料清单

            SELECT

                c.MtcComponent AS '组件号',

                b.prdname AS '下阶物料',

                d.ProductWeight AS '物料单重',

                CASE WHEN ISNULL(d.ProductWeight, 0) = 0 THEN '未维护' ELSE '已维护' END AS '状态'

            FROM dbo.KDOrderItem a

            INNER JOIN dbo.Product b ON b.ProductId = a.ProductId

            LEFT JOIN dbo.ProductRoot d ON d.DefaultProductId = b.ProductId

            INNER JOIN dbo.SKDOrderItem c ON c.SKDOrderItemId = a.SKDOrderItemId

            WHERE a.KDOrderInfoId = @KdOrderInfoId

            AND c.MtcComponent = @ProductName

            AND a.IsULinePrd = 0

            AND ISNULL(d.ProductWeight, 0) = 0;



            SET @I_ExceptionFieldName = 'ScanSN';

            SET @I_ReturnMessage = 'ServerMessage:组件[' + @ProductName + ']的下阶物料重量未维护，无法装箱！请先维护物料重量。';

            RETURN -1;

        END;

    END

    ELSE

    BEGIN

        PRINT '组件[' + @ProductName + ']重量已维护：' + CAST(@ComponentWeight AS NVARCHAR(50)) + ' kg';

    END;

END;

		--yxy2



        SELECT  @KdOrderInfoId = KDOrderInfoId

        FROM    dbo.KDOrderInfo

        WHERE   OrderName = 'SL' + @OrderName;



        SELECT  @SKDOrderInfoId = SKDOrderInfoId

        FROM    dbo.SKDOrderInfo

        WHERE   OrderNo = 'SL' + @OrderName;



        IF EXISTS ( SELECT  1

                    FROM    dbo.KDBoxInfo

                    WHERE   BoxSN = @BoxSN AND IsCancel = 0 AND SourceType = 'DOC CUT' )

        BEGIN

			

            SELECT  @KDBoxInfoId = KDBoxInfoId

            FROM    dbo.KDBoxInfo

            WHERE   BoxSN = @BoxSN AND IsCancel = 0;



            IF NOT EXISTS ( SELECT  1

                            FROM    dbo.KDBoxItem

                            WHERE   KDBoxInfoId = @KDBoxInfoId AND ProductId = @ProductId AND IsCancel = 0 )

            BEGIN

                SET @I_ExceptionFieldName = 'ScanSN';

                SET @I_ReturnMessage = 'ServerMessage:外箱明细中无此物料，请检查！';

                RETURN -1;

            END;



            SET @LotSNStr = IIF(@LotSNStr <> '', @LotSNStr + ',', '') + @ScanSN;



            INSERT  INTO @ScanList ( ProductId, ProductName, RealQty )

                    SELECT  a.ProductId, a.prdname, SUM(a.RealQty)

                    FROM    (

                              SELECT    b.ProductId, c.prdname, SUM(b.LotQty) AS RealQty

                              FROM      dbo.ConvertParameterToTable(@LotSNStr, ',') a

                              INNER JOIN dbo.WW_RMInventory b ON b.LotSN = a.parameter_Value

                              INNER JOIN dbo.Product c ON c.ProductId = b.ProductId

                              WHERE     ISNULL(a.parameter_Value, '') <> '' AND b.IsCancel = 0 AND b.IsIssueToPickingList = 1

                              GROUP BY  b.ProductId, c.prdname

                              UNION ALL

                              SELECT    b.ProductId, c.prdname, SUM(b.LotQty) AS RealQty

                              FROM      dbo.ConvertParameterToTable(@LotSNStr, ',') a

                              INNER JOIN dbo.WW_RMInventory b ON b.BoxSN = a.parameter_Value

                              INNER JOIN dbo.Product c ON c.ProductId = b.ProductId

                              WHERE     ISNULL(a.parameter_Value, '') <> '' AND b.IsCancel = 0 AND b.IsIssueToPickingList = 1

                              GROUP BY  b.ProductId, c.prdname

                            ) a

                    GROUP BY a.ProductId, a.prdname;

					



            IF EXISTS ( SELECT  1

                        FROM    @ScanList a

                        LEFT JOIN dbo.KDBoxItem b ON b.ProductId = a.ProductId AND b.KDBoxInfoId = @KDBoxInfoId AND a.RealQty <= b.RealQty

                        WHERE   b.KDBoxItemId IS NULL )

            BEGIN

                SET @I_ExceptionFieldName = 'ScanSN';

                SET @I_ReturnMessage = 'ServerMessage:已扫描数量大于外箱总数量，请检查！';

                RETURN -1;

            END;



            SELECT  ProductName, RealQty

            FROM    @ScanList;



            SELECT  '' AS ScanSN, @LotSNStr AS LotSNStr;

            SET @I_ExceptionFieldName = 'ScanSN';

            SET @I_ReturnMessage = 'ServerMessage:条码[' + @ScanSN + ']扫描成功，请继续扫描！';



            RETURN 0;

        END;



        SELECT  @ModuleSN = a.ModuleSN

        FROM    dbo.KDOrderItem a

        WHERE   a.KDOrderInfoId = @KdOrderInfoId AND a.ModuleName = @ProductName;



        IF @ModuleSN = 0

        BEGIN

            SELECT  @ModuleSN = a.ModuleSN

            FROM    dbo.KDOrderItem a

            INNER JOIN dbo.Product b ON b.ProductId = a.ProductId

            WHERE   a.KDOrderInfoId = @KdOrderInfoId AND b.prdname = @ProductName;

        END;



        IF @ProductName LIKE '511%'

        BEGIN

			

            IF NOT EXISTS ( SELECT  1

                            FROM    dbo.PartsWeightUpdate

                            WHERE   KdOrderInfoId = @KdOrderInfoId AND ModuleSN = @ModuleSN )

            BEGIN

				

                EXEC [dbo].[SysGetObjectPKId]

                    '' ,

                    'PartsWeightUpdate' ,

                    @PartsWeightUpdateId OUTPUT;



                SELECT  @KdOrderItemId = b.KDOrderItemId

                FROM    dbo.KDOrderInfo a

                INNER JOIN dbo.KDOrderItem b ON b.KDOrderInfoId = a.KDOrderInfoId

                WHERE   a.OrderName = 'SL' + @OrderName AND b.CustomerNumber = @ProductName;



                INSERT  INTO dbo.PartsWeightUpdate ( PartsWeightUpdateId, KdOrderInfoId, KdOrderItemId, OrderName,

                                                     ProductName, Operator, OriginalPieceWeight, SamplingNumber,

                                                     PieceWeight, PackingNumber, PackingWeight, WeightStr, QuantityStr,

                                                     CreateUserId, CreateDate, ModuleSN )

                        SELECT TOP 1

                                @PartsWeightUpdateId, @KdOrderInfoId, @KdOrderItemId, 'SL' + @OrderName, ProductName,

                                Operator, OriginalPieceWeight, SamplingNumber, PieceWeight, PackingNumber, PackingWeight,

                                WeightStr, QuantityStr, @I_OrBitUserId, GETDATE(), @ModuleSN

                        FROM    dbo.PartsWeightUpdate

                        WHERE   OrderName = 'SL' + LEFT(@OrderName, 11) + CAST(CAST(RIGHT(@OrderName, 1) AS INT) - 1 AS NVARCHAR(50)) AND ProductName = @ProductName;

            END; 



            IF NOT EXISTS ( SELECT  1

                            FROM    dbo.PartsWeightUpdate

                            WHERE   KdOrderInfoId = @KdOrderInfoId AND ModuleSN = @ModuleSN )

            BEGIN

                SET @I_ExceptionFieldName = 'ScanSN';

                SET @I_ReturnMessage = 'ServerMessage:物料[' + @ProductName + ']未称重！';

                RETURN -1;

            END;

        END;

        ELSE

            IF EXISTS ( SELECT  1

                        FROM    dbo.ProductRoot

                        WHERE   DefaultProductId = @ProductId AND ISNULL(ProductWeight, 0) = 0 )

            BEGIN

                SET @I_ExceptionFieldName = 'ScanSN';

                SET @I_ReturnMessage = 'ServerMessage:物料[' + @ProductName + ']未维护单重！';

                RETURN -1;

            END;



        INSERT  INTO @KdBoxItem ( KDOrderItemId, ModuleSN, ProductId, MtcComponent, ProductName, ProductDescription,

                                  ItemQtyRequired, DosageQty, RealQty )

                SELECT  a.KDOrderItemId, a.ModuleSN, a.ProductId, c.MtcComponent, b.prdname, b.ProductDescription,

                        a.ItemQtyRequired, a.DosageQty, 0

                FROM    dbo.KDOrderItem a

                INNER JOIN dbo.Product b ON b.ProductId = a.ProductId

                INNER JOIN dbo.SKDOrderItem c ON c.SKDOrderItemId = a.SKDOrderItemId

                WHERE   a.KDOrderInfoId = @KdOrderInfoId AND a.IsULinePrd = 0;



        UPDATE  a

        SET     a.MtcComponentId = b.ProductId

        FROM    @KdBoxItem a

        INNER JOIN dbo.Product b ON b.prdname = a.MtcComponent;



        UPDATE  a

        SET     a.RealQty = b.RealQty

        FROM    @KdBoxItem a

        INNER JOIN (

                     SELECT KDOrderItemId, SUM(RealQty) AS RealQty

                     FROM   dbo.KDBoxItem

                     WHERE  KDOrderInfoId = @KdOrderInfoId AND IsCancel = 0 ---------raoym 20240809

                     GROUP BY KDOrderItemId

                   ) b ON b.KDOrderItemId = a.KDOrderItemId;



        IF NOT EXISTS ( SELECT  1

                        FROM    @KdBoxItem

                        WHERE   ProductId = @ProductId OR MtcComponentId = @ProductId )

        BEGIN

            SET @I_ExceptionFieldName = 'ScanSN';

            SET @I_ReturnMessage = 'ServerMessage:订单[' + @OrderName + ']不存在此物料[' + @ProductName + ']！';

            RETURN -1;

        END;



		-- =============================================

-- 新增拦截逻辑：针对墨西哥/越南订单检查 MadeInPlace

-- =============================================

DECLARE @CustomerName NVARCHAR(100) = '';

DECLARE @InvalidProducts NVARCHAR(MAX) = '';



-- 获取订单的客户信息

SELECT @CustomerName = c.CustomerName

FROM KDOrderInfo oi

INNER JOIN SO s ON s.SOName = oi.SOName

INNER JOIN Customer c ON c.CustomerId = s.CustomerId

WHERE oi.KDOrderInfoId = @KdOrderInfoId;



-- 仅针对墨西哥(EMTC0)或越南(XMTC1)客户进行检查

IF @CustomerName IN ('EMTC0', 'XMTC1')

BEGIN

    -- 检查 @KdBoxItem 中的料号是否维护了 MadeInPlace

    SELECT @InvalidProducts = STUFF((

        SELECT DISTINCT ', ' + t.ProductName

        FROM @KdBoxItem t

        INNER JOIN Product p ON p.ProductId = t.ProductId

        WHERE ISNULL(p.MadeInPlace, '') = ''

        FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), 1, 2, '');

    

    -- 如果存在未维护 MadeInPlace 的料号，则拦截

    IF ISNULL(@InvalidProducts, '') != ''

    BEGIN

        SET @I_ExceptionFieldName = 'ScanSN';

        SET @I_ReturnMessage = 'ServerMessage:料号 [' + @InvalidProducts + '] 未维护原产地，请前往 PDRD 维护!Txn_SKDBulkMaterialBoxPacking';

        RETURN -1;

    END;

END;

-- =============================================

-- 拦截逻辑结束

-- =============================================





        DELETE  FROM @KdBoxItem

        WHERE   RealQty = ItemQtyRequired;



        UPDATE  a

        SET     a.IsModule = 1

        FROM    @KdBoxItem a

        INNER JOIN (

                     SELECT MtcComponentId, COUNT(1) AS Count1

                     FROM   @KdBoxItem

                     WHERE  MtcComponentId <> ''

                     GROUP BY MtcComponentId

                     HAVING COUNT(1) > 1

                   ) b ON b.MtcComponentId = a.MtcComponentId;



        IF NOT EXISTS ( SELECT  1

                        FROM    @KdBoxItem

                        WHERE   ProductId = @ProductId OR MtcComponentId = @ProductId )

        BEGIN

            SET @I_ExceptionFieldName = 'ScanSN';

            SET @I_ReturnMessage = 'ServerMessage:订单[' + @OrderName + ']物料[' + @ProductName + ']已装箱完成！';

            RETURN -1;

        END;



        SET @LotSNStr = IIF(@LotSNStr <> '', @LotSNStr + ',', '') + @ScanSN;



        INSERT  INTO @ScanList ( ProductId, ProductName, RealQty )

                SELECT  a.ProductId, a.prdname, SUM(a.RealQty)

                FROM    (

                          SELECT    b.ProductId, c.prdname, SUM(b.LotQty) AS RealQty

                          FROM      dbo.ConvertParameterToTable(@LotSNStr, ',') a

                          INNER JOIN dbo.WW_RMInventory b ON b.LotSN = a.parameter_Value

                          INNER JOIN dbo.Product c ON c.ProductId = b.ProductId

                          WHERE     ISNULL(a.parameter_Value, '') <> '' AND b.IsCancel = 0 AND b.IsIssueToPickingList = 1

                          GROUP BY  b.ProductId, c.prdname

                          UNION ALL

                          SELECT    b.ProductId, c.prdname, SUM(b.LotQty) AS RealQty

                          FROM      dbo.ConvertParameterToTable(@LotSNStr, ',') a

                          INNER JOIN dbo.WW_RMInventory b ON b.BoxSN = a.parameter_Value

                          INNER JOIN dbo.Product c ON c.ProductId = b.ProductId

                          WHERE     ISNULL(a.parameter_Value, '') <> '' AND b.IsCancel = 0 AND b.IsIssueToPickingList = 1

                          GROUP BY  b.ProductId, c.prdname

                        ) a

                GROUP BY a.ProductId, a.prdname;



		--如果扫描的是组件，则转换成非组件物料

        IF EXISTS ( SELECT  1

                    FROM    @KdBoxItem a

                    INNER JOIN @ScanList b ON b.ProductId = a.MtcComponentId )

        BEGIN

            INSERT  INTO @ScanList ( KDOrderItemId, ProductId, ProductName, RealQty, MtcComponentId, MtcComponent )

                    SELECT  a.KDOrderItemId, a.ProductId, a.ProductName, b.RealQty, a.MtcComponentId, a.MtcComponent

                    FROM    @KdBoxItem a

                    INNER JOIN @ScanList b ON b.ProductId = a.MtcComponentId;



            DELETE  FROM b

            FROM    @KdBoxItem a

            INNER JOIN @ScanList b ON b.ProductId = a.MtcComponentId

            WHERE   b.MtcComponentId = '';

        END;

        ELSE

        BEGIN

            UPDATE  b

            SET     b.KDOrderItemId = a.KDOrderItemId

            FROM    @KdBoxItem a

            INNER JOIN @ScanList b ON b.ProductId = a.ProductId

            WHERE   a.MtcComponent = '';

        END;



        IF EXISTS ( SELECT  1

                    FROM    @ScanList

                    WHERE   MtcComponentId <> '' AND ISNULL(RealQty, 0) = 0 )

        BEGIN

            SET @I_ExceptionFieldName = 'ScanSN';

            SET @I_ReturnMessage = 'ServerMessage:组件未维护单机用量，请检查！';

            RETURN -1;

        END;



        IF EXISTS ( SELECT  1

                    FROM    @KdBoxItem a

                    LEFT JOIN @ScanList b ON b.KDOrderItemId = a.KDOrderItemId

                    WHERE   ISNULL(b.RealQty, 0) > a.ItemQtyRequired )

        BEGIN

            SET @I_ExceptionFieldName = 'ScanSN';

            SET @I_ReturnMessage = 'ServerMessage:已扫描数量大于订单总数量，请检查！';

            RETURN -1;

        END;



        SELECT  ProductName, RealQty

        FROM    @ScanList;



        SELECT  '' AS ScanSN, @LotSNStr AS LotSNStr;

        SET @I_ExceptionFieldName = 'ScanSN';

        SET @I_ReturnMessage = 'ServerMessage:条码[' + @ScanSN + ']扫描成功，请继续扫描！';

        RETURN 0;

    END;



	--生成箱号

    IF @I_Sender = 'GenerateBoxSN'

    BEGIN

		



        IF NOT EXISTS ( SELECT  1

                        FROM    dbo.KDOrderInfo

                        WHERE   OrderName = 'SL' + @OrderName )

        BEGIN



            SELECT  ProductName, RealQty

            FROM    @ScanList

            WHERE   1 = 0;



            SELECT  '' AS OrderName;

            SET @I_ExceptionFieldName = 'OrderName';

            SET @I_ReturnMessage = 'ServerMessage:订单号[' + @OrderName + ']在系统中不存在！';

            RETURN -1;

        END;



        IF NOT EXISTS ( SELECT  1

                        FROM    dbo.PersonInfo

                        WHERE   PersonNumber = @Operator AND IsActivity = 1 )

        BEGIN



            SELECT  ProductName, RealQty

            FROM    @ScanList

            WHERE   1 = 0;



            SELECT  '' AS Operator;

            SET @I_ExceptionFieldName = 'Operator';

            SET @I_ReturnMessage = 'ServerMessage:员工号[' + @OrderName + ']在系统中无效！';

            RETURN -1;

        END;



        IF NOT EXISTS ( SELECT  1

                        FROM    dbo.KDBoxType

                        WHERE   BoxType = @BoxType )

        BEGIN



            SELECT  ProductName, RealQty

            FROM    @ScanList

            WHERE   1 = 0;



            SELECT  '' AS BoxType;

            SET @I_ExceptionFieldName = 'BoxType';

            SET @I_ReturnMessage = 'ServerMessage:箱子类别[' + @BoxType + ']在系统中无效！';

            RETURN -1;

        END;



        IF ISNULL(@Weight, 0) = 0

        BEGIN

            SELECT  ProductName, RealQty

            FROM    @ScanList

            WHERE   1 = 0;



            SELECT  '' AS ScanSN;

            SET @I_ExceptionFieldName = 'ScanSN';

            SET @I_ReturnMessage = 'ServerMessage:箱子净重为0！';

            RETURN -1;

        END;



        IF ISNULL(@LotSNStr, '') = ''

        BEGIN



            SELECT  ProductName, RealQty

            FROM    @ScanList

            WHERE   1 = 0;



            SELECT  '' AS ScanSN;

            SET @I_ExceptionFieldName = 'ScanSN';

            SET @I_ReturnMessage = 'ServerMessage:请先扫描完成，再提交生成箱号！';

            RETURN -1;

        END;



        SELECT  @KdOrderInfoId = KDOrderInfoId

        FROM    dbo.KDOrderInfo

        WHERE   OrderName = 'SL' + @OrderName;



        SELECT  @SKDOrderInfoId = SKDOrderInfoId

        FROM    dbo.SKDOrderInfo

        WHERE   OrderNo = 'SL' + @OrderName;



        INSERT  INTO @ScanSNTable ( LotSN, ProductId, LotQty )

                SELECT  b.LotSN, b.ProductId, b.LotQty

                FROM    dbo.ConvertParameterToTable(@LotSNStr, ',') a

                INNER JOIN dbo.WW_RMInventory b ON b.LotSN = a.parameter_Value

                WHERE   ISNULL(parameter_Value, '') <> '' AND b.IsCancel = 0 AND b.IsIssueToPickingList = 1

                UNION

                SELECT  b.LotSN, b.ProductId, b.LotQty

                FROM    dbo.ConvertParameterToTable(@LotSNStr, ',') a

                INNER JOIN dbo.WW_RMInventory b ON b.BoxSN = a.parameter_Value

                WHERE   ISNULL(a.parameter_Value, '') <> '' AND b.IsCancel = 0 AND b.IsIssueToPickingList = 1;



        IF EXISTS ( SELECT  1

                    FROM    @ScanSNTable

                    GROUP BY LotSN

                    HAVING  COUNT(DISTINCT LotSN) > 1 )

        BEGIN

            SELECT  ProductName, RealQty

            FROM    @ScanList

            WHERE   1 = 0;

			

            SELECT  '' AS ScanSN;

            SET @I_ExceptionFieldName = 'ScanSN';

            SET @I_ReturnMessage = 'ServerMessage:存在重复的条码，请检查！';

            RETURN -1;

        END;



        IF EXISTS ( SELECT  1

                    FROM    @ScanSNTable a

                    INNER JOIN dbo.ShipBox b ON b.LotSN = a.LotSN

                    WHERE   b.IsCancel = 0 )

        BEGIN

            SELECT  @BoxSN = b.BoxSN

            FROM    @ScanSNTable a

            INNER JOIN dbo.ShipBox b ON b.LotSN = a.LotSN

            WHERE   b.IsCancel = 0;



            SELECT  ProductName, RealQty

            FROM    @ScanList

            WHERE   1 = 0;



            SELECT  '' AS ScanSN;

            SET @I_ExceptionFieldName = 'ScanSN';

            SET @I_ReturnMessage = 'ServerMessage:条码[' + @ScanSN + ']已装箱[' + @BoxSN + ']，请检查！';

            RETURN -1;

        END;



        IF @BoxSN <> ''

        BEGIN

            IF NOT EXISTS ( SELECT  1

                            FROM    dbo.KDBoxInfo

                            WHERE   KDOrderInfoId = @KdOrderInfoId AND BoxSN = @BoxSN AND IsCancel = 0 )

            BEGIN

                SELECT  ProductName, RealQty

                FROM    @ScanList

                WHERE   1 = 0;



                SELECT  '' AS ScanSN;

                SET @I_ExceptionFieldName = 'ScanSN';

                SET @I_ReturnMessage = 'ServerMessage:订单[' + @OrderName + ']下不存在此外箱[' + @BoxSN + ']！';

                RETURN -1;

            END;



            IF EXISTS ( SELECT  1

                        FROM    dbo.KDBoxInfo

                        WHERE   BoxSN = @BoxSN AND IsCancel = 0 AND SourceType = 'DOC CUT' )

            BEGIN

                SET @Seq = 0;

                UPDATE  @ScanSNTable

                SET     Seq = @Seq, @Seq = @Seq + 1;



                DELETE  FROM @TempPKId;



                INSERT  INTO @TempPKId ( Seq, PKId )

                        EXEC dbo.SysGetBatchObjectPKId

                            @ObjectId = '' ,

                            @ObjectName = N'ShipBox' ,

                            @RowCount = @Seq;

		

                INSERT  INTO dbo.ShipBox ( ShipBoxId, BoxSN, LotId, LotSN, ProductId, ResourceId, UserId, IsCancel,

                                           CreateDate, Operator, Qty )

                        SELECT  b.PKId, @BoxSN, '', a.LotSN, ProductId, @I_ResourceId, @I_OrBitUserId, 0, GETDATE(),

                                @Operator, a.LotQty

                        FROM    @ScanSNTable a

                        INNER JOIN @TempPKId b ON b.Seq = a.Seq;

		

                SELECT  '' AS LotSNStr, '' AS ScanSN;

        

                SET @I_ExceptionFieldName = 'ScanSN';

                SET @I_ReturnMessage = 'ServerMessage:箱号[' + @BoxSN + ']装箱成功!';

				

                RETURN 0;

            END;

        END;



        PRINT @SKDOrderInfoId;

        PRINT @KdOrderInfoId;

		

        INSERT  INTO @KdBoxItem ( KDOrderItemId, ModuleSN, ProductId, MtcComponent, ProductName, ProductDescription,

                                  ItemQtyRequired, DosageQty, RealQty )

                SELECT  a.KDOrderItemId, a.ModuleSN, a.ProductId, c.MtcComponent, b.prdname, b.ProductDescription,

                        a.ItemQtyRequired, a.DosageQty, 0

                FROM    dbo.KDOrderItem a

                INNER JOIN dbo.Product b ON b.ProductId = a.ProductId

                INNER JOIN dbo.SKDOrderItem c ON c.SKDOrderItemId = a.SKDOrderItemId

                WHERE   a.KDOrderInfoId = @KdOrderInfoId AND a.IsULinePrd = 0;



        UPDATE  a

        SET     a.RealQty = b.RealQty

        FROM    @KdBoxItem a

        INNER JOIN (

                     SELECT KDOrderItemId, SUM(RealQty) AS RealQty

                     FROM   dbo.KDBoxItem

                     WHERE  KDOrderInfoId = @KdOrderInfoId AND IsCancel = 0

                     GROUP BY KDOrderItemId

                   ) b ON b.KDOrderItemId = a.KDOrderItemId;



        DELETE  FROM @KdBoxItem

        WHERE   RealQty = ItemQtyRequired;



        UPDATE  a

        SET     a.MtcComponentId = ISNULL(b.ProductId, '')

        FROM    @KdBoxItem a

        INNER JOIN dbo.Product b ON b.prdname = a.MtcComponent;



        UPDATE  a

        SET     a.IsModule = 1

        FROM    @KdBoxItem a

        INNER JOIN (

                     SELECT MtcComponentId, COUNT(1) AS Count1

                     FROM   @KdBoxItem

                     WHERE  MtcComponentId <> ''

                     GROUP BY MtcComponentId

                     HAVING COUNT(1) > 1

                   ) b ON b.MtcComponentId = a.MtcComponentId;



        INSERT  INTO @ScanList ( ProductId, ProductName, RealQty )

                SELECT  a.ProductId, a.prdname, SUM(a.RealQty)

                FROM    (

                          SELECT    b.ProductId, c.prdname, SUM(b.LotQty) AS RealQty

                          FROM      dbo.ConvertParameterToTable(@LotSNStr, ',') a

                          INNER JOIN dbo.WW_RMInventory b ON b.LotSN = a.parameter_Value

                          INNER JOIN dbo.Product c ON c.ProductId = b.ProductId

                          WHERE     ISNULL(a.parameter_Value, '') <> '' AND b.IsCancel = 0 AND b.IsIssueToPickingList = 1

                          GROUP BY  b.ProductId, c.prdname

                          UNION ALL

                          SELECT    b.ProductId, c.prdname, SUM(b.LotQty) AS RealQty

                          FROM      dbo.ConvertParameterToTable(@LotSNStr, ',') a

                          INNER JOIN dbo.WW_RMInventory b ON b.BoxSN = a.parameter_Value

                          INNER JOIN dbo.Product c ON c.ProductId = b.ProductId

                          WHERE     ISNULL(a.parameter_Value, '') <> '' AND b.IsCancel = 0 AND b.IsIssueToPickingList = 1

                          GROUP BY  b.ProductId, c.prdname

                        ) a

                GROUP BY a.ProductId, a.prdname;



		--如果扫描的是组件，则转换成非组件物料

        IF EXISTS ( SELECT  1

                    FROM    @KdBoxItem a

                    INNER JOIN @ScanList b ON b.ProductId = a.MtcComponentId )

        BEGIN

            INSERT  INTO @ScanList ( KDOrderItemId, ProductId, ProductName, RealQty, MtcComponentId, MtcComponent,

                                     ModuleSN )

                    SELECT  a.KDOrderItemId, a.ProductId, a.ProductName, b.RealQty, a.MtcComponentId, a.MtcComponent,

                            a.ModuleSN

                    FROM    @KdBoxItem a

                    INNER JOIN @ScanList b ON b.ProductId = a.MtcComponentId;

			

            DELETE  FROM b

            FROM    @KdBoxItem a

            INNER JOIN @ScanList b ON b.ProductId = a.MtcComponentId

            WHERE   b.MtcComponentId = '';

        END;



   --     IF @I_OrBitUserName = '1001942'

   --     BEGIN

   --         SELECT  *

   --         FROM    @KdBoxItem

			--WHERE ProductId = 'PRD10000G580';

   --     END;

   UPDATE  b

        SET     b.KDOrderItemId = a.KDOrderItemId

        FROM    @KdBoxItem a

        INNER JOIN @ScanList b ON b.ProductId = a.ProductId

        WHERE    ISNULL(b.KDOrderItemId, '') = '' -- a.MtcComponent = ''; --yxy取消组件条件判断 



        UPDATE  a

        SET     a.RealQty = b.RealQty

        FROM    @KdBoxItem a

        INNER JOIN @ScanList b ON b.KDOrderItemId = a.KDOrderItemId;



		----模组检查是否配套

		--DECLARE cursor1 CURSOR FOR

		--SELECT ModuleSN

		--FROM @KdBoxItem

		--GROUP BY ModuleSN

		--HAVING COUNT(1) > 1

		--OPEN cursor1

		--FETCH NEXT FROM cursor1

		--INTO @ModuleSN

		--WHILE @@FETCH_STATUS = 0

		--BEGIN 

	

		--	IF ( SELECT COUNT(DISTINCT RealQty * 1.0 / DosageQty) FROM @KdBoxItem WHERE ModuleSN = @ModuleSN ) > 1

		--	BEGIN

		--		SELECT  ProductName, RealQty

		--		FROM    @ScanList

		--		WHERE   1 = 0;



		--		SELECT  '' AS ScanSN;

		--		SET @I_ExceptionFieldName = 'ScanSN';

		--		SET @I_ReturnMessage = 'ServerMessage:订单['+@OrderName+']组件不配套，请检查！';

		--		RETURN -1;

		--	END

	

		--FETCH NEXT FROM cursor1 

		--INTO @ModuleSN

		--END

		--CLOSE cursor1

		--DEALLOCATE cursor1



        UPDATE  a

        SET     a.ProductWeight = b.ProductWeight

        FROM    @ScanList a

        INNER JOIN dbo.ProductRoot b ON b.DefaultProductId = a.ProductId

        INNER JOIN @KdBoxItem c ON c.KDOrderItemId = a.KDOrderItemId

        WHERE   c.MtcComponentId = '';



        UPDATE  a

        SET     a.ProductWeight = b.ProductWeight

        FROM    @ScanList a

        INNER JOIN @KdBoxItem c ON c.KDOrderItemId = a.KDOrderItemId

        INNER JOIN dbo.ProductRoot b ON b.DefaultProductId = c.MtcComponentId

        WHERE    a.MtcComponent NOT LIKE '511%' AND   c.MtcComponentId <> '' ---AND yxy





		--yxy 是否增加组件装箱物料单重逻辑



		--yxy



		--按键组件取称重的重量

        IF EXISTS ( SELECT  1

                    FROM    @ScanList

                    WHERE   MtcComponent LIKE '511%' )

        BEGIN

            UPDATE  a

            SET     a.ProductWeight = b.PieceWeight

            FROM    @ScanList a

            INNER JOIN dbo.PartsWeightUpdate b ON b.ModuleSN = a.ModuleSN

            WHERE   b.KdOrderInfoId = @KdOrderInfoId AND a.MtcComponent LIKE '511%';

        END;



        SELECT  @BoxNetWeight = ISNULL(SUM(ProductWeight * a.RealQty), 0)

        FROM    @ScanList a

        WHERE   a.MtcComponentId = '';



        SELECT  @BoxNetWeight = ISNULL(@BoxNetWeight, 0) + ISNULL(a.ProductWeight, 0) * ISNULL(a.LotQty, 0)

        FROM    (

                  SELECT DISTINCT

                            b.MtcComponentId, a.ProductWeight, CAST(a.RealQty / ISNULL(b.DosageQty, 1) AS INT) AS LotQty

                  FROM      @ScanList a

                  INNER JOIN @KdBoxItem b ON b.KDOrderItemId = a.KDOrderItemId

                  WHERE     b.MtcComponentId <> ''

                ) a;



        UPDATE  a

        SET     a.KDOrderItemId = b.KDOrderItemId, a.ModuleSN = b.ModuleSN

        FROM    @ScanList a

        INNER JOIN @KdBoxItem b ON b.KDOrderItemId = a.KDOrderItemId;



        IF @BoxSN = ''

        BEGIN

            SET @CounterType = @BoxType + 'XHSL' + @OrderName;



            EXEC dbo.TxnBase_GetSNCounter

                @SNCounterName = N'KDOI自动生成箱号' , -- nvarchar(50)

                @CounterType = @CounterType , -- nvarchar(50)

                @OwnerId = N'' , -- nvarchar(30)

                @Year = '' , -- char(4)

                @Month = '' , -- char(2)

                @Week = '' , -- char(2)

                @Day = '' , -- char(2)

                @SNCounter = @BoxCounter OUTPUT; -- bigint



            SET @BoxSN = @BoxType + 'XHSL' + REPLACE(@OrderName, '-', '#') + RIGHT('00000' + CAST(@BoxCounter AS NVARCHAR(50)),

                                                                                   5);

            SET @BoxNumber = @BoxType + '/' + CAST(@BoxCounter AS NVARCHAR(50));



            EXEC SysGetObjectPKId

                '' ,

                'KDBoxInfo' ,

                @KDBoxInfoId OUTPUT;



            INSERT  INTO KDBoxInfo ( KDBoxInfoId, KDOrderInfoId, OrderName, BoxSN, BoxNumber, BoxLevel, BoxType,

                                     BoxLength, BoxWidth, BoxHeight, NetWeight, Weight, GrossWeight, CreateUserId,

                                     CState, SourceType )

            VALUES  ( @KDBoxInfoId, @KdOrderInfoId, 'SL' + @OrderName, @BoxSN, @BoxNumber, 'A0', @BoxType, @Length,

                      @Width, @Height, ISNULL(@BoxNetWeight, 0), ISNULL(@Weight, 0),

                      ISNULL(@BoxNetWeight, 0) + ISNULL(@Weight, 0), @I_OrBitUserId, 0, @I_PlugInCommand);

        END;

        ELSE

        BEGIN

            SELECT  @KDBoxInfoId = KDBoxInfoId

            FROM    dbo.KDBoxInfo

            WHERE   BoxSN = @BoxSN;



            UPDATE  dbo.KDBoxInfo

            SET     NetWeight = ISNULL(NetWeight, 0) + @BoxNetWeight,

                    GrossWeight = ISNULL(GrossWeight, 0) + @BoxNetWeight

            WHERE   KDBoxInfoId = @KDBoxInfoId;



			--IF @I_OrBitUserName = '1001942'

			--BEGIN

			--	PRINT @BoxNetWeight



			--	RETURN 0;

			--END

        END;



        UPDATE  KDOrderInfo

        SET     BoxCounter = ISNULL(BoxCounter, 0) + 1

        WHERE   KDOrderInfoId = @KdOrderInfoId;



        UPDATE  @ScanList

        SET     Seq = @Seq, @Seq = @Seq + 1;



        INSERT  INTO @TempPKId ( Seq, PKId )

                EXEC dbo.SysGetBatchObjectPKId

                    @ObjectId = '' ,

                    @ObjectName = N'KDBoxItem' ,

                    @RowCount = @Seq;



        IF EXISTS ( SELECT  a.ProductId, COUNT(DISTINCT b.ModuleSN)

                    FROM    @ScanList a

                    INNER JOIN @KdBoxItem b ON b.KDOrderItemId = a.KDOrderItemId

                    GROUP BY a.ProductId

                    HAVING  COUNT(DISTINCT b.ModuleSN) > 1 )

        BEGIN

            DELETE  FROM @KdBoxItem

            WHERE   ModuleSN <> @ModuleSNN;

        END;



		--IF @I_OrBitUserName = '1001942'

		--BEGIN

			

		--	SELECT *

		--	FROM @ScanList A



		--	SELECT  b.PKId, @KdOrderInfoId, @KDBoxInfoId, a.ProductId, a.RealQty, 0, @I_OrBitUserId, GETDATE(),

  --                      a.ProductName, a.KDOrderItemId, a.ProductWeight,

  --                      IIF(c.MtcComponentId <> '', a.ProductWeight, a.ProductWeight * a.RealQty),

  --                      IIF(c.MtcComponentId <> '', a.ProductWeight, a.ProductWeight * a.RealQty), a.ModuleSN, '否', 0

  --              FROM    @ScanList a

  --              INNER JOIN @TempPKId b ON b.Seq = a.Seq

  --              INNER JOIN @KdBoxItem c ON c.KDOrderItemId = a.KDOrderItemId;



		--	RETURN 0;

		--END



		--SELECT '111'



		--SELECT * FROM  @ScanList 



		--SELECT * FROM @TempPKId

		--SELECT * FROM @KdBoxItem



		--SELECT '111'





		--RETURN



		

        INSERT  INTO dbo.KDBoxItem ( KDBoxItemId, KDOrderInfoId, KDBoxInfoId, ProductId, RealQty, IsCancel, CreateUserId,

                                     CreateDate, ModuleName, KDOrderItemId, PieceWeight, TotalWeight, BGrossWeight,

                                     ModuleSN, IsGift, GiftQty, remark )

                SELECT  b.PKId, @KdOrderInfoId, @KDBoxInfoId, a.ProductId, a.RealQty, 0, @I_OrBitUserId, GETDATE(),

                        a.ProductName, a.KDOrderItemId, a.ProductWeight,

                        IIF(c.MtcComponentId <> '', a.ProductWeight, a.ProductWeight * a.RealQty),

                        IIF(c.MtcComponentId <> '', a.ProductWeight, a.ProductWeight * a.RealQty), a.ModuleSN, '否', 0,

                        '散件装箱'

                FROM    @ScanList a

                INNER JOIN @TempPKId b ON b.Seq = a.Seq

                INNER JOIN @KdBoxItem c ON c.KDOrderItemId = a.KDOrderItemId;



        INSERT  INTO dbo.PartsWeightUpdate ( PartsWeightUpdateId, KdOrderInfoId, KdOrderItemId, OrderName, ProductName,

                                             Operator, OriginalPieceWeight, SamplingNumber, PieceWeight, PackingNumber,

                                             PackingWeight, WeightStr, QuantityStr, CreateUserId, CreateDate, ModuleSN )

                SELECT  dbo.Fn_GetObjectPKId(12, 'PartsWeightUpdate', NEXT VALUE FOR dbo.PartsWeightUpdate_PK),

                        @KdOrderInfoId, a.KDOrderItemId, 'SL' + @OrderName, a.ProductName, @Operator, 0, a.RealQty,

                        a.ProductWeight, 0, 0, '', NULL, @I_OrBitUserId, GETDATE(), a.ModuleSN

                FROM    @ScanList a

                LEFT JOIN dbo.PartsWeightUpdate b ON b.KdOrderInfoId = @KdOrderInfoId AND b.ModuleSN = a.ModuleSN

                WHERE   b.PartsWeightUpdateId IS NULL;



        SET @Seq = 0;

        UPDATE  @ScanSNTable

        SET     Seq = @Seq, @Seq = @Seq + 1;



        DELETE  FROM @TempPKId;



        INSERT  INTO @TempPKId ( Seq, PKId )

                EXEC dbo.SysGetBatchObjectPKId

                    @ObjectId = '' ,

                    @ObjectName = N'ShipBox' ,

                    @RowCount = @Seq;

		

        INSERT  INTO dbo.ShipBox ( ShipBoxId, BoxSN, LotId, LotSN, ProductId, ResourceId, UserId, IsCancel, CreateDate,

                                   Operator, Qty )

                SELECT  b.PKId, @BoxSN, '', a.LotSN, ProductId, @I_ResourceId, @I_OrBitUserId, 0, GETDATE(), @Operator,

                        a.LotQty

                FROM    @ScanSNTable a

                INNER JOIN @TempPKId b ON b.Seq = a.Seq;

		

        UPDATE  b

        SET     IsIssueToPickingList = 1, isissued = 1, issuedoperator = @Operator, IsStorage = 0,

                b.remark = LEFT(@BoxSN + '/' + b.remark, 100)

        FROM    @ScanSNTable a

        INNER JOIN dbo.WW_RMInventory b ON b.LotSN = a.LotSN;



        -- 装箱完成后回写订单状态：所有非 508 开头的明细 已包装数量 = 元件总数 时置 MainState = '7'
        IF ISNULL(@SKDOrderInfoId, '') <> ''
           AND EXISTS ( SELECT 1
                        FROM   dbo.SKDOrderInfo WITH (NOLOCK)
                        WHERE  SKDOrderInfoId = @SKDOrderInfoId
                          AND  ISNULL(MainState, '') <> '7' )
        BEGIN
            UPDATE  dbo.SKDOrderInfo
            SET     MainState = '7'
            WHERE   SKDOrderInfoId = @SKDOrderInfoId
              AND   ISNULL(MainState, '') <> '7'
              AND   EXISTS ( SELECT 1
                             FROM   dbo.SKDOrderItem si WITH (NOLOCK)
                             WHERE  si.SKDOrderInfoId = @SKDOrderInfoId
                               AND  ISNULL(LTRIM(RTRIM(si.MtcPartNo)), '') NOT LIKE '508%'
                               AND  ISNULL(si.TotalQty, 0) > 0 )
              AND   NOT EXISTS ( SELECT 1
                                 FROM   dbo.SKDOrderItem si WITH (NOLOCK)
                                 OUTER APPLY ( SELECT SUM(kbi.RealQty) AS RealQty
                                               FROM   dbo.KDOrderItem ko WITH (NOLOCK)
                                               INNER JOIN dbo.KDBoxItem kbi WITH (NOLOCK)
                                                       ON kbi.KDOrderItemId = ko.KDOrderItemId
                                               INNER JOIN dbo.KDBoxInfo kb WITH (NOLOCK)
                                                       ON kb.KDBoxInfoId = kbi.KDBoxInfoId
                                               WHERE  ko.SKDOrderItemId = si.SKDOrderItemId
                                                 AND  ko.IsCancel = 0
                                                 AND  kbi.IsCancel = 0
                                                 AND  kbi.IsGift = N'否'
                                                 AND  kb.IsCancel = 0 ) p
                                 WHERE  si.SKDOrderInfoId = @SKDOrderInfoId
                                   AND  ISNULL(LTRIM(RTRIM(si.MtcPartNo)), '') NOT LIKE '508%'
                                   AND  ISNULL(p.RealQty, 0) <> ISNULL(si.TotalQty, 0) );
        END;

        SELECT  '' AS LotSNStr, '' AS ScanSN;

        

        SET @I_ExceptionFieldName = 'ScanSN';

        SET @I_ReturnMessage = 'ServerMessage:箱号[' + @BoxSN + ']生成成功!';

        RETURN 0;

    END;



    RETURN 0;



END;

















-- 1003076 2026-11-13 SKD4散件装箱净重五位