-- =============================================
-- Author:		<OrBit Benson>
-- Create date: <2015-10-29>
-- Description:	SMT换料对料 _PDA
-- Remark:
-- =============================================
IF OBJECT_ID(N'dbo.PDA_SMTCheckMLotInput2', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.PDA_SMTCheckMLotInput2 AS BEGIN SET NOCOUNT ON; SELECT N'''' AS value; END');
GO

ALTER PROCEDURE [dbo].[PDA_SMTCheckMLotInput2]    @I_Sender NVARCHAR(200) = '' ,                --客户端执行按钮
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
    @ScanSN NVARCHAR(500) = '' ,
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
    @SMTTyep NVARCHAR(20) = '' ,
    @OldLotSn NVARCHAR(30) = '' ,
    @Oldproductid NVARCHAR(12) = '' ,
    @AIIsW BIT = 0
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

	--获取登陆用户的工厂和部门
    DECLARE @UFactoryId CHAR(12) ,
        @UDivisionId CHAR(12);
    SELECT  @UFactoryId = FactoryId, @UDivisionId = DivisionId
    FROM    SysUser WITH ( NOLOCK )
    WHERE   UserId = @I_OrBitUserId;

    IF ISNULL(@UFactoryId, '') = ''
    BEGIN
        SELECT  @UFactoryId = FactoryId
        FROM    Factory WITH ( NOLOCK )
        WHERE   FactoryName = '1000';
    END;
    DECLARE @Vendordeliveryitemid VARCHAR(12)= '';
    DECLARE @Enter NVARCHAR(50) = '';
    DECLARE @SMTMountItemId CHAR(12);
    DECLARE @MLotId CHAR(12);
    DECLARE @MLotSN NVARCHAR(50);
    DECLARE @MLotStatus CHAR(1);
    DECLARE @MLotQty DECIMAL(18, 4);
    DECLARE @MProductId CHAR(12);
    DECLARE @MProductName NVARCHAR(50);
    DECLARE @LotOnSMTId CHAR(12);
    DECLARE @MOLotOnRecordId CHAR(12);
    DECLARE @LotOnSMTCN INT;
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
    DECLARE @ProductionDateCode NVARCHAR(50); --D/C
    DECLARE @CanuseNumber INT;  --飞达使用次数
    DECLARE @iscancle BIT;
    DECLARE @#moid NVARCHAR(12);
    DECLARE @lastlotsn NVARCHAR(30);
    DECLARE @Capacity INT;
    DECLARE @ovedue INT = 0;
    DECLARE @LastOnLineDate DATETIME= '';
    DECLARE @overdue INT= 0;
    DECLARE @bomid VARCHAR(12)= '';
    DECLARE @overdate DATETIME= NULL;
    DECLARE @Remarks VARCHAR(300)= '';
    DECLARE @now DATETIME= GETDATE();
    DECLARE @Locationid VARCHAR(12)= '';
    DECLARE @cellid VARCHAR(12)= '';		
    DECLARE @NGuid NVARCHAR(50);
    DECLARE @ReturnValue INT= 0;
   
    DECLARE @MOList TABLE ( MOId CHAR(12) );
    DECLARE @ReplaceGroupProduct TABLE
        (
          ProductId CHAR(12) ,
          ProductName VARCHAR(50)
        );

    SET @CanuseNumber = 0;
    SET @ScanSN = UPPER(LTRIM(RTRIM(@ScanSN)));
    SET @SLotNO = UPPER(LTRIM(RTRIM(@SLotNO)));
	

    SET @MachineNumber = UPPER(LTRIM(RTRIM(@MachineNumber)));

        -- ===== SMT 套料放行门禁 =====
        /* 暂停新增的 SMT 套料换料门禁。
        -- 只在真正进入上料动作（界面已给站位）时判定；扫机台、扫批号等前置动作一律放行
        IF ISNULL(@SLotNO, '') <> ''
        BEGIN
            DECLARE @GateBlocked BIT = 0;
            DECLARE @GateMessage NVARCHAR(500) = N'';

            EXEC dbo.PDA_SMTKittingGateCheck
                @MOId = @MOId,
                @MOName = @MOName,
                @MachineNumber = @MachineNumber,
                @Side = @Side,
                @SMTMountId = @SMTMountId,
                @SLotNO = @SLotNO,
                @IsBlocked = @GateBlocked OUTPUT,
                @BlockMessage = @GateMessage OUTPUT;

            IF @GateBlocked = 1
            BEGIN
                SELECT  '' AS SLotNO, '' AS ScanSN;
                SET @I_ReturnMessage = @GateMessage;
                SET @I_ExceptionFieldName = 'SLotNO';
                RETURN -1;
            END;
        END;
        */
        -- ===== 门禁结束 =====
    IF @I_OrBitUserName = 'SC1100'
        SELECT  @Locationid = SiteId
        FROM    dbo.Site_User WITH ( NOLOCK )
        WHERE   UserId = @I_OrBitUserId;
    ELSE
        SET @Locationid = @WorkcenterId;

    SET @I_ExceptionFieldName = 'ScanSN';
    SET @Enter = '';	
    SET @MProductId = '';
    SET @MProductName = '';
    SET @MLotId = '';
    SET @MLotSN = '';
    SET @MLotStatus = '';
    SET @LotOnSMTId = '';
    SET @SMTMountItemId = '';
    SET @MOLotOnRecordId = '';
    SET @LotOnSMTCN = 0;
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
	--set @SMTTyep=''
    SET @ContrastSLotNO = '';
    SET @ReplaceGroup = '';
    SET @MOFeederRecordId = '';
    SET @LotSpecificationId = '';
    SET @BaseQty = 0;
    SET @VendorId = '';              --厂商ID
    SET @ProductionLotNO = '';    --生产批次
    SET @ProductionDateCode = ''; --D/C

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
	 


			--  如果扫描的是货架， 则灯全灭  Add by Wang AL 2021.10.28 
    IF CHARINDEX('/', @ScanSN) > 0 AND EXISTS ( SELECT  CellId
                                                FROM    Cell(NOLOCK)
                                                WHERE   CellHeader = REPLACE(LEFT(@ScanSN, LEN(@ScanSN) - 4), '/', '') )
    BEGIN 
        EXEC dbo.PDA_LightControlSystem
            @I_Sender = 'CellAllCloseLamp' ,
            @CellName = @ScanSN; -- nvarchar(50)
						
        SELECT  @MOId AS Moid, @MOQtyRequired AS MOQtyRequired, @ProductId AS ProductId, @ProductName AS productname;
        SET @I_ReturnMessage = 'ServerMessage:货架 [' + @ScanSN + '] 的灯已经全灭!' + @Enter;

        SET @I_ExceptionFieldName = 'ScanSN';

        RETURN 0;
    END; 

	 --   
    SELECT  @MOId = MOId
    FROM    MO
    WHERE   MOName = '00' + @MOName;
		
    EXEC @ReturnValue= dbo.PcbSideCheck_ValidateBeforeLoading
        @I_ReturnMessage = @I_ReturnMessage OUTPUT ,           -- nvarchar(max)
        @I_ExceptionFieldName = @I_ExceptionFieldName OUTPUT , -- nvarchar(100)
        @I_LanguageId = '' ,                                    -- char(1)
        @I_OrBitUserId = @I_OrBitUserId ,                                   -- char(12)
        @I_OrBitUserName = N'' ,                                -- nvarchar(100)
        @WorkOrder = @MOName ,                                      -- nvarchar(30)
        @Moid = @Moid ,                                            -- char(12)
        @Side = @Side;                                         -- nvarchar(10)
         
    IF @ReturnValue <> 0
        RETURN -1;
	  


    IF @I_Sender = 'PutMaterialbefore'
    BEGIN
	 --  select
	 --   	@MOId=MOId,
		--    @MOQtyRequired=MOQtyRequired,
	 --   	@ProductId=ProductId 
	 --    from MO 
	 --   where RIGHT(MOName,10)=@MOName
		--select 
	 --       @ProductName=ProductRoot.ProductName,
		--    @MakeupNumber=Product.MakeupNumber
	 --  from ProductRoot with(nolock)
	 --   inner join Product on ProductRoot.ProductRootId=Product.ProductRootId
	 --   where Product.ProductId=@ProductIdset @I_ReturnMessage='ServerMessage:找到工单 ['+@MOName+'] 有效，请继续下一步!'+@Enter
	    
		--set @I_ReturnMessage='ServerMessage:找到工单 ['+@MOName+'] 有效，请继续下一步!'+@Enter
		--set @I_ExceptionFieldName='Operator2222'
		--return 0

        SELECT  @Capacity = StandardCapacity
        FROM    SMTCapacity WITH ( NOLOCK )
        WHERE   ProductId = @ProductId AND Side = @Side AND LEFT(WorkCenterModel, 2) = LEFT(@MachineModel, 2);
        SELECT  @MOName AS Moname, @SMTMountName AS SMTMountName, @SMTMountId AS SMTMountId,
                @MachineModel AS MachineModel, @WorkcenterId AS WorkcenterId,
                @Workcenter_MachineId AS Workcenter_MachineId, @WorkcenterName AS WorkcenterName, @SMTTyep AS SMTTyep,
                @Side AS side, @Operator AS operator, @MachineNumber AS MachineNumber, @MOId AS Moid,
                @MOQtyRequired AS MOQtyRequired, @ProductId AS ProductId, @ProductName AS productname,
                @Capacity AS Capacity;
        SET @I_ReturnMessage = 'ServerMessage:找到工单 [' + @MOName + '] 有效，请继续下一步!' + @Enter;
        SET @I_ExceptionFieldName = 'ScanSN';
        RETURN 0;
    END;

	--点击的是清空数据方法
    IF ISNULL(@ScanSN, '') = 'CMDClear'
    BEGIN 
        SELECT  '' AS WorkcenterName, '' AS SMTMountName, '' AS MachineNumber, '' AS SLotNO, '' AS ScanSN;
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
                        FROM    MO WITH ( NOLOCK )
                        WHERE   MOName = '00' + @MOName )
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
                    FROM    PersonInfo WITH ( NOLOCK )
                    WHERE   PersonNumber = @Operator AND IsActivity = 1 )
    BEGIN
        SELECT  '' AS ScanSN;
        SET @I_ReturnMessage = 'ServerMessage:作业员工号 [' + @Operator + '] 无效，请检查!' + @Enter;
        SET @I_ExceptionFieldName = 'Operator';
        RETURN -1;
    END;
	--获取工单信息
 --end
	
	--机台编号为空
   
    -- Add by Wang AL 2023.12.27 添加QMS停线功能
    DECLARE @LineStopNo VARCHAR(39)= '';
    DECLARE @AlarmReasonDesc NVARCHAR(300)= '';
    DECLARE @AlarmSOName VARCHAR(20)= '';

    IF EXISTS ( SELECT  1
                FROM    dbo.QMSLineStop(NOLOCK)
                WHERE   CreateDate <= GETDATE() AND WorkcenterName = @WorkcenterName AND AlarmType IN ( '21' ) ) --  AND AlarmReasonDesc <> '不良率超标'
    BEGIN 
        SELECT TOP 1
                @LineStopNo = LineStopNo, @AlarmReasonDesc = AlarmReasonDesc, @AlarmSOName = SOName
        FROM    dbo.QMSLineStop(NOLOCK)
        WHERE   CreateDate >= CONVERT(VARCHAR(10), GETDATE(), 120) AND WorkcenterName = @WorkcenterName AND AlarmType IN (
                '21' ) --  AND AlarmReasonDesc <> '不良率超标'
        ORDER BY CreateDate DESC;

        SET @I_ReturnMessage = 'ServerMessage:QMS系统发起停线，不能上料，线体[' + @WorkcenterName + ']单号[' + @LineStopNo + '],原因：[' + @AlarmReasonDesc + ']';

        RETURN -1; 
    END; 
	
	-- 扫机台
    IF ISNULL(@MachineNumber, '') = ''
    BEGIN		
	     
	 	--获取产品信息
        IF ISNULL(@MOId, '') = '' OR ISNULL(@ProductName, '') = ''
        BEGIN
            SELECT  @MOId = MOId, @MOQtyRequired = MOQtyRequired, @ProductId = ProductId
            FROM    MO(NOLOCK)
            WHERE   MOName = '00' + @MOName;

            SELECT  @ProductName = ProductRoot.ProductName, @MakeupNumber = Product.MakeupNumber
            FROM    ProductRoot WITH ( NOLOCK )
            INNER JOIN Product(NOLOCK) ON ProductRoot.ProductRootId = Product.ProductRootId
            WHERE   Product.ProductId = @ProductId; --or Product.ProductId=@refproductid
            SELECT  @MOId AS moid, @ProductId AS productid, @ProductName AS productname;
           
            IF @AIIsW = 1 AND (
                                LEFT(RIGHT(@ProductName, 3), 1) = 'J' OR LEFT(RIGHT(@ProductName, 4), 1) = 'J'
                              )
            BEGIN
                IF LEFT(RIGHT(@ProductName, 3), 1) = 'J'
                    SET @ProductName = STUFF(@ProductName, LEN(@ProductName) - 2, 1, 'W');
                IF LEFT(RIGHT(@ProductName, 4), 1) = 'J'
                    SET @ProductName = STUFF(@ProductName, LEN(@ProductName) - 3, 1, 'W');
		    	
                SELECT  @ProductId = ProductId, @MakeupNumber = MakeupNumber
                FROM    Product WITH ( NOLOCK )
                WHERE   prdname = @ProductName;	    	
            END;
        END;	

        SET @MachineNumber = @ScanSN;

		--检查机台编号是否存在
        IF NOT EXISTS ( SELECT TOP 1
                                Workcenter_MachineId
                        FROM    Workcenter_Machine(NOLOCK)
                        WHERE   MachineNumber = @MachineNumber AND IsCancel = 0 )
        BEGIN
            SELECT  '' AS ScanSN;
            SET @I_ReturnMessage = 'ServerMessage:机台编号 [' + @MachineNumber + '] 不存在，请检查!' + @Enter;
            SET @I_ExceptionFieldName = 'ScanSN';
            RETURN -1;
        END;

		--检查该机台是否存在其他工单的物料
		--if exists(select top 1 LotOnSMTId from LotOnSMT where MachineNumber=@MachineNumber and MOId<>@MOId)
        IF EXISTS ( SELECT TOP 1
                            LotOnSMTId
                    FROM    LotOnSMT(NOLOCK)
                    WHERE   MachineNumber = @MachineNumber AND MOId <> @MOId AND Side = @Side )
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:机台编号 [' + @MachineNumber + '] 存在非当前工单 [' + @MOName + '] 上料记录，请确认是否选错工单或者需要卸料!' + @Enter;
            SELECT  '' AS ScanSN;
            SET @I_ExceptionFieldName = 'ScanSN';

            SET @Remarks = @I_ReturnMessage;   		-- RemindType 	
            INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, RemindType, SideType, LotId, LotSN, SLotNO,
                                                ProductId, Workcenter_MachineId, Operator, WorkcenterId, MachineModel,
                                                ResourceId, UserId, SMTMountId, CreateDate, Remarks, QCCheckFlag,
                                                QCCheckUser, QCCheckDate )
            VALUES  ( @MOId, @MachineNumber, 11, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO, @ProductId,
                      @Workcenter_MachineId, @Operator, @WorkcenterId, @MachineModel, @I_ResourceId, @I_OrBitUserId,
                      @SMTMountId, GETDATE(), @Remarks, 0, '', '' );
            RETURN -1;
        END;

		--select count(*) LotOnSMTId from SMTMount 
		--获取工作中心、机台编号信息
        SELECT TOP 1
                @WorkcenterId = Workcenter_Machine.WorkcenterId, @WorkcenterName = Workcenter.WorkcenterName,
                @MachineModel = Workcenter_Machine.MachineModel
        FROM    Workcenter_Machine WITH ( NOLOCK )
        INNER JOIN Workcenter(NOLOCK) ON Workcenter.WorkcenterId = Workcenter_Machine.WorkcenterId
        WHERE   MachineNumber = @MachineNumber AND IsCancel = 0; 

        IF ISNULL(@WorkcenterId, '') = ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:机台编号 [' + @ScanSN + '] 未维护拉别，请检查!' + @Enter;
            SET @I_ExceptionFieldName = 'ScanSN';
            RETURN -1;
        END;



		--获取料站表信息
		--set @#moid = ''
        SET @SMTMountName = '';
        SET @SMTMountId = '';
		-- add 2017.12.23  billy  
		--首先使用工单号+料号+面别+机器型号查料站表，如有就直接用 ，如果没有则使用料号+面别+机器型号且正式料站表优先
		--  这是第一个条件，如果这个条件有值则不会再执行第二个查询
        SELECT TOP 1
                @SMTMountId = SMTMount.SMTMountId, @SMTMountName = SMTMount.SMTMountName, @SMTTyep = SMTMount.SMTType,
                @#moid = MOId
        FROM    SMTMount(NOLOCK)
        WHERE   ProductId = @ProductId AND Side = @Side AND MachineModel = @MachineModel AND MOId = @MOId AND IsActivity = 1
        ORDER BY MOId;

		--如有就直接用 ，如果没有则使用料号+面别+机器型号且正式料站表优先
		---这是第一个查询没有结查的情况下才会执行
        IF ISNULL(@SMTMountId, '') = ''
        BEGIN
            SELECT TOP 1
                    @SMTMountId = SMTMount.SMTMountId, @SMTMountName = SMTMount.SMTMountName,
                    @SMTTyep = SMTMount.SMTType, @#moid = MOId
            FROM    SMTMount(NOLOCK)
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
		--select top 10 * from SMTCapacity  where left(workcentermodel,1) = 'S' 
        SELECT  @Capacity = StandardCapacity
        FROM    SMTCapacity(NOLOCK)
        WHERE   ProductId = @ProductId AND Side = @Side AND LEFT(WorkCenterModel, 2) = LEFT(@MachineModel, 2);
		--返回界面数据
		
        SELECT  @SMTMountName AS SMTMountName, @MachineNumber AS MachineNumber, @Capacity AS capacity, '' AS SLotNO,
                '' AS ScanSN, @WorkcenterName AS WorkcenterName, @MOId AS MOID, @ProductId AS ProductId,
                @MOQtyRequired AS MOQtyRequired, @ProductName AS ProductName, @MakeupNumber AS MakeupNumber,
                @WorkcenterId AS WorkcenterId, @MachineModel AS MachineModel, @SMTMountId AS SMTMountId,
                @SMTTyep AS SMTTyep;    
			            
        SET @I_ReturnMessage = 'ServerMessage:机台编号有效[' + @SMTMountName + '] ，请扫描站位!' + @MachineNumber + @Enter;
        SET @I_ExceptionFieldName = 'ScanSN';
        RETURN 0;

    END;

	-- Add by Wang AL 2023.03.09 检查钢网是否清洗
    IF LEFT(@WorkcenterName, 1) = 'S'
    BEGIN 
        EXEC @ReturnValue= dbo.SMT_OffLineToolCheck
            @I_ReturnMessage = @I_ReturnMessage OUTPUT , -- nvarchar(max)
            @Side = @Side , -- varchar(50)
            @MOId = @MOId , -- nvarchar(12)
            @MOName = @MOName , -- nvarchar(12)
            @WorkcenterId = @WorkcenterId , -- nvarchar(12)
            @WorkcenterName = @WorkcenterName;-- nvarchar(12)

        IF @ReturnValue = -1
        BEGIN 
            SELECT  '' AS ScanSN;
            --SET @I_ReturnMessage = 'ServerMessage:作业员工号 [' + @Operator + '] 无效，请检查!' + @Enter;
            --SET @I_ExceptionFieldName = 'Operator';
            RETURN -1; 
        END; 
    END; 

	--机台编号不为空换机台
    IF ISNULL(@MachineNumber, '') <> ''  --and  LEFT(@ScanSN,1)<>'R'
    BEGIN		
	  --检查机换机台
        IF LEFT(@ScanSN, 1) = 'S' AND @ScanSN <> @MachineNumber
        BEGIN
            IF EXISTS ( SELECT TOP 1
                                Workcenter_MachineId
                        FROM    Workcenter_Machine(NOLOCK)
                        WHERE   MachineNumber = @ScanSN AND IsCancel = 0 )
            BEGIN
                SET @MachineNumber = @ScanSN;
                SELECT  @WorkcenterId = Workcenter_Machine.WorkcenterId, @WorkcenterName = Workcenter.WorkcenterName,
                        @MachineModel = Workcenter_Machine.MachineModel
                FROM    Workcenter_Machine WITH ( NOLOCK )
                INNER JOIN Workcenter(NOLOCK) ON Workcenter.WorkcenterId = Workcenter_Machine.WorkcenterId
                WHERE   MachineNumber = @MachineNumber AND Workcenter_Machine.IsCancel = 0; 

                IF ISNULL(@WorkcenterId, '') = ''
                BEGIN
                    SET @I_ReturnMessage = 'ServerMessage:机台编号 [' + @ScanSN + '] 未维护工作中心，请检查!' + @Enter;
                    RETURN -1;
                END;
		-- 2017-12-09  add if 
                SET @#moid = '';
                SET @SMTMountName = '';
                SET @SMTMountId = '';
		  	--  先扫机指定工单的机台
                SELECT TOP 1
                        @SMTMountId = SMTMount.SMTMountId, @SMTMountName = SMTMount.SMTMountName,
                        @SMTTyep = SMTMount.SMTType, @#moid = MOId
                FROM    SMTMount(NOLOCK)
                WHERE   ProductId = @ProductId AND Side = @Side AND MachineModel = @MachineModel AND MOId = @MOId AND IsActivity = 1
                ORDER BY MOId;
                IF ISNULL(@SMTMountId, '') = ''
                BEGIN
                    SELECT TOP 1
                            @SMTMountId = SMTMount.SMTMountId, @SMTMountName = SMTMount.SMTMountName,
                            @SMTTyep = SMTMount.SMTType, @#moid = MOId
                    FROM    SMTMount WITH ( NOLOCK )
                    WHERE   ProductId = @ProductId AND Side = @Side AND MachineModel = @MachineModel AND IsActivity = 1 AND ISNULL(MOId,
                                                                                                        '') = ''
                    ORDER BY MOId;
                END;
                IF ISNULL(@SMTMountId, '') = ''
                BEGIN
                    SELECT  '' AS WorkcenterName, '' AS SMTMountName, '' AS MachineNumber, '' AS SLotNO, '' AS ScanSN;
                    SET @I_ReturnMessage = 'ServerMessage:没找到产品 [' + @ProductName + '] 面别 [' + @Side + '] 机台 [' + @ScanSN + '] 对应的料站表，请检查!1' + @Enter;

                    RETURN -1;
                END;
            END;
		--返回界面数据
            SELECT  @WorkcenterName AS WorkcenterName, @SMTMountName AS SMTMountName, @MachineNumber AS MachineNumber,
                    '' AS SLotNO, '' AS ScanSN, @MOId AS MOID, @ProductId AS ProductId, @MOQtyRequired AS MOQtyRequired,
                    @ProductName AS ProductName, @MakeupNumber AS MakeupNumber,
                    @Workcenter_MachineId AS Workcenter_MachineId, @WorkcenterId AS WorkcenterId,
                    @MachineModel AS MachineModel, @SMTMountId AS SMTMountId, @SMTTyep AS SMTTyep;     
            SET @I_ReturnMessage = 'ServerMessage:机台编号有效，请扫描站位!' + @Enter;
            SET @I_ExceptionFieldName = 'ScanSN';
            RETURN 0;
        END;
		-- 以上OK  。
		---后续移植修改
		--获取工作中心、机台编号信息
		-- select count(*) from Workcenter_Machine
	
        IF ISNULL(@MachineModel, '') = ''  -- 2017-12-09  add if   加了这一行
        BEGIN
            SELECT  @Workcenter_MachineId = Workcenter_MachineId, @WorkcenterId = Workcenter_Machine.WorkcenterId,
                    @WorkcenterName = Workcenter.WorkcenterName, @MachineModel = Workcenter_Machine.MachineModel
            FROM    Workcenter_Machine(NOLOCK)
            INNER JOIN Workcenter(NOLOCK) ON Workcenter.WorkcenterId = Workcenter_Machine.WorkcenterId
            WHERE   MachineNumber = @MachineNumber AND Workcenter_Machine.IsCancel = 0; 

            IF NOT EXISTS ( SELECT TOP 1
                                    SMTMountId
                            FROM    SMTMount WITH ( NOLOCK )
                            WHERE   ProductId = @ProductId AND Side = @Side AND MachineModel = @MachineModel AND IsActivity = 1 )
            BEGIN
                SELECT  '' AS WorkcenterName, '' AS SMTMountName, '' AS MachineNumber, '' AS SLotNO, '' AS ScanSN,
                        '' AS oldlotsn;
                SET @I_ReturnMessage = 'ServerMessage:没找到产品 [' + @ProductName + '] 面别 [' + @Side + '] 机台 [' + @ScanSN + '] 对应的料站表，请检查!2' + @Enter;

                RETURN -1;
            END;
		
		----获取料站表信息
            SELECT TOP 1
                    @SMTMountId = SMTMount.SMTMountId, @SMTMountName = SMTMount.SMTMountName,
                    @SMTTyep = SMTMount.SMTType, @#moid = MOId
            FROM    SMTMount WITH ( NOLOCK )
            WHERE   ProductId = @ProductId AND Side = @Side AND MachineModel = @MachineModel AND MOId = @MOId AND IsActivity = 1
            ORDER BY MOId;

            IF ISNULL(@SMTMountId, '') = ''
            BEGIN
			--获取料站表信息
                SELECT  @SMTMountId = SMTMount.SMTMountId, @SMTMountName = SMTMount.SMTMountName,
                        @SMTTyep = SMTMount.SMTType
                FROM    SMTMount WITH ( NOLOCK )
                WHERE   ProductId = @ProductId AND Side = @Side AND MachineModel = @MachineModel AND ISNULL(MOId, '') = '' AND IsActivity = 1
                ORDER BY MOId;
            END;
        END;

  --   
		--站位为空
        IF ISNULL(@SLotNO, '') = ''
        BEGIN
            SET @SLotNO = '';		
			--检查槽位号是否存在
            IF EXISTS ( SELECT TOP 1
                                SMTMountItemId
                        FROM    SMTMountItem(NOLOCK)
                        WHERE   SMTMountId = @SMTMountId AND SLotNO = @ScanSN ) AND @MachineModel <> 'NPM_3'
            BEGIN
                SELECT TOP 1
                        @SLotNO = SLotNO
                FROM    SMTMountItem WITH ( NOLOCK )
                WHERE   SMTMountId = @SMTMountId AND SLotNO = @ScanSN;	
            END;	
			--检查料站表明细是否作了站位转换
            IF ISNULL(@SLotNO, '') = ''
            BEGIN
                SELECT TOP 1
                        @SLotNO = SLotNO
                FROM    SMTMountItem WITH ( NOLOCK )
                WHERE   SMTMountId = @SMTMountId AND ContrastSLotNO = @ScanSN;   
            END;

			--检查是否使用了对照站位，是，则找到对应的站位			
            IF ISNULL(@SLotNO, '') = ''
            BEGIN	 
                SELECT TOP 1
                        @SLotNO = SLotNO
                FROM    Machine_SLotNO(NOLOCK)
                WHERE   Workcenter_MachineId = @Workcenter_MachineId AND ContrastSLotNO = @ScanSN;	
            END;

			--检查槽位号是否存在
            IF ISNULL(@SLotNO, '') = ''
            BEGIN
                SELECT  '' AS SLotNO, '' AS ScanSN, '' AS oldlotsn;
                SET @I_ReturnMessage = 'ServerMessage:扫描的站位 [' + @ScanSN + '] 无效!' + @Enter;
                SET @I_ExceptionFieldName = 'ScanSN';
                RETURN -1;
            END;


			--返回界面数据
            SELECT  @MachineNumber AS MachineNumber, @SLotNO AS SLotNO, '' AS ScanSN, @MOId AS MOID,
                    @ProductId AS ProductId, @MOQtyRequired AS MOQtyRequired, @ProductName AS ProductName,
                    @MakeupNumber AS MakeupNumber, @Workcenter_MachineId AS Workcenter_MachineId,
                    @WorkcenterId AS WorkcenterId, @MachineModel AS MachineModel, @SMTMountId AS SMTMountId,
                    @SMTTyep AS SMTTyep;              
            SET @I_ReturnMessage = 'ServerMessage:请扫描旧物料条码!';
            SET @I_ExceptionFieldName = 'ScanSN';
            RETURN 0;
        END;


		---- 后续移植到这以上要修改
  --      IF LEFT(@ScanSN, 1) <> 'R'
  --      BEGIN
  --          SELECT  '' AS SLotNO, '' AS ScanSN;
  --          SET @I_ReturnMessage = 'ServerMessage:[' + @ScanSN + '] 非物料批号，请重新扫描站位!' + @Enter;
  --          SET @I_ExceptionFieldName = 'ScanSN';
  --          RETURN -1;
  --      END;

		--Lot 是否存在
        IF NOT EXISTS ( SELECT  WWId
                        FROM    WW_RMInventory WITH ( NOLOCK )
                        WHERE   LotSN = @ScanSN )
        BEGIN
            IF EXISTS ( SELECT  1
                        FROM    dbo.VendorDeliveryItemLot WITH ( NOLOCK )
                        WHERE   LotSN = @ScanSN )
            BEGIN
                SELECT  @Vendordeliveryitemid = VendorDeliveryItemId
                FROM    VendorDeliveryItemLot WITH ( NOLOCK )
                WHERE   LotSN = @ScanSN;

                EXEC dbo.LotsnMoveToWW
                    @I_ReturnMessage = N'' , -- nvarchar(max)
                    @I_LanguageId = '' , -- char(1)
                    @I_OrBitUserId = '' , -- char(12)
                    @I_OrBitUserName = N'' , -- nvarchar(100)
                    @deliveryitemid = @Vendordeliveryitemid; -- nvarchar(12)
            END;

            IF NOT EXISTS ( SELECT  1
                            FROM    WW_RMInventory
                            WHERE   LotSN = @ScanSN )
            BEGIN
                SELECT  '' AS SLotNO, '' AS ScanSN;
                SET @I_ReturnMessage = 'ServerMessage:物料批号 [' + @ScanSN + '] 不存在，请重新扫描站位!' + @Enter;
                SET @I_ExceptionFieldName = 'ScanSN';


                RETURN -1;
            END;
        END;
		
		-- 旧的物料编码
        IF ISNULL(@OldLotSn, '') = ''
        BEGIN

            SELECT  @Oldproductid = ProductId
            FROM    WW_RMInventory(NOLOCK)
            WHERE   LotSN = @ScanSN;
            SET @lastlotsn = '';
            SELECT TOP 1
                    @lastlotsn = LotSN, @LastOnLineDate = CreateDate
            FROM    LotOnSMT(NOLOCK)
            WHERE   MOId = @MOId AND MachineNumber = @MachineNumber AND Side = @Side AND SLotNO = @SLotNO AND WorkcenterId = @WorkcenterId
            ORDER BY CreateDate DESC; ---and lotsn = @ScanSN and workcenterid = @WorkcenterId
            IF ISNULL(@lastlotsn, '') <> @ScanSN
            BEGIN
                SELECT  '' AS ScanSN, '' AS oldlotsn, '' AS oldproductid, '' AS SLotNO;
                SET @I_ReturnMessage = 'ServerMessage:这不是前一盘的旧料盘[' + RTRIM(@lastlotsn) + ']!' + @SLotNO + @Side + @OldLotSn + @WorkcenterId + @ScanSN + @Enter;
                SET @I_ExceptionFieldName = 'ScanSN';

                SET @Remarks = @I_ReturnMessage;   		-- RemindType 	
                INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, OprType, RemindType, SideType, LotId, LotSN,
                                                    SLotNO, ProductId, Workcenter_MachineId, Operator, WorkcenterId,
                                                    MachineModel, ResourceId, UserId, SMTMountId, CreateDate, Remarks,
                                                    QCCheckFlag, QCCheckUser, QCCheckDate )
                VALUES  ( @MOId, @MachineNumber, 1, 12, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO,
                          @ProductId, @Workcenter_MachineId, @Operator, @WorkcenterId, @MachineModel, @I_ResourceId,
                          @I_OrBitUserId, @SMTMountId, GETDATE(), @Remarks, 0, '', '' );

                RETURN -1;
            END;

						-- Add by Wang AL 2019.04.25 禁止连续上料， 间隔至少五分钟。
            IF DATEDIFF(MINUTE, @LastOnLineDate, GETDATE()) <= 1 AND ISNULL(@WorkcenterName, '') LIKE 'S%'
            BEGIN
                SELECT  '' AS ScanSN, '' AS oldlotsn, '' AS oldproductid, '' AS SLotNO;
                SET @I_ReturnMessage = 'ServerMessage: 禁止连续上料！[' + RTRIM(@lastlotsn) + ']!' + @SLotNO + @Side + @WorkcenterId + @ScanSN + @Enter;
                SET @I_ExceptionFieldName = 'ScanSN';

                SET @Remarks = @I_ReturnMessage;   		-- RemindType 	
                INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, OprType, RemindType, SideType, LotId, LotSN,
                                                    SLotNO, ProductId, Workcenter_MachineId, Operator, WorkcenterId,
                                                    MachineModel, ResourceId, UserId, SMTMountId, CreateDate, Remarks,
                                                    QCCheckFlag, QCCheckUser, QCCheckDate )
                VALUES  ( @MOId, @MachineNumber, 1, 13, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO,
                          @ProductId, @Workcenter_MachineId, @Operator, @WorkcenterId, @MachineModel, @I_ResourceId,
                          @I_OrBitUserId, @SMTMountId, GETDATE(), @Remarks, 0, '', '' );

                RETURN -1;
            END;


		--物料亮灯
            DECLARE @MobileCellId CHAR(12)= '';
            DECLARE @MoBileCellName NVARCHAR(50)= '';--移动料车货架位			
            SELECT TOP 1
                    @MobileCellId = WW.CellId, @MoBileCellName = MIN(Cell.CellName)
            FROM    MaterialIssuanceMO MIM ( NOLOCK )
            INNER JOIN dbo.MaterialIssuance MMC ON MMC.MaterialIssuanceID = MIM.MaterialIssuanceId AND MMC.ToWorkcenterId = @WorkcenterId
            INNER JOIN MaterialIssuanceItem MII ( NOLOCK ) ON MII.MaterialIssuanceID = MIM.MaterialIssuanceId
            INNER JOIN MaterialIssuanceItemLot MIIL ( NOLOCK ) ON MIIL.MaterialIssuanceItemID = MII.MaterialIssuanceItemID AND MIIL.IsUpline = 0
            INNER JOIN WW_RMInventory WW ( NOLOCK ) ON WW.LotSN = MIIL.LotSN AND (
                                                                                   WW.FactoryId = @UFactoryId OR WW.FactoryId IS NULL
                                                                                 ) AND WW.CellId <> ''
            INNER JOIN Cell (NOLOCK) ON Cell.CellId = WW.CellId AND Cell.LocationId = @Locationid
            WHERE   --MIM.MOId=@MOId AND	
                    WW.WorkcenterId = @WorkcenterId AND WW.ProductId = @Oldproductid AND WW.LotQty > 0 AND Cell.IsMobileCell = 1
            GROUP BY WW.CellId; 



            SET @NGuid = '';
            SET @NGuid = NEWID();
            INSERT  INTO WorkCenterCellOn ( NGuid, FactoryId, DivisionId, WorkcneterId, CellId, ProductId, IsOn,
                                            IsMobile )
            VALUES  ( @NGuid, @UFactoryId, @UDivisionId, @WorkcenterId, @MobileCellId, @Oldproductid, 1, 1 );
		
		--IF @WorkcenterId='WKC10000009H'
		--begin
            --EXEC TxnBase_WorkCenterMobileCellOn
            --    @I_ReturnMessage = @I_ReturnMessage OUTPUT , -- nvarchar(max)
    --    @I_LanguageId = @I_LanguageId ,                         -- char(1)
            --    @I_PlugInCommand = @I_PlugInCommand ,                      -- varchar(5)
            --    @I_OrBitUserId = @I_OrBitUserId ,                        -- char(12)
            --    @I_OrBitUserName = @I_OrBitUserName ,                     -- nvarchar(100)
            --    @I_ResourceId = @I_ResourceId ,                         -- char(12)
            --    @I_ResourceName = @I_ResourceName ,                      -- nvarchar(100)
            --    @FactoryId = @UFactoryId ,
            --    @DivisionId = @UDivisionId ,
            --    @NGuid = @NGuid ,
            --    @LotStatus = '1' ,
            --    @IsOn = '2';	
		--end
            DECLARE @OldPrdname NVARCHAR(50);
            SELECT  @OldPrdname = prdname
            FROM    dbo.Product
            WHERE   ProductId = @Oldproductid;
           
            --add by LZH 2023.08.30 增加替代料检查和物料超量使用检查
            DECLARE @ReplaceGroupProductName VARCHAR(MAX);
            DECLARE @ItemRequiredQty DECIMAL(18, 4);
            DECLARE @UsedQty DECIMAL(18, 4);
           
            INSERT  INTO @ReplaceGroupProduct ( ProductId, ProductName )
                    SELECT  a.ProductId, b.ProductName
                    FROM    dbo.MOItem a
                    INNER JOIN dbo.ProductRoot b ON a.ProductId = b.DefaultProductId
                    WHERE   a.MOId = @MOId AND a.ReplaceGroup IN (
                            SELECT  c.ReplaceGroup
                            FROM    dbo.MOItem c
                            WHERE   c.MOId = @MOId AND c.ProductId = @Oldproductid ) AND ISNULL(a.ReplaceGroup, '') <> '' AND a.ItemQtyRequired > 0;
           
            IF (
                 SELECT COUNT(1)
                 FROM   @ReplaceGroupProduct
               ) > 1
            BEGIN
                SELECT  @ReplaceGroupProductName = STUFF((
                                                           SELECT   '/' + ProductName
                                                           FROM     @ReplaceGroupProduct
                                                           ORDER BY ProductName
                                                         FOR
                                                           XML PATH('')
                                                         ), 1, 1, '');
					 
                SELECT  @ItemRequiredQty = ItemQtyRequired
                FROM    dbo.MOItem
                WHERE   MOId = @MOId AND ProductId = @Oldproductid;
		            
                SELECT  @UsedQty = SUM(UsedQty)
                FROM    dbo.LotOnSMT
                WHERE   MOId = @MOId AND LotProductId = @Oldproductid;
		            
                IF @UsedQty >= @ItemRequiredQty
                    SET @I_ReturnMessage = 'ServerMessage:' + @I_ReturnMessage + '警告！该物料使用数量已超过工单需求，请及时更换物料！,';
            END;
            ELSE
            BEGIN
                SET @ReplaceGroupProductName = @OldPrdname;
            END;

            DECLARE @tid CHAR(12)= '';
            SELECT TOP 1
                    @tid = MOLotOnRecordId
            FROM    dbo.MOLotOnRecord WITH ( NOLOCK )
            WHERE   LotSN = @ScanSN
            ORDER BY CreateDate DESC; 

            UPDATE  a
            SET     a.UnLoadQty = b.LotQty, a.LotOnRemark = '已自动卸料2'
            FROM    dbo.MOLotOnRecord a WITH ( NOLOCK )
            INNER JOIN dbo.WW_RMInventory b WITH ( NOLOCK ) ON b.LotSN = a.LotSN
            WHERE   a.MOLotOnRecordId = @tid;

             
            SELECT  @ScanSN AS oldLotsn, @Oldproductid AS Oldproductid, '' AS ScanSN;
            SET @I_ReturnMessage = 'ServerMessage:' + ISNULL(@I_ReturnMessage, '') + '扫新物料条码,车位' + ISNULL(RIGHT(ISNULL(@MoBileCellName,
                                                                                                        ''), 7), '') + '料号' + ISNULL(@ReplaceGroupProductName,
                                                                                                        '');
            SET @I_ExceptionFieldName = 'ScanSN';
            RETURN 0;
        END;

		--- 查询物料厂商、生产批次、D/C
        SELECT  @VendorId = VendorId, @ProductionLotNO = ProductionLotNO, @ProductionDateCode = ProductionDateCode
        FROM    dbo.WW_RMInventory WITH ( NOLOCK )
        WHERE   LotSN = @ScanSN;
	   
	   		--add2022-06-30 cjc 物料封存检查
        IF EXISTS ( SELECT TOP 1
                            1
                    FROM    RMInventoryLock a
                    LEFT JOIN dbo.WW_RMInventory b ON b.WWId = a.WWId
                    WHERE   b.LotSN = @ScanSN AND a.LockStatus = '2' )
        BEGIN		
            SET @I_ReturnMessage = 'ServerMessage:该物料已被在线封存，请联系品质部解封!';
            RETURN -1;
        END;
	   
	    ---判断物料是否被锁定    update 2017/05/31  For Billy
        IF EXISTS ( SELECT TOP 1
                            LockLotSNId
                    FROM    LockLotSN WITH ( NOLOCK )
                    WHERE   LockLotSN.VendorId = @VendorId AND ISNULL(ProductionDateCode, '') = '' AND ISNULL(ProductionLotNO,
                                                                                                        '') = '' AND Locked = 1 )
        BEGIN
            SELECT  '' AS SLotNO, '' AS ScanSN;
            SET @I_ReturnMessage = 'ServerMessage:物料批号 [' + @ScanSN + '] 之厂商被锁定，请解锁后重新扫描站位!' + @Enter;
            SET @I_ExceptionFieldName = 'ScanSN';

            SET @Remarks = @I_ReturnMessage;   		-- RemindType 	
            INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, OprType, RemindType, SideType, LotId, LotSN, SLotNO,
                                                ProductId, Workcenter_MachineId, Operator, WorkcenterId, MachineModel,
                                                ResourceId, UserId, SMTMountId, CreateDate, Remarks, QCCheckFlag,
                                                QCCheckUser, QCCheckDate )
            VALUES  ( @MOId, @MachineNumber, 1, 3, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO, @ProductId,
                      @Workcenter_MachineId, @Operator, @WorkcenterId, @MachineModel, @I_ResourceId, @I_OrBitUserId,
                      @SMTMountId, GETDATE(), @Remarks, 0, '', '' );

            RETURN -1;
        END;
		---组合检查
        IF EXISTS ( SELECT TOP 1
                            LockLotSNId
                    FROM    LockLotSN WITH ( NOLOCK )
                    WHERE   LockLotSN.VendorId = @VendorId AND ProductionDateCode = @ProductionDateCode AND ISNULL(ProductionLotNO,
                                                                                                        '') = '' AND Locked = 1 )
        BEGIN
            SELECT  '' AS SLotNO, '' AS ScanSN;
            SET @I_ReturnMessage = 'ServerMessage:物料批号 [' + @ScanSN + '] 之厂商+D/C 被锁定，请解锁后重新扫描站位!' + @Enter;
            SET @I_ExceptionFieldName = 'ScanSN';

            SET @Remarks = @I_ReturnMessage;   		-- RemindType 	
            INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, OprType, RemindType, SideType, LotId, LotSN, SLotNO,
                                                ProductId, Workcenter_MachineId, Operator, WorkcenterId, MachineModel,
                                                ResourceId, UserId, SMTMountId, CreateDate, Remarks, QCCheckFlag,
                                                QCCheckUser, QCCheckDate )
            VALUES  ( @MOId, @MachineNumber, 1, 3, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO, @ProductId,
                      @Workcenter_MachineId, @Operator, @WorkcenterId, @MachineModel, @I_ResourceId, @I_OrBitUserId,
                      @SMTMountId, GETDATE(), @Remarks, 0, '', '' );

            RETURN -1;
        END;
        IF EXISTS ( SELECT TOP 1
                            LockLotSNId
                    FROM    LockLotSN WITH ( NOLOCK )
                    WHERE   LockLotSN.VendorId = @VendorId AND ISNULL(ProductionDateCode, '') = '' AND ProductionLotNO = @ProductionLotNO AND Locked = 1 )
        BEGIN
            SELECT  '' AS SLotNO, '' AS ScanSN;
            SET @I_ReturnMessage = 'ServerMessage:物料批号 [' + @ScanSN + '] 之厂商+生产批次被锁定，请解锁后重新扫描站位!' + @Enter;
            SET @I_ExceptionFieldName = 'ScanSN';

            SET @Remarks = @I_ReturnMessage;   		-- RemindType 	
            INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, OprType, RemindType, SideType, LotId, LotSN, SLotNO,
                                                ProductId, Workcenter_MachineId, Operator, WorkcenterId, MachineModel,
                                                ResourceId, UserId, SMTMountId, CreateDate, Remarks, QCCheckFlag,
                                                QCCheckUser, QCCheckDate )
            VALUES  ( @MOId, @MachineNumber, 1, 3, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO, @ProductId,
                      @Workcenter_MachineId, @Operator, @WorkcenterId, @MachineModel, @I_ResourceId, @I_OrBitUserId,
                      @SMTMountId, GETDATE(), @Remarks, 0, '', '' );

            RETURN -1;
        END;
        IF EXISTS ( SELECT TOP 1
                            LockLotSNId
                    FROM    LockLotSN WITH ( NOLOCK )
                    WHERE   LockLotSN.VendorId = @VendorId AND ProductionDateCode = @ProductionDateCode AND ProductionLotNO = @ProductionLotNO AND Locked = 1 )
        BEGIN
            SELECT  '' AS SLotNO, '' AS ScanSN;
            SET @I_ReturnMessage = 'ServerMessage:物料批号 [' + @ScanSN + '] 之厂商+生产批次+D/C 被锁定，请解锁后重新扫描站位!' + @Enter;
            SET @I_ExceptionFieldName = 'ScanSN';

            SET @Remarks = @I_ReturnMessage;   		-- RemindType 	
            INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, OprType, RemindType, SideType, LotId, LotSN, SLotNO,
                                                ProductId, Workcenter_MachineId, Operator, WorkcenterId, MachineModel,
                                                ResourceId, UserId, SMTMountId, CreateDate, Remarks, QCCheckFlag,
                                                QCCheckUser, QCCheckDate )
            VALUES  ( @MOId, @MachineNumber, 1, 3, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO, @ProductId,
                      @Workcenter_MachineId, @Operator, @WorkcenterId, @MachineModel, @I_ResourceId, @I_OrBitUserId,
                      @SMTMountId, GETDATE(), @Remarks, 0, '', '' );

            RETURN -1;
        END;


	--获取发料表数据
        DECLARE @MWorkcenterid CHAR(12);
        DECLARE @IsIssueToPickingList BIT = 0;
        SELECT TOP 1
                @MLotSN = WW.LotSN, @MLotStatus = WW.LotStatus, @MLotQty = WW.LotQty, @MProductId = WW.ProductId,
                @iscancle = WW.IsCancel, @MobileCellId = WW.CellId, @IsIssueToPickingList = WW.IsIssueToPickingList
		  -- @MWorkcenterId=ww.WorkcenterId
	--@LotSpecificationId=SpecificationId
        FROM    WW_RMInventory WW WITH ( NOLOCK )
        WHERE   LotSN = @ScanSN;

        IF ISNULL(@MLotSN, '') = '' AND EXISTS ( SELECT TOP 1
                                                        1
                                                 FROM   dbo.VendorDeliveryItemLot WITH ( NOLOCK )
                                                 WHERE  LotSN = @ScanSN )
        BEGIN
            EXEC dbo.RmLotsnMoveToWW
                @lotsn = @ScanSN ,
                @issued = 1;
            SELECT TOP 1
                    @MLotSN = WW.LotSN, @MLotStatus = WW.LotStatus, @MLotQty = WW.LotQty, @MProductId = WW.ProductId,
                    @iscancle = WW.IsCancel, @MobileCellId = WW.CellId, @MWorkcenterid = WW.WorkcenterId,
                    @IsIssueToPickingList = WW.IsIssueToPickingList
	--@LotSpecificationId=SpecificationId
            FROM    WW_RMInventory WW WITH ( NOLOCK )
            WHERE   LotSN = @ScanSN;         
        END;

        IF @IsIssueToPickingList = 0
        BEGIN
            SELECT  '' AS SLOtNO, '' AS ScanSN;
            SET @I_ReturnMessage = 'ServerMessage:此物料未经过仓库发料，不允许上线!' + @Enter;
            SET @I_ExceptionFieldName = 'ScanSN';

        END;


        DECLARE @MIssueItemId CHAR(12) = '';
        DECLARE @MIssueId CHAR(12) = '';

        SELECT TOP 1
                @MIssueItemId = dbo.MaterialIssuanceItemLot.MaterialIssuanceItemID
        FROM    dbo.MaterialIssuanceItemLot
        WHERE   LotSN = @ScanSN
        ORDER BY CreateDate DESC;

	-- 如果是没有经过批号转线功能变更库存线体的，才从发料单获取线体
        IF ISNULL(@MIssueItemId, '') <> '' AND NOT EXISTS ( SELECT  1
                                                            FROM    dbo.MConversionItemLot
                                                            WHERE   LotSN = @ScanSN )
        BEGIN
            SELECT  @MIssueId = dbo.MaterialIssuanceItem.MaterialIssuanceID
            FROM    dbo.MaterialIssuanceItem
            WHERE   MaterialIssuanceItemID = @MIssueItemId;

            SELECT  @MWorkcenterid = dbo.MaterialIssuance.ToWorkcenterId
            FROM    dbo.MaterialIssuance
            WHERE   MaterialIssuanceID = @MIssueId;

            IF ISNULL(@MWorkcenterid, '') = ''
            BEGIN
                SELECT TOP 1
                        @MWorkcenterid = c.WorkcenterId
                FROM    dbo.ProductAllotItemLot a WITH ( NOLOCK )
                INNER JOIN dbo.ProductAllotItem b WITH ( NOLOCK ) ON b.ProductAllotItemId = a.ProductAllotItemId
                INNER JOIN dbo.ProductAllot c WITH ( NOLOCK ) ON c.ProductAllotId = b.ProductAllotId
                WHERE   a.LotSN = @ScanSN
                ORDER BY a.CreateDate DESC;
            END;

        END;

        PRINT @MProductId;
        PRINT @Oldproductid;

           --如果不同料号是不能上线
        IF @MProductId <> @Oldproductid
        BEGIN
            SELECT  '' AS SLotNO, '' AS ScanSN, '' AS oldlotsn, '' AS oldproductid;
            SET @I_ReturnMessage = 'ServerMessage:扫描站位【错料】，请检查!' + @Enter;
            SET @I_ExceptionFieldName = 'ScanSN';

            SET @Remarks = @I_ReturnMessage;   		-- RemindType 	
            INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, OprType, RemindType, SideType, LotId, LotSN, SLotNO,
                                                ProductId, Workcenter_MachineId, Operator, WorkcenterId, MachineModel,
                                                ResourceId, UserId, SMTMountId, CreateDate, Remarks, QCCheckFlag,
                                                QCCheckUser, QCCheckDate )
            VALUES  ( @MOId, @MachineNumber, 1, 14, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO, @ProductId,
                      @Workcenter_MachineId, @Operator, @WorkcenterId, @MachineModel, @I_ResourceId, @I_OrBitUserId,
                      @SMTMountId, GETDATE(), @Remarks, 0, '', '' );

            RETURN -1;
        END;

		

		--未经过仓库发料，不允许上线，先管控SMT，AI暂时不管理,只限制C料
        DECLARE @ProductTypeSTDID CHAR(12)= '';
        DECLARE @IsWarehouseCheck BIT = 0;
        SELECT  @IsWarehouseCheck = IsWarehouseCheck
        FROM    dbo.Workcenter
        WHERE   WorkcenterId = @WorkcenterId;
        SELECT  @ProductTypeSTDID = ProductTypeSTDID
        FROM    dbo.Product
        WHERE   ProductId = @MProductId;
        IF @MWorkcenterid <> @WorkcenterId AND LEFT(@WorkcenterName, 1) = 's' AND @ProductTypeSTDID = 'PSTD00000003' 
		--AND  @Workcenterid NOT IN ('WKC10000007P','WKC10000009M','WKC1000001J4','WKC100000097')
            AND @IsWarehouseCheck = 1
        BEGIN
            SELECT  '' AS SLOtNO, '' AS ScanSN;
            SET @I_ReturnMessage = 'ServerMessage:此物料未经过仓库发料或非本条线体，不允许上线!' + @Enter;
            SET @I_ExceptionFieldName = 'ScanSN';

            SET @Remarks = @I_ReturnMessage;   		-- RemindType 	
            INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, OprType, RemindType, SideType, LotId, LotSN, SLotNO,
                                                ProductId, Workcenter_MachineId, Operator, WorkcenterId, MachineModel,
                                                ResourceId, UserId, SMTMountId, CreateDate, Remarks, QCCheckFlag,
                                                QCCheckUser, QCCheckDate )
            VALUES  ( @MOId, @MachineNumber, 1, 20, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO, @ProductId,
                      @Workcenter_MachineId, @Operator, @WorkcenterId, @MachineModel, @I_ResourceId, @I_OrBitUserId,
                      @SMTMountId, GETDATE(), @Remarks, 0, '', '' );

            RETURN -1;
        END;


		--检查工单明细
        DECLARE @KGProductName VARCHAR(30)= '';
        DECLARE @KGProductId CHAR(12)= '';

        SELECT  @KGProductName = prdname
        FROM    dbo.Product (NOLOCK)
        WHERE   ProductId = @MProductId;
	
        SELECT  @KGProductId = ISNULL(ProductId, '')
        FROM    dbo.Product
        WHERE   prdname = 'KG' + @KGProductName;
       
        -- alter by LZH 多合一板工单关联，关联工单可以正常上料
        --查询工单关联关系
        IF @MOName <> ''
        BEGIN
            INSERT  INTO @MOList ( MOId )
            VALUES  ( @MOId );
		    
            IF EXISTS ( SELECT  1
                        FROM    dbo.MOLink
                        WHERE   LinkType = 2 AND (
                                                   MainMOName = @MOName OR LinkMOName = @MOName
                                                 ) )
            BEGIN
                INSERT  INTO @MOList ( MOId )
                        SELECT  LinkMOId
                        FROM    dbo.MOLink
                        WHERE   LinkType = 2 AND MainMOId = @MOId AND ISNULL(LinkMOId, '') <> ''
                        UNION
                        SELECT  MainMOId
                        FROM    dbo.MOLink
                        WHERE   LinkType = 2 AND LinkMOId = @MOId
                        UNION
                        SELECT  b.LinkMOId
                        FROM    dbo.MOLink a
                        INNER JOIN dbo.MOLink b ON a.MainMOId = b.MainMOId
                        WHERE   a.LinkType = 2 AND b.LinkType = 2 AND a.LinkMOId = @MOId
                        UNION
                        SELECT  @MOId;
		    	
		    	
		    	--DELETE @MOList WHERE MOId = @Moid;
            END;  	
        END;
	
        IF NOT EXISTS ( SELECT TOP 1
                                MOItemId
                        FROM    MOItem WITH ( NOLOCK )
                        WHERE   MOId IN ( SELECT DISTINCT
                                                    MOId
                                          FROM      @MOList ) -- MODIFY BY LZH 2023.07.05 增加可以扫描关联工单的物料
                                AND ProductId IN ( @MProductId, @KGProductId ) --ADD BY 1001570 增加KG的料号，2021-04-06
                                AND ItemQtyRequired > 0 AND BOMQtyRequired > 0 )
        BEGIN
            SELECT  '' AS SLOtNO, '' AS ScanSN, '' AS oldlotsn;
            SET @I_ReturnMessage = 'ServerMessage:工单 [' + @MOName + '] 【错料】，上料失败!' + @Enter;

            SET @Remarks = @I_ReturnMessage;   		-- RemindType 	
            INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, OprType, RemindType, SideType, LotId, LotSN, SLotNO,
                                                ProductId, Workcenter_MachineId, Operator, WorkcenterId, MachineModel,
                                                ResourceId, UserId, SMTMountId, CreateDate, Remarks, QCCheckFlag,
                                                QCCheckUser, QCCheckDate )
            VALUES  ( @MOId, @MachineNumber, 1, 8, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO, @ProductId,
                      @Workcenter_MachineId, @Operator, @WorkcenterId, @MachineModel, @I_ResourceId, @I_OrBitUserId,
                      @SMTMountId, GETDATE(), @Remarks, 0, '', '' );

            RETURN -1;
        END;


		-- 扫同一盘料的检查
        IF @OldLotSn = @ScanSN
        BEGIN
            SELECT  '' AS SLotNO, '' AS ScanSN, '' AS oldlotsn, '' AS oldproductid;
            SET @I_ReturnMessage = 'ServerMessage:不能做假，扫了同一盘料!' + @Enter;
            SET @I_ExceptionFieldName = 'ScanSN';

            SET @Remarks = @I_ReturnMessage;   		-- RemindType 	
            INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, OprType, RemindType, SideType, LotId, LotSN, SLotNO,
                                                ProductId, Workcenter_MachineId, Operator, WorkcenterId, MachineModel,
                                                ResourceId, UserId, SMTMountId, CreateDate, Remarks, QCCheckFlag,
                                                QCCheckUser, QCCheckDate )
            VALUES  ( @MOId, @MachineNumber, 1, 15, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO, @ProductId,
                      @Workcenter_MachineId, @Operator, @WorkcenterId, @MachineModel, @I_ResourceId, @I_OrBitUserId,
                      @SMTMountId, GETDATE(), @Remarks, 0, '', '' );

            RETURN -1;
        END;


		--检查 Lot 状态
                --IF ISNULL(@MLotStatus, '0') <> '1'
                --    BEGIN
                --        SELECT  '' AS SLOtNO, '' AS ScanSN, '' AS oldlotsn;
                --        SET @I_ReturnMessage = 'ServerMessage:物料批号 [' + @MLotSN + '] 状态不可用，请重新扫描站位!' + @Enter;
                --        SET @I_ExceptionFieldName = 'ScanSN';
                --        RETURN -1;
                --    END;

		--物料批号是否存在
		--if not exists(select top 1 wwid  from WW_RMInventory with(nolock) where LotSN=@MLotSN and IsCancel=0)
        IF @iscancle <> 0
        BEGIN
            SELECT  '' AS SLOtNO, '' AS ScanSN, '' AS oldlotsn;
            SET @I_ReturnMessage = 'ServerMessage:物料批号 [' + @MLotSN + '] 无效，请重新扫描站位!' + @Enter;
            SET @I_ExceptionFieldName = 'ScanSN';

            SET @Remarks = @I_ReturnMessage;   		-- RemindType 	
            INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, OprType, RemindType, SideType, LotId, LotSN, SLotNO,
                                                ProductId, Workcenter_MachineId, Operator, WorkcenterId, MachineModel,
                                                ResourceId, UserId, SMTMountId, CreateDate, Remarks, QCCheckFlag,
                                                QCCheckUser, QCCheckDate )
            VALUES  ( @MOId, @MachineNumber, 1, 4, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO, @ProductId,
                      @Workcenter_MachineId, @Operator, @WorkcenterId, @MachineModel, @I_ResourceId, @I_OrBitUserId,
                      @SMTMountId, GETDATE(), @Remarks, 0, '', '' );

            RETURN -1;
        END;
		--剩余数是否已为零
        IF ISNULL(@MLotQty, 0) <= 0
        BEGIN
            SELECT  '' AS SLOtNO, '' AS ScanSN, '' AS oldlotsn;
            SET @I_ReturnMessage = 'ServerMessage:物料批号 [' + @MLotSN + '] 可用数已为零，上料失败!' + @Enter;

            SET @Remarks = @I_ReturnMessage;   		-- RemindType 	
            INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, OprType, RemindType, SideType, LotId, LotSN, SLotNO,
                                                ProductId, Workcenter_MachineId, Operator, WorkcenterId, MachineModel,
                                                ResourceId, UserId, SMTMountId, CreateDate, Remarks, QCCheckFlag,
                                                QCCheckUser, QCCheckDate )
            VALUES  ( @MOId, @MachineNumber, 1, 5, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO, @ProductId,
                      @Workcenter_MachineId, @Operator, @WorkcenterId, @MachineModel, @I_ResourceId, @I_OrBitUserId,
                      @SMTMountId, GETDATE(), @Remarks, 0, '', '' );

            RETURN -1;
        END;

		--是否正在使用
        IF EXISTS ( SELECT TOP 1
                            LotSN
                    FROM    LotOnSMT WITH ( NOLOCK )
                    WHERE   LotSN = @MLotSN )
        BEGIN
            SELECT  '' AS SLOtNO, '' AS ScanSN, '' AS oldlotsn;
            SET @I_ReturnMessage = 'ServerMessage:物料批号 [' + @MLotSN + '] 已上料使用,上料失败!' + @Enter;

            SET @Remarks = @I_ReturnMessage;   		-- RemindType 	
            INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, OprType, RemindType, SideType, LotId, LotSN, SLotNO,
                                                ProductId, Workcenter_MachineId, Operator, WorkcenterId, MachineModel,
                                                ResourceId, UserId, SMTMountId, CreateDate, Remarks, QCCheckFlag,
                                                QCCheckUser, QCCheckDate )
            VALUES  ( @MOId, @MachineNumber, 1, 6, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO, @ProductId,
                      @Workcenter_MachineId, @Operator, @WorkcenterId, @MachineModel, @I_ResourceId, @I_OrBitUserId,
                      @SMTMountId, GETDATE(), @Remarks, 0, '', '' );

            RETURN -1;
        END;

        IF EXISTS ( SELECT  1
                    FROM    dbo.OverDueLotSnBake
                    WHERE   LotSn = @MLotSN AND ISNULL(EndTime, '') = '' )
        BEGIN
            SELECT  '' AS SLOtNO, '' AS ScanSN;
            SET @I_ReturnMessage = 'ServerMessage:烘烤未结束，不允许上料!';

            SET @Remarks = @I_ReturnMessage;   		-- RemindType 	
            INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, RemindType, SideType, LotId, LotSN, SLotNO,
                                                ProductId, Workcenter_MachineId, Operator, WorkcenterId, MachineModel,
                                                ResourceId, UserId, SMTMountId, CreateDate, Remarks, QCCheckFlag,
                                                QCCheckUser, QCCheckDate )
            VALUES  ( @MOId, @MachineNumber, 7, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO, @ProductId,
                      @Workcenter_MachineId, @Operator, @WorkcenterId, @MachineModel, @I_ResourceId, @I_OrBitUserId,
                      @SMTMountId, GETDATE(), @Remarks, 0, '', '' );
            RETURN -1;
        END;

			--获取物料批号信息
        SELECT  @MProductName = prdname, @bomid = BOMId
        FROM    Product WITH ( NOLOCK )
        WHERE   Product.ProductId = @MProductId;


		-----yxy 增加逻辑PCB超过六个月必须烘烤，超过12个月OSP勾选才能上料
		-- DECLARE @prdname NVARCHAR(50)=''

		--   SELECT @prdname=b.prdname,@ProductionDateCode=ProductionDateCode FROM dbo.WW_RMInventory a
		--   LEFT JOIN dbo.Product b ON b.ProductId = a.ProductId
		--   WHERE LotSN=@ScanSN
		--IF LEFT(@ProductName,4) IN ('303','S303', 'N303', 'K303', 'KG303')
		--BEGIN

  --      DECLARE 
  --              @date DATETIME = '',
  --              @NowDate DATETIME = GETDATE(),
  --              @DiffMonth INT;

  --      SET @date = dbo.GetFirstdayOrEndday(CAST('20' + LEFT(@ProductionDateCode, 2) AS INT),
  --                                          CAST(RIGHT(@ProductionDateCode, 2) AS INT));

  --      -- 计算月份差
  --      SET @DiffMonth = DATEDIFF(MONTH, @date, @NowDate);

  --      -- 6~12 个月提示烘烤
  --      IF @DiffMonth BETWEEN 6 AND 12
  --      BEGIN
  --          SELECT  '' AS SLotNO, '' AS ScanSN;
  --          SET @I_ReturnMessage = 'ServerMessage:该料号已超期，需要进行烘烤!';
  --          RETURN -1;
  --      END

  --      -- 超过12个月需判断是否勾选OSP
  --      IF @DiffMonth > 12
  --      BEGIN
            
  --          IF  EXISTS ( SELECT 1 FROM dbo.OverDueLotSnBake where LotSn=@ScanSN AND ISNULL(IsOSP,0)=0 )
  --          BEGIN
  --              SELECT  '' AS SLotNO, '' AS ScanSN;
  --              SET @I_ReturnMessage = 'ServerMessage:该料号已超期12月以上且未勾选OSP，不允许上料!';
  --              RETURN -1;
  --          END
  --      END
			
		--END
		
			--yxy

			--超期限制
        SET @ovedue = 20;
        SET @overdue = 0;
        SELECT  @overdue = ISNULL(OverDue, 0), @bomid = BOMId, @overdate = OverDate
        FROM    dbo.Product
        WHERE   ProductId = @MProductId AND ISNULL(BOMId, '') <> '';

        IF ISNULL(@overdue, 0) > 0
            SET @ovedue = @overdue;
        ELSE
            SET @ovedue = 5200;

        IF CONVERT(INT, @ovedue) - CONVERT(INT, [dbo].[DiffWeek](@ProductionDateCode)) < 0 AND @ProductionDateCode <> '111'
        BEGIN
				--烘烤 2019.10.07 
            IF ISNULL(@bomid, '') <> ''
            BEGIN
                IF NOT EXISTS ( SELECT  *
                                FROM    OverDueLotSnBake
                                WHERE   LotSn = @MLotSN )-- OR ISNULL(BakeEndTime, GETDATE()) <= GETDATE()  ) )
                BEGIN
                    SELECT  '' AS SLOtNO, '' AS ScanSN;
                    SET @I_ReturnMessage = 'ServerMessage:该料号已超期，需要进行烘烤!';

                    SET @Remarks = @I_ReturnMessage;   		-- RemindType 	
                    INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, RemindType, SideType, LotId, LotSN, SLotNO,
                                                        ProductId, Workcenter_MachineId, Operator, WorkcenterId,
                                                        MachineModel, ResourceId, UserId, SMTMountId, CreateDate,
                                                        Remarks, QCCheckFlag, QCCheckUser, QCCheckDate )
                    VALUES  ( @MOId, @MachineNumber, 7, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO,
                              @ProductId, @Workcenter_MachineId, @Operator, @WorkcenterId, @MachineModel, @I_ResourceId,
                              @I_OrBitUserId, @SMTMountId, GETDATE(), @Remarks, 0, '', '' );

                    RETURN -1;		  
                END;

                IF EXISTS ( SELECT  1
                            FROM    dbo.OverDueLotSnBake
                            WHERE   LotSn = @MLotSN AND ISNULL(EndTime, '') = '' )
                BEGIN
                    SELECT  '' AS SLOtNO, '' AS ScanSN;
                    SET @I_ReturnMessage = 'ServerMessage:烘烤未结束，不允许上料!';

                    SET @Remarks = @I_ReturnMessage;   		-- RemindType 	
                    INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, RemindType, SideType, LotId, LotSN, SLotNO,
                                                        ProductId, Workcenter_MachineId, Operator, WorkcenterId,
                                                        MachineModel, ResourceId, UserId, SMTMountId, CreateDate,
                                                        Remarks, QCCheckFlag, QCCheckUser, QCCheckDate )
                    VALUES  ( @MOId, @MachineNumber, 7, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO,
                              @ProductId, @Workcenter_MachineId, @Operator, @WorkcenterId, @MachineModel, @I_ResourceId,
                              @I_OrBitUserId, @SMTMountId, GETDATE(), @Remarks, 0, '', '' );
                    RETURN -1;		  
                END;
            END;

            DECLARE @EndTime DATETIME = NULL;

            IF EXISTS ( SELECT  COUNT(OverDueLotSnBakeId)
                        FROM    dbo.OverDueLotSnBake
                        WHERE   LotSn = @MLotSN
                        HAVING  COUNT(OverDueLotSnBakeId) > 1 )
            BEGIN
                SELECT TOP 1
                        @EndTime = EndTime--IIF(EndTime IS NULL, DATEADD(HOUR, 2, CreateDate), EndTime)
                FROM    dbo.OverDueLotSnBake
                WHERE   LotSn = @MLotSN
                ORDER BY CreateDate DESC;
            END;
            ELSE
            BEGIN
                SELECT TOP 1
                        @EndTime = EndTime--IIF(EndTime IS NULL, DATEADD(HOUR, 8, CreateDate), EndTime)
                FROM    dbo.OverDueLotSnBake
                WHERE   LotSn = @MLotSN
                ORDER BY CreateDate DESC;
            END;

            --IF @EndTime > GETDATE()
            --BEGIN
            --    SELECT  '' AS SLOtNO, '' AS ScanSN;
            --    SET @I_ReturnMessage = 'ServerMessage;烘烤时长不足，不可上料！';
            --    RETURN -1;
            --END;
				  --yxy彭波要求取消改项功能
 --           IF DATEDIFF(HOUR, @EndTime, GETDATE()) > 24
 --           BEGIN
 --               SELECT  '' AS SLOtNO, '' AS ScanSN;
 --               SET @I_ReturnMessage = 'ServerMessage:该条码烘烤结束时间超过24小时，请二次烘烤!';

 --               SET @Remarks = @I_ReturnMessage;   		-- RemindType 	
 --               INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, RemindType, SideType, LotId, LotSN, SLotNO,
 --                                                   ProductId, Workcenter_MachineId, Operator, WorkcenterId,
 --                                                   MachineModel, ResourceId, UserId, SMTMountId, CreateDate, Remarks,
 --                                                   QCCheckFlag, QCCheckUser, QCCheckDate )
 --               VALUES  ( @MOId, @MachineNumber, 7, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO, @ProductId,
 --                  @Workcenter_MachineId, @Operator, @WorkcenterId, @MachineModel, @I_ResourceId, @I_OrBitUserId,
 --                         @SMTMountId, GETDATE(), @Remarks, 0, '', '' );
 --RETURN -1;	
 --           END;

   --yxy彭波要求取消改项功能
        END;

		--获取该站位物料信息
        SET @SMTMountItemId = '';
        SET @BaseQty = 0;
        SELECT  @SMTMountItemId = SMTMountItem.SMTMountItemId, @SProductId = SMTMountItem.ProductId,
                @BaseQty = SMTMountItem.BaseQty
        FROM    SMTMountItem WITH ( NOLOCK )
        WHERE   SMTMountId = @SMTMountId AND SLotNO = @SLotNO;
        IF @SMTMountItemId = ''
        BEGIN
            SELECT  '' AS SLOtNO, '' AS ScanSN;
            SET @I_ReturnMessage = 'ServerMessage:产品 [' + @ProductName + '] 面别 [' + @Side + '] 机台 [' + @MachineNumber + '] 不存在该站位 [' + @SLotNO + ']，请检查!';
            RETURN -1;
        END;

			
		--如果料站表物料不等于物料批号物料
        IF ISNULL(@SProductId, '') <> ISNULL(@MProductId, '')
        BEGIN
            SET @IsReplace = 0;

			--检查是否替代物料
			--检查是否替代物料
			--if exists(select top 1 moitemid from MOItem with(nolock) where MOId=@MOId and ProductId=@SProductId and ISNULL(ReplaceGroup,'')<>'')
			--begin	
            SELECT  @ReplaceGroup = ISNULL(ReplaceGroup, '')
            FROM    MOItem(NOLOCK)
            WHERE   MOId = @MOId AND ProductId = @MProductId; 				
				--替代组物料
            IF @ReplaceGroup <> ''
            BEGIN
                IF EXISTS ( SELECT TOP 1
                                    MOItemId
                            FROM    MOItem WITH ( NOLOCK )
                            WHERE   MOId = @MOId AND ProductId = @SProductId AND ReplaceGroup = @ReplaceGroup )
                BEGIN	
                    SET @IsReplace = 1;
                END;
            END;
			--end
	
			--替代物料
            IF EXISTS ( SELECT TOP 1
                                SMTMountId
                        FROM    SMTMountItemReplace WITH ( NOLOCK )
                        WHERE   SMTMountId = @SMTMountId AND SMTMountItemId = @SMTMountItemId AND ProductId = @MProductId )
            BEGIN				
                SET @IsReplace = 1;
            END;			
							
            IF ISNULL(@IsReplace, 0) = 0
            BEGIN
                SELECT  '' AS SLotNO, '' AS ScanSN;
                SET @I_ReturnMessage = 'ServerMessage:机台 [' + @MachineNumber + '] 站位 [' + @SLotNO + ']【错料】[' + @MProductName + '] !' + @Enter;

                SET @Remarks = @I_ReturnMessage;   		-- RemindType 	
                INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, OprType, RemindType, SideType, LotId, LotSN,
                                                    SLotNO, ProductId, Workcenter_MachineId, Operator, WorkcenterId,
                                                    MachineModel, ResourceId, UserId, SMTMountId, CreateDate, Remarks,
                                                    QCCheckFlag, QCCheckUser, QCCheckDate )
                VALUES  ( @MOId, @MachineNumber, 1, 9, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO,
                          @ProductId, @Workcenter_MachineId, @Operator, @WorkcenterId, @MachineModel, @I_ResourceId,
                          @I_OrBitUserId, @SMTMountId, GETDATE(), @Remarks, 0, '', '' );

                RETURN -1;
            END;
        END;

			--IF @IsReplace = 0
			--BEGIN
             

			--end
		--------------------------raoym 20231205------------------------------------------------
        DECLARE @SMTICBurnItemId CHAR(12) ,
            @SMTICMoName NVARCHAR(20) ,
            @CreateDate DATETIME;
        SELECT TOP 1
                @SMTICBurnItemId = SMTICBurnItemId, @CreateDate = CreateDate, @SMTICMoName = MOName
        FROM    dbo.SMTICBurnLabal
        WHERE   SMTICLotNo = @ScanSN;
		
        IF ISNULL(@SMTICBurnItemId, '') <> '' AND RIGHT(@SMTICMoName, 10) <> RIGHT(@MOName, 10)
        BEGIN
            SELECT  '' AS SLotNO, '' AS ScanSN;
            SET @I_ReturnMessage = 'ServerMessage:[' + @ScanSN + '] 条码所属工单[' + @SMTICMoName + ']与输入工单[' + @MOName + ']不匹配，请检查!' + @Enter;
            SET @I_ExceptionFieldName = 'ScanSN';
            RETURN -1;
        END;
			------------------------------------------------------------------------------------------



		--检查该物料批号是否已上料
        IF EXISTS ( SELECT TOP 1
                            LotSN
                    FROM    LotOnSMT WITH ( NOLOCK )
                    WHERE   LotSN = @MLotSN )
        BEGIN		
            SELECT TOP 1
                    @LotOnSMTId = LotOnSMTId, @TempMOId = LotOnSMT.MOId, @TempSLotNO = LotOnSMT.SLotNO,
                    @TempMachineNumber = LotOnSMT.MachineNumber
            FROM    LotOnSMT WITH ( NOLOCK )
            WHERE   LotOnSMT.LotSN = @MLotSN;

			--获取上料工单
            SELECT  @TempMOName = MO.MOName
            FROM    MO(NOLOCK)
            WHERE   MOId = @TempMOId;

            SELECT  '' AS SLOtNO, '' AS ScanSN;
            SET @I_ReturnMessage = 'ServerMessage:物料批号 [ ' + @ScanSN + ' ] 已在工单 [ ' + @TempMOName + ' ] 机台 [' + @TempMachineNumber + '] 站位 [' + @TempSLotNO + '] 上，请检查!' + @Enter;

            SET @Remarks = @I_ReturnMessage;   		-- RemindType 	
            INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, OprType, RemindType, SideType, LotId, LotSN, SLotNO,
                                                ProductId, Workcenter_MachineId, Operator, WorkcenterId, MachineModel,
                                                ResourceId, UserId, SMTMountId, CreateDate, Remarks, QCCheckFlag,
                                                QCCheckUser, QCCheckDate )
            VALUES  ( @MOId, @MachineNumber, 1, 10, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO, @ProductId,
                      @Workcenter_MachineId, @Operator, @WorkcenterId, @MachineModel, @I_ResourceId, @I_OrBitUserId,
                      @SMTMountId, GETDATE(), @Remarks, 0, '', '' );

            RETURN -1;
        END;	
			
		--获取上料盘数
        SET @LotOnSMTCN = 0;
        SELECT  @LotOnSMTCN = ISNULL(COUNT(LotOnSMTId), 0)
        FROM    LotOnSMT WITH ( NOLOCK )
        WHERE   MOId = @MOId AND WorkcenterId = @WorkcenterId AND Side = @Side AND MachineNumber = @MachineNumber AND SLotNO = @SLotNO AND BeginQty > UsedQty;

		--检查是否装配节点,不是装配节点不用限定盘数--
        IF EXISTS ( SELECT TOP 1
                            SpecificationId
                    FROM    Specification(NOLOCK)
                    WHERE   SpecificationId = @LotSpecificationId AND IsAssemblyStep = 1 )
        BEGIN
			--检查上料数量是否多于两盘
            IF ISNULL(@LotOnSMTCN, 0) >= 2
            BEGIN	
                SELECT  '' AS SLOtNO, '' AS ScanSN;
                SET @I_ReturnMessage = 'ServerMessage:机台 [' + @MachineNumber + '] 站位 [' + @SLotNO + '] 不允许同时上料多于两盘，请检查!' + @Enter;

                SET @Remarks = @I_ReturnMessage;   		-- RemindType 	
                INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, OprType, RemindType, SideType, LotId, LotSN,
                                                    SLotNO, ProductId, Workcenter_MachineId, Operator, WorkcenterId,
                                                    MachineModel, ResourceId, UserId, SMTMountId, CreateDate, Remarks,
                                                    QCCheckFlag, QCCheckUser, QCCheckDate )
                VALUES  ( @MOId, @MachineNumber, 1, 11, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO,
                          @ProductId, @Workcenter_MachineId, @Operator, @WorkcenterId, @MachineModel, @I_ResourceId,
                          @I_OrBitUserId, @SMTMountId, GETDATE(), @Remarks, 0, '', '' );

                RETURN -1;			
            END;
        END;

				-- 免检物料预警
        EXEC dbo.usp_LotQualityCheck
            @I_Sender = N'' ,                                      -- nvarchar(200)
            @I_ReturnMessage = @I_ReturnMessage OUTPUT ,           -- nvarchar(max)
            @I_ExceptionFieldName = @I_ExceptionFieldName OUTPUT , -- nvarchar(100)
            @I_LanguageId = '' ,                                   -- char(1)
            @I_PlugInCommand = '' ,                                -- varchar(5)
            @I_OrBitUserId = '' ,                                  -- char(12)
            @I_OrBitUserName = N'' ,                               -- nvarchar(100)
            @I_ResourceId = '' ,                                   -- char(12)
            @I_ResourceName = N'' ,                                -- nvarchar(100)
            @I_PKid = '' ,                                         -- char(12)
            @I_ParentPKId = '' ,                                   -- char(12)
            @I_Parameter = N'' ,                                   -- nvarchar(max)
            @LotSn = @MLotSN ,                                         -- nvarchar(100)
            @MachineNumber = @MachineNumber ,                               -- nvarchar(50)
            @MOname = @MOname;


		--检查是否线外备料，是，则把物料条码对应的飞达编号写入 MOFeederRecord 表
        IF EXISTS ( SELECT TOP 1
                            MOId
                    FROM    MOFeederStock(NOLOCK)
                    WHERE   MOId = @MOId AND LotSN = @MLotSN )
        BEGIN
            SET @FeederNumber = '';
            SELECT  @FeederNumber = FeederNumber
            FROM    MOFeederStock(NOLOCK)
            WHERE   MOId = @MOId AND LotSN = @MLotSN;

			--写入记录
            EXEC SysGetObjectPKId
                '' ,
                'MOFeederRecord' ,
                @MOFeederRecordId OUTPUT;
            INSERT  INTO MOFeederRecord ( MOFeederRecordId, MOId, MOItemTaskId, Side, MachineNumber, SLotNO,
                                          FeederNumber, WorkcenterId, ResourceId, Operator, UserId )
            VALUES  ( @MOFeederRecordId, @MOId, @MOItemTaskId, @Side, @MachineNumber, @SLotNO, @FeederNumber,
                      @WorkcenterId, @I_ResourceId, @Operator, @I_OrBitUserId );

			--删除线外备料记录
            DELETE  MOFeederStock
            WHERE   LotSN = @MLotSN;
        END;

		--if ISNULL(@SMTTyep,'')='SMT'
		--begin
			---注释取消飞达站位绑定的限制2016.11.30 phoenix--
			----是否已完成站位、飞达绑定
			--if not exists(select 1 from MOFeederRecord where MOId=@MOId and Side=@Side and MachineNumber=@MachineNumber and SLotNO=@SLotNO and IsUnLoad=0)
			--begin
			--	--如果非托盘上料
			--	if not exists(select 1 from SMTMountItem where SMTMountId=@SMTMountId and SLotNO=@SLotNO and ( LEFT(FeederModel,3)='WPC' or  LEFT(FeederModel,4)='TRAY'))
			--	begin
			--		select '' as SLotNO,'' as ScanSN

			--		set @I_ReturnMessage='ServerMessage:扫描的站位 ['+@SLotNO+'] 未绑定 Feeder，不允许上料!'+@Enter
			--		return -1
			--	end
			--end

			--获取 Feeder 编号
        SELECT  @FeederNumber = FeederNumber
        FROM    MOFeederRecord WITH ( NOLOCK )
        WHERE   MOId = @MOId AND Side = @Side AND MachineNumber = @MachineNumber AND SLotNO = @SLotNO AND IsUnLoad = 0;
		--end

		--插入到 LotOnSMT 表中，采集上料数据
        EXEC SysGetObjectPKId
            '' ,
            'LotOnSMT' ,
            @LotOnSMTId OUTPUT; --申请主键	
        INSERT  INTO LotOnSMT ( LotOnSMTId, MOId, MOItemTaskId, ProductId, LotId, LotSN, LotProductId, BOMProductId,
                                BeginQty, IsReplace, Side, MachineNumber, SLotNO, BaseQty, FeederNumber, WorkcenterId,
                                ResourceId, Operator, UserId )
        VALUES  ( @LotOnSMTId, @MOId, @MOItemTaskId, @ProductId, @MLotId, @MLotSN, @MProductId, @SProductId, @MLotQty,
                  @IsReplace, @Side, @MachineNumber, @SLotNO, @BaseQty, @FeederNumber, @WorkcenterId, @I_ResourceId,
                  @Operator, @I_OrBitUserId );
		---update for billy  2017.06.25 记录飞达的使用次数
        IF ISNULL(@FeederNumber, '') <> ''
        BEGIN
			--取飞达的已使用次数 
            SELECT  @CanuseNumber = ISNULL(CanuseNumber, 0)
            FROM    ToolManage(NOLOCK)
            WHERE   ToolTypeId = 'URC1000000OA' AND ToolNumber = @FeederNumber; 
            SET @CanuseNumber = @CanuseNumber + @MLotQty;

			--更新飞达使用数量
            UPDATE  ToolManage
            SET     CanuseNumber = @CanuseNumber, ModifyDate = GETDATE()
            WHERE   ToolTypeId = 'URC1000000OA' AND ToolNumber = @FeederNumber; 
        END;

		--如果已经存在，自动卸料
        IF EXISTS ( SELECT  1
                    FROM    dbo.MOLotOnRecord
                    WHERE   LotSN = @MLotSN )
        BEGIN
            DECLARE @tMOLotOnRecordId CHAR(12)= '';
            SELECT TOP 1
                    @tMOLotOnRecordId = MOLotOnRecordId
            FROM    dbo.MOLotOnRecord
            WHERE   LotSN = @MLotSN
            ORDER BY CreateDate DESC; 

            UPDATE  dbo.MOLotOnRecord
            SET     UnLoadQty = @MLotQty, LotOnRemark = '已自动卸料'
            WHERE   MOLotOnRecordId = @tMOLotOnRecordId; -- AND ISNULL(UnLoadQty,0)=0;

            DECLARE @msg NVARCHAR(MAX) = '批号【' + @MLotSN + '】自动卸料中，检查MOLotOnRecord';
			--EXEC dbo.SendMsgToOADoMethod @I_ReturnMessage = @I_ReturnMessage OUTPUT, -- nvarchar(max)
			--                             @TriggerProcedure = N'',                    -- nvarchar(50)
			--                             @SendMsg = @msg,                             -- nvarchar(max)
			--                             @UserName = N'2061399'                             -- nvarchar(max)
			


        END;
        
		

		--上料历史表			
        EXEC SysGetObjectPKId
            '' ,
            'MOLotOnRecord' ,
            @MOLotOnRecordId OUTPUT; --申请主键
        INSERT  INTO MOLotOnRecord ( MOLotOnRecordId, MOId, MOItemTaskId, ProductId, LotId, LotSN, LotProductId,
                                     BOMProductId, BeginQty, IsReplace, Side, MachineNumber, SLotNO, BaseQty,
                                     FeederNumber, WorkcenterId, ResourceId, Operator, UserId, LotOnSMTId )
        VALUES  ( @MOLotOnRecordId, @MOId, @MOItemTaskId, @ProductId, @MLotId, @MLotSN, @MProductId, @SProductId,
                  @MLotQty, @IsReplace, @Side, @MachineNumber, @SLotNO, @BaseQty, @FeederNumber, @WorkcenterId,
                  @I_ResourceId, @Operator, @I_OrBitUserId, @LotOnSMTId );
      
        SET @cellid = '';
        UPDATE  dbo.WW_RMInventory
        SET     IsIssueToPickingList = 1, @cellid = CellId, CellId = '', CellName = '', remark = @I_PlugInCommand,
                Modifydate = GETDATE()
        WHERE   LotSN = @MLotSN; --AND IsIssueToPickingList = 0
		
        IF EXISTS ( SELECT TOP 1
                            1
                    FROM    Cell
                    WHERE   CellId = @cellid AND IsAGVCell = 1 AND IsActivity = 0 )
        BEGIN
            IF NOT EXISTS ( SELECT TOP 1
                                    1
                            FROM    dbo.WW_RMInventory
                            WHERE   CellId = @cellid AND IsIssueToPickingList = 0 )
            BEGIN
                UPDATE  Cell
                SET     IsActivity = 1
                WHERE   CellId = @cellid AND IsActivity = 0 AND IsAGVCell = 1;
            END;
        END;


        SET @Remarks = '换料成功';   		-- RemindType 	
        INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, OprType, RemindType, SideType, LotId, LotSN, SLotNO,
                                            ProductId, Workcenter_MachineId, Operator, WorkcenterId, MachineModel,
                                            ResourceId, UserId, SMTMountId, CreateDate, Remarks, QCCheckFlag,
                                            QCCheckUser, QCCheckDate )
        VALUES  ( @MOId, @MachineNumber, 1, 10, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO, @ProductId,
                  @Workcenter_MachineId, @Operator, @WorkcenterId, @MachineModel, @I_ResourceId, @I_OrBitUserId,
                  @SMTMountId, GETDATE(), @Remarks, 0, '', '' );

		--新增或者修改当前线体的在制工单信息
        IF EXISTS ( SELECT TOP 1
                            WorkcenterWIPId
                    FROM    WorkcenterWIP WITH ( NOLOCK )
                    WHERE   WorkcenterId = @WorkcenterId )
        BEGIN
            SELECT  @WorkcenterWIPId = WorkcenterWIPId
            FROM    WorkcenterWIP WITH ( NOLOCK )
            WHERE   WorkcenterId = @WorkcenterId;

            UPDATE  WorkcenterWIP
            SET     MOId = @MOId, Side = @Side, ModifyDate = GETDATE()
            WHERE   WorkcenterWIPId = @WorkcenterWIPId; 
        END;
        ELSE
        BEGIN
            EXEC SysGetObjectPKId
                '' ,
                'WorkcenterWIP' ,
                @WorkcenterWIPId OUTPUT;
            INSERT  INTO WorkcenterWIP ( WorkcenterWIPId, WorkcenterId, MOId, Side, MakeupNumber )
            VALUES  ( @WorkcenterWIPId, @WorkcenterId, @MOId, @Side, @MakeupNumber );
        END;

		
        SET @NGuid = '';
        SET @NGuid = NEWID();
        INSERT  INTO WorkCenterCellOn ( NGuid, FactoryId, DivisionId, WorkcneterId, CellId, ProductId, IsOn, IsMobile )
        VALUES  ( @NGuid, @UFactoryId, @UDivisionId, @WorkcenterId, @MobileCellId, @Oldproductid, 0, 1 );

		--IF @WorkcenterId='WKC10000009H'
		--begin
        --EXEC TxnBase_WorkCenterMobileCellOn
        --    @I_ReturnMessage = @I_ReturnMessage OUTPUT , -- nvarchar(max)
        --    @I_LanguageId = @I_LanguageId ,                         -- char(1)
        --    @I_PlugInCommand = @I_PlugInCommand ,                      -- varchar(5)
        --    @I_OrBitUserId = @I_OrBitUserId ,                        -- char(12)
        --    @I_OrBitUserName = @I_OrBitUserName ,                     -- nvarchar(100)
        --    @I_ResourceId = @I_ResourceId ,                         -- char(12)
        --    @I_ResourceName = @I_ResourceName ,                      -- nvarchar(100)
        --    @FactoryId = @UFactoryId ,
        --    @DivisionId = @UDivisionId ,
        --    @NGuid = @NGuid ,
        --    @LotStatus = '1' ,
        --    @IsOn = '0';

        UPDATE  WW_RMInventory
        SET     CellId = '', IsIssueToPickingList = 1, CellName = '', WorkcenterId = @MWorkcenterid,
                StorageUser = 'SmtUpline'
        WHERE   FactoryId = @UFactoryId AND LotSN = @MLotSN;

		--去除发料表料车位号
        UPDATE  dbo.MaterialIssuanceItemLot
        SET     IsUpline = 1
        WHERE   LotSN = @MLotSN AND IsUpline = 0;

        SELECT  '' AS SLotNO, '' AS ScanSN, '' oldlotsn, '' AS oldproductid;
        SET @I_ReturnMessage = 'ServerMessage:机台 [' + ISNULL(@MachineNumber, '') + '] 站位 [' + ISNULL(@SLotNO, '') + '] 上料成功!' + ISNULL(@I_ReturnMessage,
                                                                                                        '') + ISNULL(@Enter,
                                                                                                        '');
			
        RETURN 0;
    END;

    RETURN 0;
END;


