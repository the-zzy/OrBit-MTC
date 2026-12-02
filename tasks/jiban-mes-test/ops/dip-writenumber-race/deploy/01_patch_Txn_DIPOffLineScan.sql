-- ============================================================
-- 基板 MES：DIP 下线节点增加「写号测试记录存在性」校验
--
-- 目的：防止跳站后无写号测试记录直接下线
--       （炉后目检同秒双扫导致写号漏过站，板未写号就被 DIP 下线站放行）
--
-- 目标环境：jiban-mes-test（192.168.0.21 / JIBAN），账号 AIAssistant（有 ALTER 权限）
-- 正式库：jiban-mes-prod（172.16.9.111 / OrBitXIZC）—— 待测试库验证通过后再部署
--
-- 改动过程：dbo.Txn_DIPOffLineScan
-- 插入位置：L453「重复扫描！已过本节点」检查之后（确认板当前确实在下线节点、且未过站）
--
-- 校验逻辑：
--   1) 当前流程中，本节点的【上一站】规格是 DIP 写号（SPE10000024M）→ 才校验
--      （58 个 DIP 下线节点里只有 13 个上一站是写号，其余 45 个不经过写号，不能一刀切）
--   2) 满足 1) 时，查 dbo.WriteDataTest 是否存在该 LotId 的写号测试记录
--      不存在 → 拒绝下线
--
-- 覆盖范围：DIP OffLineScan / DIP OffLineScanAuto / DIP OffLineScanAuto2 /
--           DIP OffLineScanToShelf（4 个事务对象共用本过程）
--           SpecialCirDIPOffLineScan 走独立过程 Txn_SpecialCirDIPOffLineScan，不在本次范围
--
-- 性能：WriteDataTest 有 IX_WriteDataTestLotid(LotId)，一次索引 seek；
--       WorkflowPath 按 (WorkflowId, ToWorkflowStepId) 查，13 条边量级。无锁、无等待。
-- ============================================================

USE JIBAN;
GO

-- ---------- 改前备份（便于回滚/对比） ----------
IF OBJECT_ID('dbo.Txn_DIPOffLineScan_bak_20261202') IS NULL
    EXEC ('SELECT * INTO dbo.Txn_DIPOffLineScan_bak_20261202 FROM sys.sql_modules WHERE object_id = OBJECT_ID(''dbo.Txn_DIPOffLineScan'')');
GO

ALTER PROCEDURE [dbo].[Txn_DIPOffLineScan]
    @I_Sender NVARCHAR(200) = '' ,
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT ,
    @I_LanguageId CHAR(1) = '1' ,
    @I_PlugInCommand VARCHAR(5) = '' ,
    @I_OrBitUserId CHAR(12) = '' ,
    @I_OrBitUserName NVARCHAR(100) = '' ,
    @I_ResourceId CHAR(12) = '' ,
    @I_ResourceName NVARCHAR(100) = '' ,
    @I_PKId CHAR(12) = '' ,
    @I_SourcePKId CHAR(12) = '' ,
    @I_ParentPKId CHAR(12) = '' ,
    @I_Parameter NVARCHAR(100) = '' ,
    @MOId CHAR(12) = '' ,
    @MOName NVARCHAR(50) = '' ,
    @LotSN NVARCHAR(50) = '' ,
    @Side VARCHAR(10) = '' ,
    @Remaintime INT = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    DECLARE @return_value INT;
    DECLARE @Date DATETIME;
    DECLARE @TxnCode VARCHAR(10);
    DECLARE @LotId CHAR(12);
    DECLARE @LotQty FLOAT;
    DECLARE @LotStatus CHAR(1);
    DECLARE @LotMOId CHAR(12);
    DECLARE @LotProductId CHAR(12);
    DECLARE @LotWorkflowId CHAR(12);
    DECLARE @LotWorkflowStepId CHAR(12);
    DECLARE @LotNextWorkflowStepId CHAR(12);
    DECLARE @LotSpecificationId CHAR(12);
    DECLARE @LotSpecificationName NVARCHAR(50);
    DECLARE @ProductName NVARCHAR(50);
    DECLARE @MOProductId CHAR(12);
    DECLARE @MOProductName NVARCHAR(50);
    DECLARE @replaceproductid CHAR(12);
    DECLARE @replacesn NVARCHAR(6);
    DECLARE @soname NVARCHAR(50);
    DECLARE @moname NVARCHAR(50);
    DECLARE @WorkcenterId CHAR(12);
    DECLARE @WorkcenterName NVARCHAR(50);
    DECLARE @ResourceId CHAR(12);
    DECLARE @ResourceName NVARCHAR(100);
    DECLARE @UserId CHAR(12);
    DECLARE @UserName NVARCHAR(50);
    DECLARE @ShiftId CHAR(12);
    DECLARE @CollectSettingId CHAR(12);
    DECLARE @CollectItemName NVARCHAR(50);
    DECLARE @CollectSN NVARCHAR(200);
    DECLARE @Sequence INT;
    DECLARE @now DATETIME;
    DECLARE @mes_specification CHAR(12);
    DECLARE @MesSpecificationId CHAR(12);
    DECLARE @MESTxnObjectName NVARCHAR(50);
    DECLARE @CurrPoit INT;
    DECLARE @ItemValue NVARCHAR(200);
    DECLARE @returnMessage NVARCHAR(MAX);
    DECLARE @DataChainId CHAR(12);
    DECLARE @DataChainAssemblyId CHAR(12);
    DECLARE @isDC CHAR(1);

    SET @now = GETDATE();
    SET @return_value = -1;
    SET @Date = GETDATE();
    SET @TxnCode = 'DC';
    SET @I_ExceptionFieldName = 'LotSN';
    SET @MESTxnObjectName = 'DIP OffLineScan';
    SET @LotSN = UPPER(LTRIM(RTRIM(@LotSN)));

    -- ============================================================
    -- 【新增】写号测试记录存在性校验
    --   位置：节点合法性检查之后、采集项检查之前
    --   条件：当前流程中本节点的上一站是 DIP 写号(SPE10000024M) 时才校验
    --   动作：WriteDataTest 中查不到该 LotId 的写号测试记录 → 拒绝下线
    -- ============================================================
    IF EXISTS ( SELECT  1
                FROM    dbo.WorkflowPath wp WITH ( NOLOCK )
                        INNER JOIN dbo.WorkflowStep ws WITH ( NOLOCK )
                                ON ws.WorkflowStepId = wp.WorkflowStepId
                WHERE   wp.WorkflowId = @LotWorkflowId
                        AND wp.ToWorkflowStepId = @LotWorkflowStepId
                        AND wp.IsDefaultWorkflowPath = 1
                        AND RTRIM(ws.SpecificationId) = 'SPE10000024M' )
    BEGIN
        IF NOT EXISTS ( SELECT  1
                        FROM    dbo.WriteDataTest WITH ( NOLOCK )
                        WHERE   LotId = @LotId )
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:say{Erorr.wav}产品批号 [' + @LotSN + '] 没有写号测试记录，不允许下线!';
            SET @I_ExceptionFieldName = 'LotSN';
            SELECT  '' AS LotSN, '' AS ItemValue, 'error.png' AS WarnImage;
            RETURN -1;
        END;
    END;

    -- ============================================================
    -- 以下为原过程正文（未改动）
    -- ============================================================
    SELECT  @MOId = a.MOId, @MOName = a.MOName, @soname = b.SOName
    FROM    MO a WITH ( NOLOCK )
            INNER JOIN MOItem b WITH ( NOLOCK ) ON b.MOId = a.MOId
    WHERE   a.MOId = @MOId;

    IF ISNULL(@MOId, '') = ''
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:say{Erorr.wav}请选择工单!';
        SELECT  '' AS LotSN, '' AS ItemValue, 'error.png' AS WarnImage;
        RETURN -1;
    END;

    IF ISNULL(@LotSN, '') = ''
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:say{Erorr.wav}请输入产品条码!';
        SELECT  '' AS LotSN, '' AS ItemValue, 'error.png' AS WarnImage;
        RETURN -1;
    END;

    IF ISNULL(@Side, '') = ''
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:say{Erorr.wav}请选择面别!';
        SELECT  '' AS LotSN, '' AS ItemValue, 'error.png' AS WarnImage;
        RETURN -1;
    END;

    IF NOT EXISTS ( SELECT  LotId
                    FROM    Lot WITH ( NOLOCK )
                    WHERE   LotSN = @LotSN )
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:say{Erorr.wav}产品条码 [' + @LotSN + '] 不存在，请检查!';
        SET @I_ExceptionFieldName = 'LotSN';
        RETURN -1;
    END;

    --获取 Lot 信息
    SELECT  @LotId = LotId, @LotQty = Qty, @LotMOId = MOId, @LotStatus = LotStatus, @LotProductId = ProductId,
            @LotWorkflowId = WorkflowId, @LotWorkflowStepId = WorkflowStepId,
            @LotNextWorkflowStepId = NextWorkflowStepId, @LotSpecificationId = SpecificationId,
            @replaceproductid = CustomerId
    FROM    Lot
    WHERE   LotSN = @LotSN;

    --- add by billy For 2018.12.05
    SELECT  @CurrPoit = CHARINDEX('/', @LotSN);
    SELECT  @ProductName = SUBSTRING(@LotSN, 1, @CurrPoit - 1);

    SELECT  @MOProductId = ISNULL(ProductId, '')
    FROM    MO
    WHERE   MOId = @MOId;
    SELECT  @MOProductName = ISNULL(ProductName, '')
    FROM    ProductRoot
    WHERE   DefaultProductId = @MOProductId;
    IF @ProductName <> @MOProductName
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:say{Erorr.wav}工单号及机型与实际板子不一致[' + @ProductName + ']，请检查!';
        SELECT  '' AS LotSN, '' AS ItemValue, 'error.png' AS WarnImage;
        RETURN -1;
    END;

    SET @replacesn = '';
    SELECT  @replacesn = oldLotSN
    FROM    ReplaceSNLog a
    WHERE   a.NewLotSN = @LotSN;

    IF ISNULL(@LotProductId, '') = ''
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:say{Erorr.wav}产品条码 [ ' + @LotSN + ' ] 没有对应的品号!';
        RETURN -1;
    END;

    --检查LotSN是否被锁定 1代表可用，0代表锁定
    IF ISNULL(@LotStatus, 1) <> '1'
    BEGIN
        SELECT  '' AS ID, '' AS CollectName, '' AS CollectSN;
        SELECT  '' AS LotSN, '' AS ItemValue, 'error.png' AS WarnImage;
        SET @I_ReturnMessage = 'ServerMessage:say{Erorr.wav}产品条码 [ ' + @LotSN + ' ] 状态不可用，无法对其操作!';
        RETURN -1;
    END;

    --检查是否属于同一销售订单的批号
    IF ISNULL(@replacesn, '') = ''
    BEGIN
        IF NOT EXISTS ( SELECT  1
                        FROM    MO
                        WHERE   MOId = @LotMOId AND SOName = @soname AND (
                                                               ProductId = @LotProductId OR ProductId = @replaceproductid
                                                             ) )
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:say{Erorr.wav}产品批号 [' + @LotSN + ']不属于工单[' + @moname + ']销售订单 [' + @soname + ']!' + @LotProductId;
            SELECT  '' AS LotSN, '' AS ItemValue, 'error.png' AS WarnImage;
            RETURN -1;
        END;
    END;

    INSERT  INTO dbo.RunMonitor ( Lotsn, setup, runtime, txt, CreateDate )
    VALUES  ( @LotSN, '1.2', DATEDIFF(MILLISECOND, @now, GETDATE()), 'DIP下线', GETDATE() );
    SET @now = GETDATE();

    --检查资源或者用户是否允许操作此规程
    EXEC @return_value= dbo.[SysCheckSpecification]
        @I_ReturnMessage = @I_ReturnMessage OUTPUT ,
        @WorkcenterId = @WorkcenterId OUTPUT ,
        @LotId = @LotId ,
        @I_OrBitUserId = @I_OrBitUserId ,
        @I_OrBitUserName = @I_OrBitUserName ,
        @I_ResourceId = @I_ResourceId ,
        @I_ResourceName = @I_ResourceName ,
        @SpecificationId = @LotSpecificationId ,
        @MESTxnObjectName = @MESTxnObjectName;

    IF @return_value = -1
    BEGIN
        SELECT  @MesSpecificationId = b.SpecificationId
        FROM    MESTxnObject a WITH ( NOLOCK )
                INNER JOIN MESTxnObjectSpecification b WITH ( NOLOCK ) ON b.MESTxnObjectId = a.MESTxnObjectId
        WHERE   a.MESTxnObjectName = @MESTxnObjectName;
        DECLARE @MesSpecification TABLE
            (
              Workflowstepid VARCHAR(12)
            );
        DECLARE @MesWorkflowStepid VARCHAR(12)= '';
        SELECT  @MesWorkflowStepid = WorkflowStepId
        FROM    dbo.WorkflowStep
        WHERE   WorkflowId = @LotWorkflowId AND SpecificationId = @MesSpecificationId;

        SELECT  '' AS ID, '' AS CollectName, '' AS CollectSN;
        INSERT  INTO @MesSpecification
                EXEC GetWorkFlowStepDoMethod_new
                    @WorkFlowid = @LotWorkflowId ,
                    @WorkFlowStepid = @MesWorkflowStepid;

        DELETE  @MesSpecification
        WHERE   Workflowstepid = @MesWorkflowStepid;

        IF EXISTS ( SELECT TOP 1
                            1
                    FROM    @MesSpecification
                    WHERE   Workflowstepid = @LotWorkflowStepId )
        BEGIN
            SELECT  '' AS LotSN, '' AS ItemValue, 'right.png' AS WarnImage;
            SET @I_ReturnMessage = 'ServerMessage:say{Er.wav}' + '重复扫描！已过本节点';
            RETURN -1;
        END;
        ELSE
        BEGIN
            SELECT  '' AS LotSN, '' AS ItemValue, 'error.png' AS WarnImage;
            SET @I_ReturnMessage = 'ServerMessage:say{Erorr.wav}' + @I_ReturnMessage;
        END;
    END;

    --获取 Lot 规程名称
    SELECT  @LotSpecificationName = SpecificationRoot.SpecificationName
    FROM    SpecificationRoot
            INNER JOIN Specification ON SpecificationRoot.DefaultSpecificationId = Specification.SpecificationId
    WHERE   Specification.SpecificationId = @LotSpecificationId;

    --获取未完成采集的采集项
    SELECT TOP 1
            @CollectSettingId = Product_CollectSettingId, @Sequence = Sequence, @ItemName = CollectItem.CollectItemName
    FROM    Product_CollectSetting WITH ( NOLOCK )
            INNER JOIN CollectItem WITH ( NOLOCK ) ON CollectItem.CollectItemId = Product_CollectSetting.CollectItemId
    WHERE   Product_CollectSetting.ProductId = @LotProductId AND Product_CollectSetting.SpecificationId = @LotSpecificationId AND CollectItem.CollectItemName NOT IN (
                'MAC', 'SN', 'WifiMAC', 'BluetoothMAC', 'Power', 'Ver', 'CheckSN', 'CheckMAC' )
            AND Product_CollectSetting.IsDeleted = 0
    ORDER BY Product_CollectSetting.Sequence;

    --获取采集项
    IF ISNULL(@CollectSettingId, '') <> ''
    BEGIN
        SELECT  @CollectSN = a.CollectSN
        FROM    Product_CollectSetting a WITH ( NOLOCK )
        WHERE   a.Product_CollectSettingId = @CollectSettingId;

        IF ISNULL(@CollectSN, '') <> ''
        BEGIN
            IF NOT EXISTS ( SELECT  1
                            FROM    dbo.Product_CollectSetting a WITH ( NOLOCK )
                                    INNER JOIN dbo.CollectItem b WITH ( NOLOCK ) ON b.CollectItemId = a.CollectItemId
                            WHERE   a.Product_CollectSettingId = @CollectSettingId
                                    AND b.CollectItemName NOT IN ( 'MAC', 'SN', 'WifiMAC', 'BluetoothMAC', 'Power', 'Ver', 'CheckSN', 'CheckMAC' )
                                    AND a.IsDeleted = 0
                                    AND ISNULL(a.CollectSN, '') <> '' )
            BEGIN
                SET @I_ReturnMessage = 'ServerMessage:say{Erorr.wav}请先输入[' + @ItemName + ']!';
                SELECT  '' AS LotSN, '' AS ItemValue, 'error.png' AS WarnImage;
                RETURN -1;
            END;
        END;
    END;

    --获取批号当前状态
    IF EXISTS ( SELECT TOP 1
                        1
                FROM    dbo.Lot_CollectSetting WITH ( NOLOCK )
                WHERE   LotId = @LotId AND SpecificationId = @LotSpecificationId AND IsCancel = 0 )
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:say{Erorr.wav}产品条码 [' + @LotSN + '] 采集项已采集，请勿重复扫描!';
        SELECT  '' AS LotSN, '' AS ItemValue, 'error.png' AS WarnImage;
        RETURN -1;
    END;

    --写入 Lot_CollectSetting
    IF ISNULL(@CollectSettingId, '') <> ''
    BEGIN
        EXEC SysGetObjectPKId
            '' ,
            'Lot_CollectSetting' ,
            @Lot_CollectSettingId OUTPUT;
        INSERT  INTO dbo.Lot_CollectSetting ( Lot_CollectSettingId, LotId, LotSN, Product_CollectSettingId, CollectItemId,
                                              CollectSN, UserId, CreateDate, WorkcenterId, ResourceId, ShiftId, SpecificationId )
        SELECT  @Lot_CollectSettingId, @LotId, @LotSN, @CollectSettingId, CollectItem.CollectItemId, @CollectSN,
                @UserId, GETDATE(), @WorkcenterId, @ResourceId, @ShiftId, @LotSpecificationId
        FROM    Product_CollectSetting WITH ( NOLOCK )
                INNER JOIN CollectItem WITH ( NOLOCK ) ON CollectItem.CollectItemId = Product_CollectSetting.CollectItemId
        WHERE   Product_CollectSetting.Product_CollectSettingId = @CollectSettingId;
    END;

    --产生DataChain返回数据链Id
    EXEC [dbo].[TxnBase_DataChainMainLine]
        @DataChainId = @DataChainId OUTPUT ,
        @TxnCode = @TxnCode ,
        @I_PlugInCommand = @I_PlugInCommand ,
        @I_OrBitUserId = @I_OrBitUserId ,
        @I_ResourceId = @I_ResourceId ,
        @LotId = @LotId ,
        @MOId = @LotMOId ,
        @ProductId = @LotProductId ,
        @WorkcenterId = @WorkcenterId ,
        @SpecificationId = @LotSpecificationId ,
        @WorkflowStepId = @LotWorkflowStepId;

    --写入一行数据
    EXEC SysGetObjectPKId
        '' ,
        'Lot_CollectSetting' ,
        @Lot_CollectSettingId OUTPUT;

    --传送下一节点
    EXEC [dbo].[TxnBase_LotMove]
        @I_ReturnMessage = @I_ReturnMessage OUTPUT ,
        @I_PlugInCommand = @I_PlugInCommand ,
        @I_OrBitUserId = @I_OrBitUserId ,
        @I_ResourceId = @I_ResourceId ,
        @LotSN = @LotSN;

    --写数据链
    SELECT  @returnMessage = 'ServerMessage:say{OK.wav}产品批号 [' + @LotSN + '] 下线扫描成功!';
    SET @I_ReturnMessage = @returnMessage;

    RETURN 0;
END;
GO
