
-- =============================================
-- Author:		<Wang AL>
-- Create date: <2019-03-06>
-- Description:	SMT上料检查_PDA
-- Remark:
-- =============================================
CREATE    PROCEDURE [dbo].[PDA_SMTOnLineVerify]
    @I_Sender NVARCHAR(200) = '' ,                --客户端执行按钮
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
    @MOName NVARCHAR(50) = '' ,
    @MachineNumber NVARCHAR(50) = '' ,
    @Side VARCHAR(50) = '' ,
    @ScanSN NVARCHAR(200) = '' ,
    @Operator NVARCHAR(50) = '' ,
    @SLotNO VARCHAR(50) = '' ,
    @ProductName VARCHAR(50) = '' ,
    @MakeupNumber INT = 0 ,
    @MOId NVARCHAR(12) = 0 ,
    @MOQtyRequired FLOAT = 0 ,
    @ProductId NVARCHAR(12) = '' ,
    @Workcenter_MachineId NVARCHAR(12) = '' ,
    @WorkcenterId NVARCHAR(12) = '' ,
    @WorkcenterName NVARCHAR(50) = '' ,
    @MachineModel NVARCHAR(50) = '' ,
    @SMTMountId NVARCHAR(12) = '' ,
    @SMTMountName NVARCHAR(50) = '' ,
    @SMTType NVARCHAR(20) = '' ,
    @ScanProductId VARCHAR(MAX) = ''
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    DECLARE @Enter NVARCHAR(50);
    DECLARE @SMTMountItemId CHAR(12);
    DECLARE @MLotId CHAR(12);
    DECLARE @MLotSN NVARCHAR(50);
    DECLARE @MLotStatus CHAR(1);
    DECLARE @MLotQty DECIMAL(18, 4);
    DECLARE @MProductId CHAR(12);
    DECLARE @MProductName NVARCHAR(50);
    DECLARE @SMTOnLineVerifyId VARCHAR(20)= '';
    DECLARE @MOLotOnRecordId CHAR(12);
    DECLARE @SMTOnLineVerifyCN INT;
    DECLARE @SProductId CHAR(12);  --站位物料
    DECLARE @IsReplace BIT; --是否替代物料
    DECLARE @TempMOId CHAR(12);
    DECLARE @TempSLotNO VARCHAR(10);
    DECLARE @TempMachineNumber VARCHAR(20);
    DECLARE @TempMOName NVARCHAR(50);
    DECLARE @WorkcenterWIPId CHAR(12);
    DECLARE @MOItemTaskId CHAR(12);  --工单任务ID
    DECLARE @FeederNumber NVARCHAR(50);
    DECLARE @ContrastSLotNO NVARCHAR(50); --对照站位
    DECLARE @ReplaceGroup NVARCHAR(30);
    DECLARE @MOFeederRecordId CHAR(12);
    DECLARE @LotSpecificationId CHAR(12);
    DECLARE @BaseQty DECIMAL(18, 4);
    DECLARE @VendorId CHAR(12);               --厂商ID
    DECLARE @ProductionLotNO NVARCHAR(50);    --生产批次
    DECLARE @CanuseNumber INT;  --飞达使用次数
    DECLARE @iscancle BIT;
    DECLARE @MtMOId NVARCHAR(12);
    DECLARE @capacity INT;
    DECLARE @ovedue INT= 0;
    DECLARE @OKProductId VARCHAR(MAX);
    DECLARE @MaxSeq INT= 0;
    DECLARE @NextSLotNO VARCHAR(10)= '';
	DECLARE @IsExistsReplace BIT = 0 --是否存在替代料

    SET @CanuseNumber = 0;
    SET @ScanSN = UPPER(LTRIM(RTRIM(@ScanSN)));
    SET @SLotNO = UPPER(LTRIM(RTRIM(@SLotNO)));
    SET @MachineNumber = UPPER(LTRIM(RTRIM(@MachineNumber)));

    SET @I_ExceptionFieldName = 'ScanSN';
    SET @Enter = '';	
    SET @MProductId = '';
    SET @MProductName = '';
    SET @MLotId = '';
    SET @MLotSN = '';
    SET @MLotStatus = '';
    SET @SMTMountItemId = '';
    SET @MOLotOnRecordId = '';
    SET @SMTOnLineVerifyCN = 0;
    SET @SProductId = '';
    SET @IsReplace = 0;		
    SET @TempMOId = '';
    SET @TempSLotNO = '';
    SET @TempMachineNumber = '';
    SET @TempMOName = '';
    SET @WorkcenterWIPId = '';
    SET @MakeupNumber = 1;
    SET @MOItemTaskId = '';
    SET @FeederNumber = '';
	--set @SMTType=''
    SET @ContrastSLotNO = '';
    SET @ReplaceGroup = '';
    SET @MOFeederRecordId = '';
    SET @LotSpecificationId = '';
    SET @BaseQty = 0;
    SET @VendorId = '';              --厂商ID
    SET @ProductionLotNO = '';    --生产批次


	--点击的是清空数据方法
    IF ISNULL(@ScanSN, '') = 'CMDClear' OR ISNULL(@ScanSN, '') = '...'
    BEGIN 
        SELECT  '' AS WorkcenterName, '' AS SMTMountName, '' AS MachineNumber, '' AS SLotNO, '' AS ScanSN,
                '' AS ScanProductId, '' AS MOId, '' AS MOName;
        SET @I_ReturnMessage = 'ServerMessage:已清空，请扫描机台号!' + @Enter;
        SET @I_ExceptionFieldName = 'ScanSN';
        RETURN 0;
    END;

	--资源是否维护
    IF ISNULL(@I_ResourceId, '') = ''
    BEGIN
        SELECT  '' AS WorkcenterName, '' AS SMTMountName, '' AS MachineNumber, '' AS SLotNO, '' AS ScanSN;
        SET @I_ReturnMessage = 'ServerMessage:资源 [' + @I_ResourceName + '] 未在系统中维护，不允许操作!' + @Enter;
        RETURN -1;
    END;

	--工单号不能为空
    IF ISNULL(@MOName, '') = ''
    BEGIN
        SELECT  '' AS ScanSN;
        SET @I_ReturnMessage = 'ServerMessage:请输入工单号!' + @Enter;
        SET @I_ExceptionFieldName = 'MOName';
        RETURN -1;
    END;
	  
    IF @I_Sender = 'PutMaterialbefore'
    BEGIN
        SELECT  @MOId = MOId, @MOQtyRequired = MOQtyRequired, @ProductId = ProductId
        FROM    MO
        WHERE   MOName='00'+ @MOName;

        IF ISNULL(@MOId, '') = ''
        BEGIN
            SELECT  '' AS ScanSN;
            SET @I_ReturnMessage = 'ServerMessage:工单 [' + @MOName + '] 无效，请检查!' + @Enter;
            SET @I_ExceptionFieldName = 'MOName';
            RETURN -1;
        END;

        SELECT  @ProductName = ProductRoot.ProductName, @MakeupNumber = Product.MakeupNumber
        FROM    ProductRoot WITH ( NOLOCK )
        INNER JOIN Product ON ProductRoot.ProductRootId = Product.ProductRootId
        WHERE   Product.ProductId = @ProductId;  --or  Product.ProductId = @refproductid

        SELECT  @MOId AS Moid, @MOQtyRequired AS MOQtyRequired, @ProductId AS ProductId, @ProductName AS productname;
        SET @I_ReturnMessage = 'ServerMessage:找到工单 [' + @MOName + '] 有效，请继续下一步!' + @Enter;
        SET @I_ExceptionFieldName = 'Operator';
        RETURN 0;
    END;

	--作业员不能为空
    IF ISNULL(@Operator, '') = ''
    BEGIN
        SELECT  '' AS ScanSN;
        SET @I_ReturnMessage = 'ServerMessage:请输入作业员工号!' + @Enter;
        SET @I_ExceptionFieldName = 'MOName';
        RETURN -1;
    END;

	--面别不能为空
    IF ISNULL(@Side, '') = ''
    BEGIN
        SELECT  '' AS ScanSN;
        SET @I_ReturnMessage = 'ServerMessage:请选择面别!' + @Enter;
        SET @I_ExceptionFieldName = 'Side';
        RETURN -1;
    END;

	--工单是否存在
    IF ISNULL(@MOId, '') = ''
    BEGIN
        IF NOT EXISTS ( SELECT TOP 1
                                MOId
                        FROM    MO
                        WHERE  MOName ='00'+ @MOName )
        BEGIN
            SELECT  '' AS ScanSN;
            SET @I_ReturnMessage = 'ServerMessage:工单 [' + @MOName + '] 无效，请检查!' + @Enter;
            SET @I_ExceptionFieldName = 'MOName';
            RETURN -1;
        END;
    END; 

	--作业员是否存在
    IF NOT EXISTS ( SELECT TOP 1
                            PersonInfoId
                    FROM    PersonInfo
                    WHERE   PersonNumber = @Operator AND IsActivity = 1 )
    BEGIN
        SELECT  '' AS ScanSN;
        SET @I_ReturnMessage = 'ServerMessage:作业员工号 [' + @Operator + '] 无效，请检查!' + @Enter;
        SET @I_ExceptionFieldName = 'Operator';
        RETURN -1;
    END;

	--获取工单信息

	--扫机台
    IF ISNULL(@MachineNumber, '') = ''
    BEGIN		
	     
		--获取产品信息
        IF ISNULL(@MOId, '') = '' OR ISNULL(@ProductName, '') = ''
        BEGIN
            SELECT  @MOId = MOId, @MOQtyRequired = MOQtyRequired, @ProductId = ProductId
            FROM    MO
            WHERE   MOName ='00'+ @MOName;

            SELECT  @ProductName = ProductRoot.ProductName, @MakeupNumber = Product.MakeupNumber
            FROM    ProductRoot WITH ( NOLOCK )
            INNER JOIN Product ON ProductRoot.ProductRootId = Product.ProductRootId
            WHERE   Product.ProductId = @ProductId; --or Product.ProductId=@refproductid
            SELECT  @MOId AS moid, @ProductId AS productid, @ProductName AS productname;
        END;	

        SET @MachineNumber = @ScanSN;

		--检查机台编号是否存在
        IF NOT EXISTS ( SELECT TOP 1
                                Workcenter_MachineId
                        FROM    Workcenter_Machine
                        WHERE   MachineNumber = @MachineNumber )
        BEGIN
            SELECT  '' AS ScanSN;
            SET @I_ReturnMessage = 'ServerMessage:机台编号 [' + @MachineNumber + '] 不存在，请检查!' + @Enter;
            SET @I_ExceptionFieldName = 'ScanSN';
            RETURN -1;
        END;

		--获取工作中心、机台编号信息
        SELECT TOP 1
                @WorkcenterId = Workcenter_Machine.WorkcenterId, @WorkcenterName = Workcenter.WorkcenterName,
                @MachineModel = Workcenter_Machine.MachineModel
        FROM    Workcenter_Machine WITH ( NOLOCK )
        INNER JOIN Workcenter ON Workcenter.WorkcenterId = Workcenter_Machine.WorkcenterId
        WHERE   MachineNumber = @MachineNumber;

        IF ISNULL(@WorkcenterId, '') = ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:机台编号 [' + @ScanSN + '] 未维护拉别，请检查!' + @Enter;
            SET @I_ExceptionFieldName = 'ScanSN';
            RETURN -1;
        END;

		--获取料站表信息
        SET @SMTMountName = '';
        SET @SMTMountId = '';
		-- add 2017.12.23  billy  
		--首先使用工单号+料号+面别+机器型号查料站表，如有就直接用 ，如果没有则使用料号+面别+机器型号且正式料站表优先
		--  这是第一个条件，如果这个条件有值则不会再执行第二个查询
        SELECT TOP 1
                @SMTMountId = SMTMount.SMTMountId, @SMTMountName = SMTMount.SMTMountName, @SMTType = SMTMount.SMTType,
                @MtMOId = MOId
        FROM    SMTMount
        WHERE   ProductId = @ProductId AND Side = @Side AND MachineModel = @MachineModel AND MOId = @MOId AND IsActivity = 1
        ORDER BY MOId;

		--如有就直接用 ，如果没有则使用料号+面别+机器型号且正式料站表优先
		---这是第一个查询没有结查的情况下才会执行
        IF ISNULL(@SMTMountId, '') = ''
        BEGIN
            SELECT TOP 1
                    @SMTMountId = SMTMount.SMTMountId, @SMTMountName = SMTMount.SMTMountName,
                    @SMTType = SMTMount.SMTType, @MtMOId = MOId
            FROM    SMTMount
            WHERE   ProductId = @ProductId AND Side = @Side AND MachineModel = @MachineModel AND ISNULL(MOId, '') = '' AND IsActivity = 1
            ORDER BY MOId;
        END;
		---如果第二个条件还是没有取得料站表，则报错
        IF ISNULL(@SMTMountId, '') = ''
        BEGIN
            SELECT  '' AS WorkcenterName, '' AS SMTMountName, '' AS MachineNumber, '' AS SLotNO, '' AS ScanSN;
            SET @I_ReturnMessage = 'ServerMessage:没找到产品 [' + @ProductName + '] 面别 [' + @Side + '] 机台 [' + @ScanSN + '] 对应的料站表，请检查!' + @Enter;
            SET @I_ExceptionFieldName = 'ScanSN';
            RETURN -1;
        END;

        SELECT  @capacity = StandardCapacity
        FROM    SMTCapacity
        WHERE   ProductId = @ProductId AND Side = @Side AND LEFT(WorkCenterModel, 2) = LEFT(@MachineModel, 2);
		--返回界面数据
		
        SELECT  @SMTMountName AS SMTMountName, @capacity AS capacity, @MachineNumber AS MachineNumber, '' AS SLotNO,
                '' AS ScanSN, @WorkcenterName AS WorkcenterName, @MOId AS MOID, @ProductId AS ProductId,
                @MOQtyRequired AS MOQtyRequired, @ProductName AS ProductName, @MakeupNumber AS MakeupNumber,
                @WorkcenterId AS WorkcenterId, @MachineModel AS MachineModel, @SMTMountId AS SMTMountId,
                @SMTType AS SMTTyep;    
			            
        SET @I_ReturnMessage = 'ServerMessage:机台编号有效[' + @SMTMountName + '] ，请扫描物料!' + @MachineNumber + @Enter;
        SET @I_ExceptionFieldName = 'ScanSN';
        RETURN 0;

    END;
	IF LEN(@ScanSN) > 50 AND CHARINDEX('/', @ScanSN) >= 16   -- IC 合并
        BEGIN
         IF EXISTS ( SELECT TOP 1
                                1
                        FROM    dbo.SMTICBurnMerge WITH ( NOLOCK )
                        WHERE   SMTICLotNo = LEFT(@ScanSN, CHARINDEX('/', @ScanSN) - 1) )
            BEGIN
                SET @ScanSN = LEFT(@ScanSN, CHARINDEX('/', @ScanSN) - 1);
            END;
        END;


	
	--获取发料表数据
    SELECT TOP 1
            @MLotSN = WW.LotSN, @MLotStatus = WW.LotStatus, @MLotQty = WW.LotQty, @MProductId = WW.ProductId,
            @iscancle = WW.IsCancel
    FROM    WW_RMInventory WW WITH ( NOLOCK )
    WHERE   LotSN = @ScanSN; 

    SELECT  @OKProductId = ISNULL(@ScanProductId, '');

    IF ISNULL(@ScanProductId, '') = ''
        SELECT  @ScanProductId = @MProductId;
    ELSE
        SELECT  @ScanProductId = @ScanProductId + ',' + @MProductId;

-- Add by Wang AL 如果没有上料记录，就报错
    IF NOT EXISTS ( SELECT  1
                    FROM    dbo.MOLotOnRecord WITH ( NOLOCK )
                    WHERE   LotSN = @ScanSN )
    BEGIN 
        SELECT  '' AS SLotNO, '' AS ScanSN, @OKProductId AS ScanProductId;
        SET @I_ReturnMessage = 'ServerMessage:物料[' + @ScanSN + '] ，没有上料记录, 检查不通过！' + @MachineNumber + @Enter;
        SET @I_ExceptionFieldName = 'ScanSN';
        RETURN -1;
	
    END;
	
	-- 保存预置的 料号表
    DECLARE @TempSMTMountItem TABLE
        (
          Seq INT ,
          SLotNO VARCHAR(10) ,
          SMTMountId VARCHAR(20) ,
          SMTMountItemId VARCHAR(20) ,
          ProductId VARCHAR(20) ,
          ScanProductId VARCHAR(20) ,
          IsReplace INT DEFAULT 0
        );

    INSERT  INTO @TempSMTMountItem ( Seq, SLotNO, SMTMountId, SMTMountItemId, ProductId, ScanProductId, IsReplace )

		--update by 1001570，调整排序，按站位排序，而不是行号
            SELECT  ROW_NUMBER() OVER ( ORDER BY LineSequence ) AS Seq, SLotNO, SMTMountId, SMTMountItemId, ProductId,
                    '' AS ScanProductId, 0 AS IsReplace
            FROM    SMTMountItem WITH ( NOLOCK )
            WHERE   SMTMountId = @SMTMountId
            ORDER BY LineSequence ASC;

            --SELECT  ROW_NUMBER() OVER ( ORDER BY SLotNO ) AS Seq, SLotNO, SMTMountId, SMTMountItemId, ProductId,
            --        '' AS ScanProductId, 0 AS IsReplace
            --FROM    SMTMountItem WITH ( NOLOCK )
            --WHERE   SMTMountId = @SMTMountId
            --ORDER BY Seq ASC;
    INSERT  INTO @TempSMTMountItem ( Seq, SLotNO, SMTMountId, SMTMountItemId, ProductId, ScanProductId, IsReplace )
            SELECT  a.Seq, a.SLotNO, a.SMTMountId, a.SMTMountItemId, b.ProductId, '' AS ScanProductId, 1 AS IsReplace
            FROM    @TempSMTMountItem a
            INNER JOIN dbo.SMTMountItemReplace b ( NOLOCK ) ON b.SMTMountId = a.SMTMountId AND b.SMTMountItemId = a.SMTMountItemId;


	-- 保存扫描的 料号表
    DECLARE @TempScanProductId TABLE
        (
          Seq INT IDENTITY(1, 1) ,
          ProductId VARCHAR(20) ,
          ScanProductId VARCHAR(20)
        );

    INSERT  INTO @TempScanProductId ( ProductId, ScanProductId )
            SELECT  '' AS ProductId, parameter_Value AS ScanProductId
            FROM    dbo.ConvertParameterToTable(@ScanProductId, ',');

	
    SELECT  @MaxSeq = MAX(Seq)
    FROM    @TempScanProductId;

    SELECT  @SLotNO = SLotNO
    FROM    @TempSMTMountItem
    WHERE   Seq = ISNULL(@MaxSeq, 0);

    SELECT  @NextSLotNO = SLotNO
    FROM    @TempSMTMountItem
    WHERE   Seq = ISNULL(@MaxSeq, 0) + 1;

    SELECT  @IsReplace = IsReplace
    FROM    @TempSMTMountItem
    WHERE   Seq = ISNULL(@MaxSeq, 0);

	---盘点下一站位是否存在替代料的情况
	SELECT @IsExistsReplace = IIF(COUNT(1)>1,1,0)
	FROM @TempSMTMountItem
	WHERE SLotNO = @NextSLotNO

	-- 检查已经扫描的料号是否和料站表一一对应。
    IF NOT EXISTS ( SELECT  *
                    FROM    @TempScanProductId a
                    INNER JOIN @TempSMTMountItem b ON b.Seq = a.Seq AND b.ProductId = a.ScanProductId
                    WHERE   a.Seq = @MaxSeq )
    BEGIN 
        SELECT  '' AS SLotNO, '' AS ScanSN, @OKProductId AS ScanProductId;
        SET @I_ReturnMessage = 'ServerMessage:物料 [' + @ScanSN + '] 检查不通过,请重新扫描当前站位 [' + RTRIM(@SLotNO) + '] 的物料!' + @Enter;
        SET @I_ExceptionFieldName = 'ScanSN';	
        RETURN -1;
    END; 

	-- 1. 检查通过， 2. 没有扫描完， 就继续扫描
    IF EXISTS ( SELECT  *
                FROM    @TempSMTMountItem
                WHERE   Seq > @MaxSeq )
    BEGIN 
	--插入到 SMTOnLineVerify 表中，采集上料数据
        EXEC SysGetObjectPKId
            '' ,
            'SMTOnLineVerify' ,
            @SMTOnLineVerifyId OUTPUT; --申请主键			

        INSERT  INTO dbo.SMTOnLineVerify ( SMTOnLineVerifyId, MOId, MOItemTaskId, ProductId, LotId, LotSN, LotProductId,
                                           BOMProductId, BeginQty, IsReplace, Side, MachineNumber, SLotNO, BaseQty,
                                           FeederNumber, WorkcenterId, ResourceId, Operator, UserId )
        VALUES  ( @SMTOnLineVerifyId, @MOId, @MOItemTaskId, @ProductId, @MLotId, @MLotSN, @MProductId, @SProductId,
                  @MLotQty, @IsReplace, @Side, @MachineNumber, @SLotNO, @BaseQty, @FeederNumber, @WorkcenterId,
                  @I_ResourceId, @Operator, @I_OrBitUserId );	
		--增加物料描述
        DECLARE @ProductDescription NVARCHAR(500);
        SELECT  @ProductDescription = ProductDescription
        FROM    Product
        WHERE   ProductId = @MProductId;

        SELECT  @NextSLotNO AS SLotNO, '' AS ScanSN, @ScanProductId AS ScanProductId;
        SET @I_ReturnMessage = 'ServerMessage:'+IIF(@IsExistsReplace = 1,'下一站有替代料，请核对料站表！！！','')+'站位[' + RTRIM(@SLotNO) + ']检查通过,物料规格:' + ISNULL(@ProductDescription, '') + ',请扫下一站位[' + RTRIM(@NextSLotNO) + ']!' + @Enter;
        SET @I_ExceptionFieldName = 'ScanSN';	
        RETURN 0;
    END;
    ELSE -- 如果已经全部扫描完成
    BEGIN 

        EXEC SysGetObjectPKId
            '' ,
            'SMTOnLineVerify' ,
            @SMTOnLineVerifyId OUTPUT; --申请主键			

        INSERT  INTO dbo.SMTOnLineVerify ( SMTOnLineVerifyId, MOId, MOItemTaskId, ProductId, LotId, LotSN, LotProductId,
                                           BOMProductId, BeginQty, IsReplace, Side, MachineNumber, SLotNO, BaseQty,
                                           FeederNumber, WorkcenterId, ResourceId, Operator, UserId )
        VALUES  ( @SMTOnLineVerifyId, @MOId, @MOItemTaskId, @ProductId, @MLotId, @MLotSN, @MProductId, @SProductId,
                  @MLotQty, @IsReplace, @Side, @MachineNumber, @SLotNO, @BaseQty, @FeederNumber, @WorkcenterId,
                  @I_ResourceId, @Operator, @I_OrBitUserId );	

        SELECT  '' AS MachineNumber, '' AS SLotNO, '' AS ScanSN, '' AS ScanProductId;
        SET @I_ReturnMessage = 'ServerMessage:机台 [' + @SLotNO + '] 站位全部核对完成, 请扫描下一个机台!' + @Enter;
        SET @I_ExceptionFieldName = 'ScanSN';	
        RETURN 0;
    END; 
		
		

    
END;



























