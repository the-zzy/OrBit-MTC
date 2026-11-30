-- =============================================
-- Author:		<OrBit Benson>
-- Create date: <2015-10-29>
-- Description:	SMT上料对料 _PDA
-- Remark:
-- =============================================
IF OBJECT_ID(N'dbo.PDA_SMTCheckMLotInput', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.PDA_SMTCheckMLotInput AS BEGIN SET NOCOUNT ON; SELECT N'''' AS value; END');
GO

ALTER PROCEDURE [dbo].[PDA_SMTCheckMLotInput]    @I_Sender NVARCHAR(200) = '' ,                --客户端执行按钮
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
    @ScanSN NVARCHAR(300) = '' ,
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
    @AIIsW BIT = 0
AS
BEGIN

    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    BEGIN TRY
	--获取登陆用户的工厂和部门
        DECLARE @UFactoryId CHAR(12) ,
            @UDivisionId CHAR(12);

        SELECT  @UFactoryId = FactoryId, @UDivisionId = DivisionId
        FROM    dbo.SysUser
        WHERE   UserId = @I_OrBitUserId;          

        IF ISNULL(@UFactoryId, '') = ''
        BEGIN
            SELECT  @UFactoryId = FactoryId
            FROM    Factory
            WHERE   FactoryName = '1000';
        END;

        DECLARE @Vendordeliveryitemid VARCHAR(12)= '';
        DECLARE @Enter NVARCHAR(50) = '';
        DECLARE @SMTMountItemId CHAR(12) = '';
        DECLARE @MLotId CHAR(12) = '';
        DECLARE @MLotSN NVARCHAR(50) = '';
        DECLARE @MLotStatus CHAR(1) = '';
        DECLARE @MLotQty DECIMAL(18, 4);
        DECLARE @MProductId CHAR(12)  = '';
        DECLARE @MProductName NVARCHAR(50) = '';
        DECLARE @LotOnSMTId CHAR(12) = '';
        DECLARE @MOLotOnRecordId CHAR(12) = '';
        DECLARE @LotOnSMTCN INT = 0;
        DECLARE @SProductId CHAR(12) = '';  --站位物料
        DECLARE @IsReplace BIT = 0; --是否替代物料
        DECLARE @TempMOId CHAR(12) = '';
        DECLARE @TempSLotNO VARCHAR(10) = '';
        DECLARE @TempMachineNumber VARCHAR(20) = '';
        DECLARE @TempMOName NVARCHAR(50) = '';
        DECLARE @WorkcenterWIPId CHAR(12) = '';
        DECLARE @MOItemTaskId CHAR(12) = '';  --工单任务ID
        DECLARE @FeederNumber NVARCHAR(50) = '';
        DECLARE @ContrastSLotNO NVARCHAR(50) = ''; --对照站位
        DECLARE @ReplaceGroup NVARCHAR(30) = '';
        DECLARE @MOFeederRecordId CHAR(12) = '';
        DECLARE @LotSpecificationId CHAR(12) = '';
        DECLARE @BaseQty DECIMAL(18, 4) = 0;
        DECLARE @VendorId CHAR(12) = '';               --厂商ID
        DECLARE @ProductionLotNO NVARCHAR(50) = '';    --生产批次
        DECLARE @ProductionDateCode NVARCHAR(50) = ''; --D/C
        DECLARE @CanuseNumber INT;  --飞达使用次数
        DECLARE @iscancle BIT;
        DECLARE @#moid NVARCHAR(12);
        DECLARE @capacity INT;
        DECLARE @ovedue INT= 0;
        DECLARE @overdue INT= 0;
        DECLARE @bomid VARCHAR(12)= '';
        DECLARE @overdate DATETIME= NULL;
        DECLARE @Remarks NVARCHAR(500)= '';
        DECLARE @ReturnValue INT= 0;
        DECLARE @NOW DATETIME = GETDATE();
        DECLARE @Locationid VARCHAR(12)= '';
        DECLARE @OperationType INT = 0;
        DECLARE @ExpirationTime DATETIME;
        DECLARE @Return_Value INT = 0;
        DECLARE @MLotType CHAR(1) = '';

        IF @I_OrBitUserName = 'SC1100'
            SELECT  @Locationid = SiteId
            FROM    dbo.Site_User
            WHERE   UserId = @I_OrBitUserId;
        ELSE
            SET @Locationid = @WorkcenterId;


        DECLARE @NGuid NVARCHAR(50);
       
        DECLARE @MOList TABLE ( MOId CHAR(12) );

        SET @CanuseNumber = 0;
        SET @ScanSN = UPPER(LTRIM(RTRIM(@ScanSN)));
        SET @SLotNO = UPPER(LTRIM(RTRIM(@SLotNO)));
        SET @MachineNumber = UPPER(LTRIM(RTRIM(@MachineNumber)));

        -- ===== SMT 套料放行门禁 =====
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
        -- ===== 门禁结束 =====
        SET @I_ExceptionFieldName = 'ScanSN';
        SET @MakeupNumber = 1;

		--烧录标签合并 --20220425 MrTan
        IF ISNULL(@MOName, '') IN ( '001010590354', '1010668826' )
        BEGIN
            IF dbo.fnQueryCharCountFromStr(@ScanSN, '/') = 9
            BEGIN
                DECLARE @SMTICLotNo NVARCHAR(50) = '';
                SET @SMTICLotNo = [dbo].[fn_GetSplitOfIndex](@ScanSN, '/', 1);
                SET @SMTICLotNo = LTRIM(RTRIM(@SMTICLotNo)); --去除首尾空格 

                IF EXISTS ( SELECT  1
                            FROM    dbo.SMTICBurnLabal
                            WHERE   SMTICLotNo = @SMTICLotNo AND IsScan = 1 )
                BEGIN
                    SET @I_ReturnMessage = 'ServerMessage:该烧录批次已扫描，请勿重复扫描!' + ISNULL(@SMTICLotNo, '');
                    SET @I_ExceptionFieldName = 'ScanSN';
                    RETURN -1;
                END;

                SELECT DISTINCT
                        ScanLable
                INTO    #ScanLable
                FROM    dbo.SMTICBurnLabal
                WHERE   SMTICLotNo = @SMTICLotNo;
				  
                DECLARE @ScanLable NVARCHAR(50)= '';

                DECLARE MyCusrorA CURSOR
                FOR
                SELECT  ScanLable
                FROM    #ScanLable; 
                OPEN MyCusrorA;  
                FETCH NEXT FROM MyCusrorA  INTO @ScanLable;
				 -- 0：fetch 成功  -1：FETCH语句失败或行不在结果集中  
				 -- -2：提取的行不存在  -9：光标未执行提取操作
                WHILE @@FETCH_STATUS = 0
                BEGIN  

                    EXEC @Return_Value= [dbo].[PDA_SMTCheckMLotInput_X03]
                        @I_Sender = @I_Sender , -- nvarchar(200)
                        @I_ReturnMessage = @I_ReturnMessage OUTPUT , -- nvarchar(max)
                        @I_ExceptionFieldName = @I_ExceptionFieldName OUTPUT , -- nvarchar(100)
                        @I_LanguageId = @I_LanguageId , -- char(1)
                        @I_PlugInCommand = @I_PlugInCommand , -- varchar(5)
                        @I_OrBitUserId = @I_OrBitUserId , -- char(12)
                        @I_OrBitUserName = @I_OrBitUserName , -- nvarchar(100)
                        @I_ResourceId = @I_ResourceId , -- char(12)
                        @I_ResourceName = @I_ResourceName , -- nvarchar(100)
                        @I_PKid = @I_PKid , -- char(12)
                        @I_ParentPKId = @I_ParentPKId , -- char(12)
                        @I_Parameter = @I_Parameter , -- nvarchar(100)
                        @MOName = @MOName , -- nvarchar(50)
                        @MachineNumber = @MachineNumber , -- nvarchar(50)
                        @Side = @Side , -- varchar(50)
                        @ScanSN = @ScanSN , -- nvarchar(50)
                        @Operator = @Operator , -- nvarchar(50)
                        @SLotNO = @SLotNO , -- varchar(50)
                        @ProductName = @ProductName , -- varchar(50)
                        @MakeupNumber = 0 , -- int
                        @MOId = @MakeupNumber , -- nvarchar(12)
                        @MOQtyRequired = @MOQtyRequired , -- float
                        @ProductId = @ProductId , -- nvarchar(12)
                        @Workcenter_MachineId = @Workcenter_MachineId , -- nvarchar(12)
                        @WorkcenterId = @WorkcenterId , -- nvarchar(12)
                        @WorkcenterName = @WorkcenterName , -- nvarchar(50)
                        @MachineModel = @MachineModel , -- nvarchar(50)
                        @SMTMountId = @SMTMountId , -- nvarchar(12)
                        @SMTMountName = @SMTMountName , -- nvarchar(50)
                        @SMTTyep = @SMTTyep; -- nvarchar(20)

                    IF @Return_Value <> 0
                        BREAK;
					

                    FETCH NEXT FROM MyCusrorA  INTO @ScanLable;
                END;   
				--关闭游标
                CLOSE MyCusrorA; 
				--销毁游标 
                DEALLOCATE MyCusrorA;  

                IF @Return_Value = 0
                    UPDATE  dbo.SMTICBurnLabal
                    SET     IsScan = 1
                    WHERE   SMTICLotNo = @SMTICLotNo;
				
                RETURN @Return_Value;

            END;
            ELSE
            BEGIN

                EXEC @Return_Value= [dbo].[PDA_SMTCheckMLotInput_X03]
                    @I_Sender = @I_Sender , -- nvarchar(200)
                    @I_ReturnMessage = @I_ReturnMessage OUTPUT , -- nvarchar(max)
                    @I_ExceptionFieldName = @I_ExceptionFieldName OUTPUT , -- nvarchar(100)
                    @I_LanguageId = @I_LanguageId , -- char(1)
                    @I_PlugInCommand = @I_PlugInCommand , -- varchar(5)
                    @I_OrBitUserId = @I_OrBitUserId , -- char(12)
                    @I_OrBitUserName = @I_OrBitUserName , -- nvarchar(100)
                    @I_ResourceId = @I_ResourceId , -- char(12)
                    @I_ResourceName = @I_ResourceName , -- nvarchar(100)
                    @I_PKid = @I_PKid , -- char(12)
                    @I_ParentPKId = @I_ParentPKId , -- char(12)
                    @I_Parameter = @I_Parameter , -- nvarchar(100)
                    @MOName = @MOName , -- nvarchar(50)
                    @MachineNumber = @MachineNumber , -- nvarchar(50)
                    @Side = @Side , -- varchar(50)
                    @ScanSN = @ScanSN , -- nvarchar(50)
                    @Operator = @Operator , -- nvarchar(50)
                    @SLotNO = @SLotNO , -- varchar(50)
                    @ProductName = @ProductName , -- varchar(50)
                    @MakeupNumber = 0 , -- int
                    @MOId = @MakeupNumber , -- nvarchar(12)
                    @MOQtyRequired = @MOQtyRequired , -- float
                    @ProductId = @ProductId , -- nvarchar(12)
                    @Workcenter_MachineId = @Workcenter_MachineId , -- nvarchar(12)
                    @WorkcenterId = @WorkcenterId , -- nvarchar(12)
                    @WorkcenterName = @WorkcenterName , -- nvarchar(50)
                    @MachineModel = @MachineModel , -- nvarchar(50)
                    @SMTMountId = @SMTMountId , -- nvarchar(12)
                    @SMTMountName = @SMTMountName , -- nvarchar(50)
                    @SMTTyep = @SMTTyep; -- nvarchar(20)
            END;

            RETURN @Return_Value;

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
	 
		--  如果扫描的是货架， 则灯全灭  Add by Wang AL 2021.10.28 
        IF CHARINDEX('/', @ScanSN) > 0 AND EXISTS ( SELECT  CellId
                                                    FROM    Cell(NOLOCK)
                                                    WHERE   CellHeader = REPLACE(LEFT(@ScanSN, LEN(@ScanSN) - 4), '/',
                                                                                 '') )
        BEGIN
            EXEC dbo.PDA_LightControlSystem
                @I_Sender = 'CellAllCloseLamp' ,
                @CellName = @ScanSN; -- nvarchar(50)
						
            SELECT  @MOId AS Moid, @MOQtyRequired AS MOQtyRequired, @ProductId AS ProductId, @ProductName AS productname;
            SET @I_ReturnMessage = 'ServerMessage:货架 [' + @ScanSN + '] 的灯已经全灭!' + @Enter;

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


		--工单校验
		
		   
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
            SELECT  @MOId = MOId, @MOQtyRequired = MOQtyRequired, @ProductId = ProductId
            FROM    MO
            WHERE   MOName = '00' + @MOName;

            SELECT  @ProductName = ProductRoot.ProductName, @MakeupNumber = Product.MakeupNumber
            FROM    ProductRoot WITH ( NOLOCK )
            INNER JOIN Product ON ProductRoot.ProductRootId = Product.ProductRootId
            WHERE   Product.ProductId = @ProductId;  --or  Product.ProductId = @refproductid
            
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


			--若该工单存在PCN变更，提示不需要送检首件
            IF EXISTS ( SELECT  *
                        FROM    dbo.TypeCodeItem a
                        INNER JOIN SO b ON b.SOName = a.TypeCodeItemeType
                        INNER JOIN MO c ON c.SOName = b.SOName
                        WHERE   TypeCodeId = 'TPCX0000001P' AND c.MOName = '00' + @MOName AND a.IsStart = 1 AND a.TypeCodeIteme005 <> 'SENDOK' )
            BEGIN
                DECLARE @msg NVARCHAR(MAX)= '';
				
                SELECT  @msg = '基板【PCN变更预警】订单[' + a.TypeCodeItemeType + ']，工单【' + @MOName + '】，原因' + a.TypeCodeIteme001
                FROM    dbo.TypeCodeItem a
                INNER JOIN SO b ON b.SOName = a.TypeCodeItemeType
                INNER JOIN MO c ON c.SOName = b.SOName
                WHERE   TypeCodeId = 'TPCX0000001P' AND c.MOName = '00' + @MOName;
                EXEC dbo.SendMsgToOADoMethod
                    @I_ReturnMessage = @I_ReturnMessage OUTPUT , -- nvarchar(max)
                    @TriggerProcedure = N'' ,                    -- nvarchar(50)
                    @SendMsg = @msg ,                             -- nvarchar(max)
                    @UserName = N'2061399|1003122|1003338';                             -- nvarchar(max)
				

                UPDATE  a
                SET     a.TypeCodeIteme005 = 'SendOK'
                FROM    dbo.TypeCodeItem a
                INNER JOIN SO b ON b.SOName = a.TypeCodeItemeType
                INNER JOIN MO c ON c.SOName = b.SOName
                WHERE   TypeCodeId = 'TPCX0000001P' AND c.MOName = '00' + @MOName;
			
			
			
            END;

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
                        FROM    PersonInfo
                        WHERE   PersonNumber = @Operator AND IsActivity = 1 )
        BEGIN
            SELECT  '' AS ScanSN;
            SET @I_ReturnMessage = 'ServerMessage:作业员工号 [' + @Operator + '] 无效，请检查!' + @Enter;
            SET @I_ExceptionFieldName = 'Operator';
            RETURN -1;
        END;

	--获取工单信息

		-- Add by Wang AL 2023.03.09 检查钢网是否清洗
        --EXEC @ReturnValue= dbo.SMT_OffLineToolCheck
        --    @I_ReturnMessage = @I_ReturnMessage OUTPUT , -- nvarchar(max)
        --    @Side = @Side , -- varchar(50)
        --    @MOId = @MOId , -- nvarchar(12)
        --    @MOName = @MOName , -- nvarchar(12)
        --    @WorkcenterId = @WorkcenterId , -- nvarchar(12)
        --    @WorkcenterName = @WorkcenterName;-- nvarchar(12)

        --IF @ReturnValue = -1
        --BEGIN 
        --    SELECT  '' AS ScanSN;
        --    --SET @I_ReturnMessage = 'ServerMessage:作业员工号 [' + @Operator + '] 无效，请检查!' + @Enter;
        --    --SET @I_ExceptionFieldName = 'Operator';
        --    RETURN -1; 
        --END; 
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





		--2.及时预警，防止生产工单辅料用错；
        IF EXISTS ( SELECT  1
                    FROM    AccessoryUpline
                    WHERE   Moid = @MOId AND ProductType = '锡膏' AND DATEDIFF(HOUR, ModifyDate, GETDATE()) > 3 ) AND DATEPART(MINUTE,
                                                                                                        GETDATE()) = 0 --必须是整点 推送
            AND LEFT(RIGHT(@ProductName, 3), 1) = 'S'
        BEGIN  
				-- 每3小时 提醒一次 添加锡膏，并写入日志表
            DECLARE @tmpMsg NVARCHAR(MAX)= '注意：已超3小时未添加锡膏！请及时进行锡膏添加！';
            EXEC dbo.SendMsgToOADoMethod
                @I_ReturnMessage = @I_ReturnMessage OUTPUT , -- nvarchar(max)
                @TriggerProcedure = N'' ,                    -- nvarchar(50)
                @SendMsg = @tmpMsg ,                             -- nvarchar(max)
                @UserName = N'2061399|1001317';                             -- nvarchar(max)

				
        END;



	--扫机台
        IF ISNULL(@MachineNumber, '') = ''
        BEGIN		
	     
		--获取产品信息
            IF ISNULL(@MOId, '') = '' OR ISNULL(@ProductName, '') = ''
            BEGIN
                SELECT  @MOId = MOId, @MOQtyRequired = MOQtyRequired, @ProductId = ProductId
                FROM    MO
                WHERE   MOName = '00' + @MOName;

                SELECT  @ProductName = ProductRoot.ProductName, @MakeupNumber = Product.MakeupNumber
                FROM    ProductRoot WITH ( NOLOCK )
                INNER JOIN Product ON ProductRoot.ProductRootId = Product.ProductRootId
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
                            FROM    Workcenter_Machine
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
                        FROM    LotOnSMT
                        WHERE   MachineNumber = @MachineNumber AND MOId <> @MOId AND Side = @Side )
            BEGIN
                SET @I_ReturnMessage = 'ServerMessage:机台编号 [' + @MachineNumber + '] 存在非当前工单 [' + @MOName + '] 上料记录，请确认是否选错工单或者需要卸料!' + @Enter + @Side + @MOId;
                SELECT  '' AS ScanSN;
                SET @I_ExceptionFieldName = 'ScanSN';

                SET @Remarks = @I_ReturnMessage;   		-- RemindType 	
                INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, RemindType, SideType, LotId, LotSN, SLotNO,
                                                    ProductId, Workcenter_MachineId, Operator, WorkcenterId,
                                                    MachineModel, ResourceId, UserId, SMTMountId, CreateDate, Remarks,
                                                    QCCheckFlag, QCCheckUser, QCCheckDate )
                VALUES  ( @MOId, @MachineNumber, 1, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO, @ProductId,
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
            INNER JOIN Workcenter ON Workcenter.WorkcenterId = Workcenter_Machine.WorkcenterId
            WHERE   MachineNumber = @MachineNumber AND Workcenter_Machine.IsCancel = 0;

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
                    @SMTMountId = SMTMount.SMTMountId, @SMTMountName = SMTMount.SMTMountName,
                    @SMTTyep = SMTMount.SMTType, @#moid = MOId
            FROM    SMTMount
            WHERE   ProductId = @ProductId AND Side = @Side AND MachineModel = @MachineModel AND MOId = @MOId AND IsActivity = 1
            ORDER BY MOId;

		--如有就直接用 ，如果没有则使用料号+面别+机器型号且正式料站表优先
		---这是第一个查询没有结查的情况下才会执行
            IF ISNULL(@SMTMountId, '') = ''
            BEGIN
                SELECT TOP 1
                        @SMTMountId = SMTMount.SMTMountId, @SMTMountName = SMTMount.SMTMountName,
                        @SMTTyep = SMTMount.SMTType, @#moid = MOId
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
		--select top 10 * from SMTCapacity  where left(workcentermodel,1) = 'S' 
            SELECT  @capacity = StandardCapacity
            FROM    SMTCapacity
            WHERE   ProductId = @ProductId AND Side = @Side AND LEFT(WorkCenterModel, 2) = LEFT(@MachineModel, 2);
		--返回界面数据
		
            SELECT  @SMTMountName AS SMTMountName, @capacity AS capacity, @MachineNumber AS MachineNumber, '' AS SLotNO,
                    '' AS ScanSN, @WorkcenterName AS WorkcenterName, @MOId AS MOID, @ProductId AS ProductId,
                    @MOQtyRequired AS MOQtyRequired, @ProductName AS ProductName, @MakeupNumber AS MakeupNumber,
                    @WorkcenterId AS WorkcenterId, @MachineModel AS MachineModel, @SMTMountId AS SMTMountId,
                    @SMTTyep AS SMTTyep;    
			            
            SET @I_ReturnMessage = 'ServerMessage:机台编号有效[' + @SMTMountName + '] ，请扫描站位!' + @MachineNumber + @Enter;
            SET @I_ExceptionFieldName = 'ScanSN';
            RETURN 0;

        END;


				-- 辅料 检查 ：锡膏  和红胶扫描  
			
		--1.防止生产过程中辅料不扫描或者漏扫；

        SELECT  @MOId = MOId, @ProductName = b.prdname
        FROM    MO a
        LEFT JOIN Product b ON b.ProductId = a.ProductId
        WHERE   MOName = '00' + RIGHT(@MOName, 10);

        IF NOT EXISTS ( SELECT  1
                        FROM    dbo.AccessoryFeeding a
                        INNER JOIN dbo.ProductRoot b ON b.DefaultProductId = a.ProductId
                        WHERE   a.MOId = @MOId 
						--AND a.ProductType = '锡膏'
                                AND a.IsCancel = 0 ) AND LEFT(RIGHT(@ProductName, 3), 1) = 'S' AND @MOName <> '1011244598'      -- SMT 工单必须扫描 锡膏   或  红胶 
        BEGIN
        
		
				-- 每3小时 提醒一次 添加锡膏，并写入日志表
            DECLARE @tmpMsg2 NVARCHAR(MAX)= '注意：请及时进行辅料上线扫描！' + @MOName;
            EXEC dbo.SendMsgToOADoMethod
                @I_ReturnMessage = @I_ReturnMessage OUTPUT , -- nvarchar(max)
                @TriggerProcedure = N'' ,                    -- nvarchar(50)
                @SendMsg = @tmpMsg2 ,                             -- nvarchar(max)
                @UserName = N'2061399';                             -- nvarchar(max)

            SET @I_ReturnMessage = 'ServerMessage: 此工单[' + @MOName + ']未进行辅料上线扫描，不能上料！';
            RETURN -1; 

        END;

	--机台编号不为空换机台
        IF ISNULL(@MachineNumber, '') <> ''  --and  LEFT(@ScanSN,1)<>'R'
        BEGIN	
		----add 2017.12.27
		--获取产品信息
            IF ISNULL(@MOId, '') = '' OR ISNULL(@ProductName, '') = ''
            BEGIN
                SELECT  @MOId = MOId, @MOQtyRequired = MOQtyRequired, @ProductId = ProductId
                FROM    MO
                WHERE   MOName = '00' + @MOName;

                SELECT  @ProductName = ProductRoot.ProductName, @MakeupNumber = Product.MakeupNumber
                FROM    ProductRoot WITH ( NOLOCK )
                INNER JOIN Product ON ProductRoot.ProductRootId = Product.ProductRootId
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

            IF EXISTS ( SELECT TOP 1
                                LotOnSMTId
                        FROM    LotOnSMT
                        WHERE   MachineNumber = @MachineNumber AND MOId <> @MOId AND Side = @Side )
            BEGIN
                SET @I_ReturnMessage = 'ServerMessage:机台编号 [' + @MachineNumber + '] 存在非当前工单 [' + @MOName + '] 上料记录，请确认是否选错工单或者需要卸料!' + @Enter + @MOId + @Side;
                SELECT  '' AS ScanSN;
                SET @I_ExceptionFieldName = 'ScanSN';

                SET @Remarks = @I_ReturnMessage;   		-- RemindType 	
                INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, RemindType, SideType, LotId, LotSN, SLotNO,
                                                    ProductId, Workcenter_MachineId, Operator, WorkcenterId,
                                                    MachineModel, ResourceId, UserId, SMTMountId, CreateDate, Remarks,
                                                    QCCheckFlag, QCCheckUser, QCCheckDate )
                VALUES  ( @MOId, @MachineNumber, 1, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO, @ProductId,
                          @Workcenter_MachineId, @Operator, @WorkcenterId, @MachineModel, @I_ResourceId, @I_OrBitUserId,
                          @SMTMountId, GETDATE(), @Remarks, 0, '', '' );

                RETURN -1;
            END;

		----end add 2017.12.27

		--检查机换机台
            IF LEFT(@ScanSN, 1) = 'S' AND @ScanSN <> @MachineNumber
            BEGIN
                IF EXISTS ( SELECT TOP 1
                                    Workcenter_MachineId
                            FROM    Workcenter_Machine
                            WHERE   MachineNumber = @ScanSN AND IsCancel = 0 )
                BEGIN
                    SET @MachineNumber = @ScanSN;

                    SELECT  @WorkcenterId = Workcenter_Machine.WorkcenterId, @WorkcenterName = Workcenter.WorkcenterName,
                            @MachineModel = Workcenter_Machine.MachineModel
                    FROM    Workcenter_Machine WITH ( NOLOCK )
                    INNER JOIN Workcenter ON Workcenter.WorkcenterId = Workcenter_Machine.WorkcenterId
                    WHERE   MachineNumber = @MachineNumber AND Workcenter_Machine.IsCancel = 0; 

                    IF ISNULL(@WorkcenterId, '') = ''
                    BEGIN
                        SET @I_ReturnMessage = 'ServerMessage:机台编号 [' + @ScanSN + '] 未维护工作中心，请检查!' + @Enter;
                        RETURN -1;
                    END;
                    SET @#moid = '';
                    SET @SMTMountName = '';
                    SET @SMTMountId = '';
				
				--  先扫机指定工单的机台
                    SELECT TOP 1
                            @SMTMountId = SMTMount.SMTMountId, @SMTMountName = SMTMount.SMTMountName,
                            @SMTTyep = SMTMount.SMTType, @#moid = MOId
                    FROM    SMTMount
                    WHERE   ProductId = @ProductId AND Side = @Side AND MachineModel = @MachineModel AND MOId = @MOId AND IsActivity = 1
                    ORDER BY MOId;


				-- 2017-12-09  add if 
                    IF ISNULL(@SMTMountId, '') = ''
                    BEGIN
                        SELECT  @SMTMountId = SMTMount.SMTMountId, @SMTMountName = SMTMount.SMTMountName,
                                @SMTTyep = SMTMount.SMTType, @#moid = MOId
                        FROM    SMTMount WITH ( NOLOCK )
                        WHERE   ProductId = @ProductId AND Side = @Side AND MachineModel = @MachineModel AND ISNULL(MOId,
                                                                                                        '') = '' AND IsActivity = 1;
				
                    END;
                    IF ISNULL(@SMTMountId, '') = ''
                    BEGIN
                        SELECT  '' AS WorkcenterName, '' AS SMTMountName, '' AS MachineNumber, '' AS SLotNO,
                                '' AS ScanSN;
                        SET @I_ReturnMessage = 'ServerMessage:没找到产品 [' + @ProductName + '] 面别 [' + @Side + '] 机台 [' + @ScanSN + '] 对应的料站表，请检查!1' + @Enter;
                        RETURN -1;
                    END;
                END;

			--select * from SMTCapacity
                SELECT  @capacity = StandardCapacity
                FROM    SMTCapacity
                WHERE   ProductId = @ProductId AND Side = @Side AND LEFT(WorkCenterModel, 2) = LEFT(@MachineModel, 2);
			--返回界面数据
                SELECT  @WorkcenterName AS WorkcenterName, @SMTMountName AS SMTMountName, @capacity AS capacity,
                        @MachineNumber AS MachineNumber, '' AS SLotNO, '' AS ScanSN, @ProductId AS ProductId,
                        @MOQtyRequired AS MOQtyRequired, @ProductName AS ProductName, @MakeupNumber AS MakeupNumber,
                        @Workcenter_MachineId AS Workcenter_MachineId, @WorkcenterId AS WorkcenterId,
                        @MachineModel AS MachineModel, @SMTMountId AS SMTMountId, @SMTTyep AS SMTTyep;     
                SET @I_ReturnMessage = 'ServerMessage:机台编号有效，请扫描站位75!' + @Enter;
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
                FROM    Workcenter_Machine
                INNER JOIN Workcenter ON Workcenter.WorkcenterId = Workcenter_Machine.WorkcenterId
                WHERE   MachineNumber = @MachineNumber AND Workcenter_Machine.IsCancel = 0;

                IF NOT EXISTS ( SELECT TOP 1
                                        SMTMountId
                                FROM    SMTMount WITH ( NOLOCK )
                                WHERE   ProductId = @ProductId AND Side = @Side AND MachineModel = @MachineModel AND IsActivity = 1 )
                BEGIN
                    SELECT  '' AS WorkcenterName, '' AS SMTMountName, '' AS MachineNumber, '' AS SLotNO, '' AS ScanSN;
                    SET @I_ReturnMessage = 'ServerMessage:没找到产品 [' + @ProductName + '] 面别 [' + @Side + '] 机台 [' + @ScanSN + '] 对应的料站表，请检查!2' + @Enter;
                    RETURN -1;
                END;

			--获取料站表信息
                SET @#moid = '';
                SET @SMTMountName = '';
                SET @SMTMountId = '';
                SELECT TOP 1
                        @SMTMountId = SMTMount.SMTMountId, @SMTMountName = SMTMount.SMTMountName,
                        @SMTTyep = SMTMount.SMTType, @#moid = MOId
                FROM    SMTMount --with(nolock)
                WHERE   ProductId = @ProductId AND Side = @Side AND MachineModel = @MachineModel AND MOId = @MOId AND IsActivity = 1;

                IF ISNULL(@SMTMountId, '') = ''
                BEGIN
				--获取料站表信息
                    SELECT  @SMTMountId = SMTMount.SMTMountId, @SMTMountName = SMTMount.SMTMountName,
                            @SMTTyep = SMTMount.SMTType
                    FROM    SMTMount WITH ( NOLOCK )
                    WHERE   ProductId = @ProductId AND Side = @Side AND MachineModel = @MachineModel AND ISNULL(MOId, '') = '' AND IsActivity = 1; 
                END;
                IF ISNULL(@SMTMountId, '') = ''
                BEGIN
                    SELECT  '' AS WorkcenterName, '' AS SMTMountName, '' AS MachineNumber, '' AS SLotNO, '' AS ScanSN;
                    SET @I_ReturnMessage = 'ServerMessage:没找到产品 [' + @ProductName + '] 面别 [' + @Side + '] 机台 [' + @ScanSN + '] 对应的料站表，请检查!1' + @Enter;
                    RETURN -1;
                END;
            END;

		-- Add by Wang AL 2019.07.24
            IF ISNULL(@Workcenter_MachineId, '') = ''
            BEGIN 
                SELECT  @Workcenter_MachineId = Workcenter_MachineId
                FROM    Workcenter_Machine
                WHERE   MachineNumber = @MachineNumber AND IsCancel = 0; 
            END; 

		
		--站位为空
            IF ISNULL(@SLotNO, '') = ''
            BEGIN
                SET @SLotNO = '';		
			
			--检查槽位号是否存在
                IF EXISTS ( SELECT TOP 1
                                    SMTMountItemId
                            FROM    SMTMountItem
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
                    FROM    Machine_SLotNO
                    WHERE   Workcenter_MachineId = @Workcenter_MachineId AND ContrastSLotNO = @ScanSN;	
                END;

			--检查槽位号是否存在
                IF ISNULL(@SLotNO, '') = ''
                BEGIN
                    SELECT  '' AS SLotNO, '' AS ScanSN;
                    SET @I_ReturnMessage = 'ServerMessage:扫描的站位[' + @Workcenter_MachineId + '] [' + @ScanSN + '] 无效!' + @Enter;
                    SET @I_ExceptionFieldName = 'ScanSN';
                    RETURN -1;
                END;

			-- Add by Wang RT 2020.04.09
            --IF @MachineModel = 'NPM' AND NOT EXISTS ( SELECT TOP 1
            --                                                    1
            --                                          FROM      dbo.SMTMountItem
            --                                          WHERE     SMTMountId = @SMTMountId AND SLotNO = @ScanSN )
            --BEGIN 
            --    SELECT  '' AS SLOtNO, '' AS ScanSN
            --    SET @I_ReturnMessage = 'ServerMessage:不存在该站位,请检查!' + @Enter
            --    RETURN -1
     --END 

			--- 控制换料只能用换料程序。2018-01-09  mhy
                IF EXISTS ( SELECT TOP 1
                                    LotOnSMTId
                            FROM    LotOnSMT
                            WHERE   MOId = @MOId AND MachineNumber = @MachineNumber AND Side = @Side AND SLotNO = @SLotNO )
                BEGIN
                    SELECT  '' AS SLOtNO, '' AS ScanSN;
                    SET @I_ReturnMessage = 'ServerMessage:工位：[' + @SLotNO + '],已有上料记录，只用换料程序进行换料扫描!' + @Enter;

                    SET @Remarks = @I_ReturnMessage;   		-- RemindType 	
                    INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, RemindType, SideType, LotId, LotSN, SLotNO,
                                                        ProductId, Workcenter_MachineId, Operator, WorkcenterId,
                                                        MachineModel, ResourceId, UserId, SMTMountId, CreateDate,
                                                        Remarks, QCCheckFlag, QCCheckUser, QCCheckDate )
                    VALUES  ( @MOId, @MachineNumber, 2, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO,
                              @ProductId, @Workcenter_MachineId, @Operator, @WorkcenterId, @MachineModel, @I_ResourceId,
                              @I_OrBitUserId, @SMTMountId, GETDATE(), @Remarks, 0, '', '' );

                    RETURN -1;
                END;
		
		--获取站位料号
                CREATE TABLE #SlotNOProduct ( PRODUCTID CHAR(12) );
                INSERT  INTO #SlotNOProduct ( PRODUCTID )
                        SELECT DISTINCT
                                A.ProductId
                        FROM    dbo.SMTMountItem A
                        INNER JOIN MOItem b WITH ( NOLOCK ) ON b.ProductId = A.ProductId
                        WHERE   SLotNO = @SLotNO AND A.SMTMountId = @SMTMountId AND b.MOId = @MOId AND b.ItemQtyRequired > 0;
	  
                INSERT  INTO #SlotNOProduct ( PRODUCTID )
                        SELECT DISTINCT
                                h.ProductId
                        FROM    dbo.SMTMountItemReplace h
                        INNER JOIN dbo.SMTMountItem A ON A.SMTMountItemId = h.SMTMountItemId
                        INNER JOIN MOItem b WITH ( NOLOCK ) ON b.ProductId = h.ProductId
                        WHERE   SLotNO = @SLotNO AND A.SMTMountId = @SMTMountId AND b.MOId = @MOId AND b.ItemQtyRequired > 0;
     


                DECLARE @MobileCellId CHAR(12)= '';
                DECLARE @MoBileCellName NVARCHAR(50)= '';--移动料车货架位	
		

			--返回界面数据
                SELECT  @MachineNumber AS MachineNumber, @SLotNO AS SLotNO, '' AS ScanSN, @MOId AS MOID,
                        @ProductId AS ProductId, @MOQtyRequired AS MOQtyRequired, @ProductName AS ProductName,
                        @MakeupNumber AS MakeupNumber, @Workcenter_MachineId AS Workcenter_MachineId,
                        @WorkcenterId AS WorkcenterId, @MachineModel AS MachineModel, @SMTMountId AS SMTMountId,
                        @SMTTyep AS SMTTyep;              
                SET @I_ReturnMessage = 'ServerMessage:请扫描物料条码55!' + ISNULL(@MoBileCellName, '') + @ScanSN;
                SET @I_ExceptionFieldName = 'ScanSN';
                RETURN 0;
            END;

            IF EXISTS ( SELECT  1
                        FROM    dbo.WW_RMInventory
                        WHERE   LotSN = @ScanSN )
                SET @MLotType = 'R';
            ELSE
                SET @MLotType = 'B';

			-- 后续移植到这以上要修改
            IF @MLotType <> 'R'
            BEGIN
                SELECT  '' AS SLotNO, '' AS ScanSN;
                SET @I_ReturnMessage = 'ServerMessage:[' + @ScanSN + '] 非物料批号，请重新扫描站位!' + @Enter;
                SET @I_ExceptionFieldName = 'ScanSN';
                RETURN -1;
            END;
		
		--MrTan 2022-07-11
		--如果为烧录芯片，则检查当前条码从打印时间开始到现在是否超过168小时，若超过则提示去烘烤
            DECLARE @SMTICBurnItemId CHAR(12) ,
                @SMTICMoName NVARCHAR(20) ,
                @ICPrdname NVARCHAR(50) ,
                @CreateDate DATETIME;
            SELECT TOP 1
                    @SMTICBurnItemId = SMTICBurnItemId, @CreateDate = CreateDate, @SMTICMoName = MOName,
                    @ICPrdname = ICProductName
            FROM    dbo.SMTICBurnLabal
            WHERE   SMTICLotNo = @ScanSN;

   --         IF ISNULL(@SMTICBurnItemId, '') <> '' AND DATEDIFF(HOUR, @CreateDate, GETDATE()) > 168
   --         BEGIN
   --             SELECT  '' AS SLotNO, '' AS ScanSN;
   --             SET @I_ReturnMessage = 'ServerMessage:[' + @ScanSN + '] (IC烧录)拆封时间超过168小时，请将IC物料拿去烘烤!' + @Enter;
   --             SET @I_ExceptionFieldName = 'ScanSN';
   --             RETURN -1;
   --         END;
			----------------------------raoym 20231205------------------------------------------------
   --         IF ISNULL(@SMTICBurnItemId, '') <> '' AND RIGHT(@SMTICMoName, 10) <> RIGHT(@MOName, 10)
   --         BEGIN
   --             SELECT  '' AS SLotNO, '' AS ScanSN;
   --             SET @I_ReturnMessage = 'ServerMessage:[' + @ScanSN + '] 条码所属工单[' + @SMTICMoName + ']与输入工单[' + @MOName + ']不匹配，请检查!' + @Enter;
   --             SET @I_ExceptionFieldName = 'ScanSN';
   --             RETURN -1;
   --         END;

			--20251125 xss 烧录房新增领料卡控逻辑		
            IF ISNULL(@SMTICBurnItemId, '') <> ''
            BEGIN 

                IF DATEDIFF(HOUR, @CreateDate, GETDATE()) > 168
                BEGIN
                    SELECT  '' AS SLotNO, '' AS ScanSN;
                    SET @I_ReturnMessage = 'ServerMessage:[' + @ScanSN + '] (IC烧录)拆封时间超过168小时，请将IC物料拿去烘烤!' + @Enter;
                    SET @I_ExceptionFieldName = 'ScanSN';
                    RETURN -1;
                END;
				--------------------------raoym 20231205------------------------------------------------
                IF RIGHT(@SMTICMoName, 10) <> RIGHT(@MOName, 10)
                BEGIN
                    SELECT  '' AS SLotNO, '' AS ScanSN;
                    SET @I_ReturnMessage = 'ServerMessage:[' + @ScanSN + '] 条码所属工单[' + @SMTICMoName + ']与输入工单[' + @MOName + ']不匹配，请检查!' + @Enter;
                    SET @I_ExceptionFieldName = 'ScanSN';
                    RETURN -1;
                END;
				
                IF NOT EXISTS ( SELECT  1
                                FROM    StockListICLLDS
                                WHERE   LotSN = @ScanSN OR (
                                                             OrderNo = @SMTICMoName AND ProductId = @ICPrdname
                                                           ) )
                BEGIN
                    SELECT  '' AS SLotNO, '' AS ScanSN;
                    SET @I_ReturnMessage = 'ServerMessage:[' + @ScanSN + '] 条码暂未在IC物料领料点收扫描，请检查!' + @Enter;
                    SET @I_ExceptionFieldName = 'ScanSN';
                    RETURN -1;
                END;
            END; 


			------------------------------------------------------------------------------------------
		--Lot 是否存在
            IF NOT EXISTS ( SELECT TOP 1
                                    WWId
                            FROM    WW_RMInventory WITH ( NOLOCK )
                            WHERE   LotSN = @ScanSN )
            BEGIN
                IF EXISTS ( SELECT TOP 1
                                    1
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
                                WHERE   LotSN = @MLotSN )
                BEGIN
                    SELECT  '' AS SLotNO, '' AS ScanSN;
                    SET @I_ReturnMessage = 'ServerMessage:物料批号 [' + @ScanSN + '] 不存在，请重新扫描站位!' + @Enter;
                    SET @I_ExceptionFieldName = 'ScanSN';
                    RETURN -1;
                END;
            END;



		  --IF EXISTS(SELECT TOP 1 1 FROM dbo.HumidityElementUnpacking WHERE LotSN=@ScanSN  ORDER BY ScanTime DESC )
		  --BEGIN
		  --    SELECT TOP 1 @OperationType = OperationType,@ExpirationTime=DATEADD(HOUR,ControlHours,ScanTime)  FROM dbo.HumidityElementUnpacking WHERE LotSN=@ScanSN  ORDER BY ScanTime DESC 
		  --    IF @OperationType=1  AND GETDATE()>@ExpirationTime
			 -- BEGIN 
				--	SELECT  '' AS SLotNO, '' AS ScanSN;
    --                SET @I_ReturnMessage = 'ServerMessage:提醒此主批号 [' + @ScanSN + '] 需烘烤!' + @Enter;
    --                SET @I_ExceptionFieldName = 'ScanSN';
    --                RETURN -1;
			 -- END 
			  
			 -- IF @OperationType=2
			 -- BEGIN 
				--	SELECT  '' AS SLotNO, '' AS ScanSN;
    --                SET @I_ReturnMessage = 'ServerMessage:提醒此主批号 [' + @ScanSN + '] 未解封!' + @Enter;
    --                SET @I_ExceptionFieldName = 'ScanSN';
    --                RETURN -1;
			 -- END 
		  --END

		--- 查询物料厂商、生产批次、D/C
            SELECT  @VendorId = VendorId, @ProductionLotNO = ProductionLotNO, @ProductionDateCode = ProductionDateCode
            FROM    VendorDeliveryItemLot WITH ( NOLOCK )
            WHERE   LotSN = @ScanSN;

		--add2022-06-30 cjc 物料封存检查
            IF EXISTS ( SELECT  1
                        FROM    RMInventoryLock a
                        LEFT JOIN dbo.WW_RMInventory b ON b.WWId = a.WWId
                        WHERE   b.LotSN = @ScanSN AND a.LockStatus = '2' )
            BEGIN		
                SET @I_ReturnMessage = 'ServerMessage:该物料已被在线封存，请联系品质部解封!';
                RETURN -1;
            END;
		--add2022-06-30 cjc 物料封存检查
	    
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
                INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, RemindType, SideType, LotId, LotSN, SLotNO,
                                                    ProductId, Workcenter_MachineId, Operator, WorkcenterId,
                                                    MachineModel, ResourceId, UserId, SMTMountId, CreateDate, Remarks,
                                                    QCCheckFlag, QCCheckUser, QCCheckDate )
                VALUES  ( @MOId, @MachineNumber, 3, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO, @ProductId,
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
                INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, RemindType, SideType, LotId, LotSN, SLotNO,
                                                    ProductId, Workcenter_MachineId, Operator, WorkcenterId,
                                                    MachineModel, ResourceId, UserId, SMTMountId, CreateDate, Remarks,
                                                    QCCheckFlag, QCCheckUser, QCCheckDate )
                VALUES  ( @MOId, @MachineNumber, 3, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO, @ProductId,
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
                INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, RemindType, SideType, LotId, LotSN, SLotNO,
                                                    ProductId, Workcenter_MachineId, Operator, WorkcenterId,
                                                    MachineModel, ResourceId, UserId, SMTMountId, CreateDate, Remarks,
                                                    QCCheckFlag, QCCheckUser, QCCheckDate )
                VALUES  ( @MOId, @MachineNumber, 3, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO, @ProductId,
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
                INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, RemindType, SideType, LotId, LotSN, SLotNO,
                                                    ProductId, Workcenter_MachineId, Operator, WorkcenterId,
                                                    MachineModel, ResourceId, UserId, SMTMountId, CreateDate, Remarks,
                                                    QCCheckFlag, QCCheckUser, QCCheckDate )
                VALUES  ( @MOId, @MachineNumber, 3, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO, @ProductId,
                          @Workcenter_MachineId, @Operator, @WorkcenterId, @MachineModel, @I_ResourceId, @I_OrBitUserId,
                          @SMTMountId, GETDATE(), @Remarks, 0, '', '' );
                RETURN -1;
            END;

		--获取发料表数据
	--获取发料表数据
            DECLARE @MWorkcenterid CHAR(12);
            DECLARE @IsIssueToPickingList BIT = 0;
            SELECT TOP 1
                    @MLotSN = WW.LotSN, @MLotStatus = WW.LotStatus, @MLotQty = WW.LotQty, @MProductId = WW.ProductId,
                    @iscancle = WW.IsCancel, @MobileCellId = WW.CellId, @MWorkcenterid = WW.WorkcenterId,
                    @IsIssueToPickingList = WW.IsIssueToPickingList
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
                        @IsIssueToPickingList = IsIssueToPickingList
                FROM    WW_RMInventory WW WITH ( NOLOCK )
                WHERE   LotSN = @ScanSN;         
            END;
            IF @IsIssueToPickingList = 0   --- 2022-10-11 mhy
            BEGIN
                SELECT  '' AS SLOtNO, '' AS ScanSN;
                SET @I_ReturnMessage = 'ServerMessage:物料批号 [' + @MLotSN + '] 未经过仓库发料,不能上线扫描!' + @Enter;
                SET @I_ExceptionFieldName = 'ScanSN';

            END;

			
 

		--未经过仓库发料，不允许上线，先管控SMT，AI暂时不管理
            DECLARE @ProductTypESTDID CHAR(12)= '';
            DECLARE @IsWarehouseCheck BIT = 0;
            SELECT  @ProductTypESTDID = ISNULL(ProductTypeSTDID, 0)
            FROM    dbo.Product
            WHERE   ProductId = @MProductId;
            SELECT  @IsWarehouseCheck = IsWarehouseCheck
            FROM    dbo.Workcenter
            WHERE   WorkcenterId = @WorkcenterId;

			PRINT @WorkcenterId
			PRINT @MWorkcenterid
            IF @WorkcenterId <> @MWorkcenterid AND LEFT(@WorkcenterName, 1) = 's' AND @ProductTypESTDID = 'PSTD00000003' 
		--AND  @Workcenterid NOT IN ('WKC10000007P','WKC10000009M','WKC1000001J4','WKC100000097')
                AND @IsWarehouseCheck = 1
            BEGIN
                SELECT  '' AS SLOtNO, '' AS ScanSN;
                SET @I_ReturnMessage = 'ServerMessage:物料批号 [' + @MLotSN + '] 未经过仓库发料或非本条线体，请重新扫描站位!' + @Enter;
                SET @I_ExceptionFieldName = 'ScanSN';

                SET @Remarks = @I_ReturnMessage;   		-- RemindType 	
                INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, RemindType, SideType, LotId, LotSN, SLotNO,
                                                    ProductId, Workcenter_MachineId, Operator, WorkcenterId,
                                                    MachineModel, ResourceId, UserId, SMTMountId, CreateDate, Remarks,
                                                    QCCheckFlag, QCCheckUser, QCCheckDate )
                VALUES  ( @MOId, @MachineNumber, 20, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO,
                          @ProductId, @Workcenter_MachineId, @Operator, @WorkcenterId, @MachineModel, @I_ResourceId,
                          @I_OrBitUserId, @SMTMountId, GETDATE(), @Remarks, 0, '', '' );

                RETURN -1;

            END;


		--检查 Lot 状态


		--物料批号是否存在
		--if not exists(select top 1 wwid  from WW_RMInventory with(nolock) where LotSN=@MLotSN and IsCancel=0)
            IF @iscancle <> 0
            BEGIN
                SELECT  '' AS SLOtNO, '' AS ScanSN;
                SET @I_ReturnMessage = 'ServerMessage:物料批号 [' + @MLotSN + '] 无效，请重新扫描站位!' + @Enter;
                SET @I_ExceptionFieldName = 'ScanSN';

                SET @Remarks = @I_ReturnMessage;   		-- RemindType 	
                INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, RemindType, SideType, LotId, LotSN, SLotNO,
                                                    ProductId, Workcenter_MachineId, Operator, WorkcenterId,
                                                    MachineModel, ResourceId, UserId, SMTMountId, CreateDate, Remarks,
                                                    QCCheckFlag, QCCheckUser, QCCheckDate )
                VALUES  ( @MOId, @MachineNumber, 4, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO, @ProductId,
                          @Workcenter_MachineId, @Operator, @WorkcenterId, @MachineModel, @I_ResourceId, @I_OrBitUserId,
                          @SMTMountId, GETDATE(), @Remarks, 0, '', '' );

                RETURN -1;
            END;

		--剩余数是否已为零
            /*IF ISNULL(@MLotQty, 0) <= 0
            BEGIN
                SELECT  '' AS SLOtNO, '' AS ScanSN;
                SET @I_ReturnMessage = 'ServerMessage:物料批号 [' + @MLotSN + '] 可用数已为零，上料失败!' + @Enter;

                SET @Remarks = @I_ReturnMessage;   		-- RemindType 	
                INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, RemindType, SideType, LotId, LotSN, SLotNO,
                                                    ProductId, Workcenter_MachineId, Operator, WorkcenterId,
                                                    MachineModel, ResourceId, UserId, SMTMountId, CreateDate, Remarks,
                                                    QCCheckFlag, QCCheckUser, QCCheckDate )
                VALUES  ( @MOId, @MachineNumber, 5, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO, @ProductId,
                          @Workcenter_MachineId, @Operator, @WorkcenterId, @MachineModel, @I_ResourceId, @I_OrBitUserId,
                          @SMTMountId, GETDATE(), @Remarks, 0, '', '' );

                RETURN -1;
            END;*/

			--是否正在使用
            IF EXISTS ( SELECT TOP 1
                                LotSN
                        FROM    LotOnSMT WITH ( NOLOCK )
                        WHERE   LotSN = @MLotSN )
            BEGIN
                SELECT  '' AS SLOtNO, '' AS ScanSN;
                SET @I_ReturnMessage = 'ServerMessage:物料批号 [' + @MLotSN + '] 已上料使用,上料失败!' + @Enter;

                SET @Remarks = @I_ReturnMessage;   		-- RemindType 	
                INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, RemindType, SideType, LotId, LotSN, SLotNO,
                                                    ProductId, Workcenter_MachineId, Operator, WorkcenterId,
                                                    MachineModel, ResourceId, UserId, SMTMountId, CreateDate, Remarks,
                                                    QCCheckFlag, QCCheckUser, QCCheckDate )
                VALUES  ( @MOId, @MachineNumber, 6, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO, @ProductId,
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
                                                    ProductId, Workcenter_MachineId, Operator, WorkcenterId,
                                                    MachineModel, ResourceId, UserId, SMTMountId, CreateDate, Remarks,
                                                    QCCheckFlag, QCCheckUser, QCCheckDate )
                VALUES  ( @MOId, @MachineNumber, 7, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO, @ProductId,
                          @Workcenter_MachineId, @Operator, @WorkcenterId, @MachineModel, @I_ResourceId, @I_OrBitUserId,
                          @SMTMountId, GETDATE(), @Remarks, 0, '', '' );
                RETURN -1;
            END;

			--获取物料批号信息
            SELECT  @MProductName = prdname, @bomid = BOMId
            FROM    Product WITH ( NOLOCK )
            WHERE   Product.ProductId = @MProductId;


			  -- 在存储过程中原有注释位置替换为以下代码：
			-- 位置：在 yxy 增加逻辑 PCB 超过六个月必须烘烤的代码块

            DECLARE @prdname NVARCHAR(50) = '';
            DECLARE @date DATETIME = '';
            DECLARE @NowDate DATETIME = GETDATE();
            DECLARE @DiffMonth INT;
            DECLARE @UserDefinBatchID VARCHAR(12) = '';
            DECLARE @HasOSP BIT = 0;
            DECLARE @HasBakeRecord BIT = 0;

			-- 获取料号和生产日期码
            SELECT TOP 1
                    @prdname = b.prdname, @ProductionDateCode = a.ProductionDateCode
            FROM    dbo.WW_RMInventory a WITH ( NOLOCK )
            LEFT JOIN dbo.Product b WITH ( NOLOCK ) ON b.ProductId = a.ProductId
            WHERE   a.LotSN = @ScanSN
            ORDER BY a.ReceiveDate DESC;  -- 找到最新的一笔记录

			-- 从 OverDueLotSnBake 表中查找该 LotSn 最新的一笔记录，获取关联的 UserDefinBathId
            SELECT TOP 1
                    @UserDefinBatchID = UserDefinBathId
            FROM    dbo.OverDueLotSnBake WITH ( NOLOCK )
            WHERE   LotSn = @ScanSN
            ORDER BY CreateDate DESC;  -- 找到最新的一笔关联记录

			-- 判断料号是否为 303 系列
            IF LEFT(@prdname, 4) IN ( '303', 'S303', 'N303', 'K303', 'KG303' )
            BEGIN
				-- 第一优先级：检查是否已经 OSP 过（OSP 是最大的）
                IF EXISTS ( SELECT  1
                            FROM    dbo.OverDueLotSnBake WITH ( NOLOCK )
                            WHERE   LotSn = @ScanSN AND ISNULL(IsOSP, 0) = 1 )
                BEGIN
					-- 已经 OSP 过，直接放行，不做任何拦截
                    SET @HasOSP = 1;
                    GOTO SKIP_CHECK;
                END;

				-- 如果 OverDueLotSnBake 中没有该 LotSn 的记录，先插入初始数据
				-- 注意：插入两年前的记录是为了确保 OSP 勾选不算作烘烤记录，只是基础数据占位
                IF NOT EXISTS ( SELECT  1
                                FROM    dbo.OverDueLotSnBake WITH ( NOLOCK )
                                WHERE   LotSn = @ScanSN )
                BEGIN
					-- 插入初始记录，StartTime 设置为两年前（基础数据），EndTime 为 NULL（表示未烘烤）
                    INSERT  INTO dbo.OverDueLotSnBake ( OverDueLotSnBakeId, UserDefinBathId, LotSn, ProductId,
                                                        WorkCenterid, CreateDate, IsOSP, StartTime, EndTime  -- 明确设置为 NULL，表示没有烘烤完成记录
                                                        )
                    VALUES  ( SUBSTRING(CONVERT(CHAR(36), NEWID(), 0), 1, 12), @UserDefinBatchID, @ScanSN, @ProductId,
                              @WorkcenterId, GETDATE(), 0,  -- IsOSP = 0，表示未勾选 OSP
                              DATEADD(YEAR, -2, GETDATE()),  -- StartTime 设置为两年前（避免影响判断）
                              NULL  -- EndTime = NULL，表示这只是初始数据，不是烘烤记录
                              );
                END;

				-- 计算生产日期与当前日期的月份差
                IF ISNULL(@ProductionDateCode, '') <> ''
                BEGIN
                    SET @date = dbo.GetFirstdayOrEndday(CAST('20' + LEFT(@ProductionDateCode, 2) AS INT),
                                                        CAST(RIGHT(@ProductionDateCode, 2) AS INT));

					-- 计算月份差
                    SET @DiffMonth = DATEDIFF(MONTH, @date, @NowDate);

					-- 检查是否有烘烤记录
                    IF EXISTS ( SELECT  1
                                FROM    dbo.OverDueLotSnBake WITH ( NOLOCK )
                                WHERE   LotSn = @ScanSN AND EndTime IS NOT NULL -- 有烘烤完成记录
					)
                    BEGIN
                        SET @HasBakeRecord = 1;
                    END;

					-- 6~12 个月：提示烘烤（但如果有烘烤记录则放行）
                    IF @DiffMonth BETWEEN 6 AND 12
                    BEGIN
                        IF @HasBakeRecord = 0
                        BEGIN
                            SELECT  '' AS SLotNO, '' AS ScanSN;
                            SET @I_ReturnMessage = 'ServerMessage:该料号已超期，需要进行烘烤!';
                            RETURN -1;
                        END;
						-- 有烘烤记录，继续执行
                    END;

					-- 超过 12 个月：必须勾选 OSP
                    IF @DiffMonth > 12
                    BEGIN
						-- 再次确认是否有 OSP 记录（双重保险）
                        IF NOT EXISTS ( SELECT  1
                                        FROM    dbo.OverDueLotSnBake WITH ( NOLOCK )
                                        WHERE   LotSn = @ScanSN AND ISNULL(IsOSP, 0) = 1 )
                        BEGIN
                            SELECT  '' AS SLotNO, '' AS ScanSN;
                            SET @I_ReturnMessage = 'ServerMessage:该料号已超期12月以上且未勾选OSP，不允许上料!';
                            RETURN -1;
                        END;
                    END;
                END;

                SKIP_CHECK:
				-- OSP 已通过或检查通过，继续后续逻辑
            END;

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
                        INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, RemindType, SideType, LotId, LotSN,
                                                            SLotNO, ProductId, Workcenter_MachineId, Operator,
                                                            WorkcenterId, MachineModel, ResourceId, UserId, SMTMountId,
                                                            CreateDate, Remarks, QCCheckFlag, QCCheckUser, QCCheckDate )
                        VALUES  ( @MOId, @MachineNumber, 7, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO,
                                  @ProductId, @Workcenter_MachineId, @Operator, @WorkcenterId, @MachineModel,
                                  @I_ResourceId, @I_OrBitUserId, @SMTMountId, GETDATE(), @Remarks, 0, '', '' );

                        RETURN -1;		  
                    END;

                    IF EXISTS ( SELECT  1
                                FROM    dbo.OverDueLotSnBake
                                WHERE   LotSn = @MLotSN AND ISNULL(EndTime, '') = '' )
                    BEGIN
                        SELECT  '' AS SLOtNO, '' AS ScanSN;
                        SET @I_ReturnMessage = 'ServerMessage:烘烤未结束，不允许上料!';

                        SET @Remarks = @I_ReturnMessage;   		-- RemindType 	
                        INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, RemindType, SideType, LotId, LotSN,
                                                            SLotNO, ProductId, Workcenter_MachineId, Operator,
                                                            WorkcenterId, MachineModel, ResourceId, UserId, SMTMountId,
                                                            CreateDate, Remarks, QCCheckFlag, QCCheckUser, QCCheckDate )
                        VALUES  ( @MOId, @MachineNumber, 7, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO,
                                  @ProductId, @Workcenter_MachineId, @Operator, @WorkcenterId, @MachineModel,
                                  @I_ResourceId, @I_OrBitUserId, @SMTMountId, GETDATE(), @Remarks, 0, '', '' );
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

			 --yxy彭波要求取消改项功能拦截

                --IF DATEDIFF(HOUR, @EndTime, GETDATE()) > 24		
                --BEGIN
                --    SELECT  '' AS SLOtNO, '' AS ScanSN;
                --    SET @I_ReturnMessage = 'ServerMessage:该条码烘烤结束时间超过24小时，请二次烘烤!';

                --    SET @Remarks = @I_ReturnMessage;   		-- RemindType 	
                --    INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, RemindType, SideType, LotId, LotSN, SLotNO,
                --                                        ProductId, Workcenter_MachineId, Operator, WorkcenterId,
                --                                        MachineModel, ResourceId, UserId, SMTMountId, CreateDate,
                --                                        Remarks, QCCheckFlag, QCCheckUser, QCCheckDate )
                --    VALUES  ( @MOId, @MachineNumber, 7, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO,
                --              @ProductId, @Workcenter_MachineId, @Operator, @WorkcenterId, @MachineModel, @I_ResourceId,
                --              @I_OrBitUserId, @SMTMountId, GETDATE(), @Remarks, 0, '', '' );
                --    RETURN -1;	
                --END;

				 --yxy彭波要求取消改项功能拦截
            END;

			

	
			---- 上料前先同步一次工单信息 Add by Wang AL 2020.10.07
   --         EXEC @ReturnValue= [dbo].[Proc_CallWebServiceDoId]
   --             @I_ReturnMessage = @I_ReturnMessage OUTPUT ,
   --             @parameter = @MOName ,
   --             @methodName = 'UpDateMO';

		--检查工单明细表是否存在此物料

            DECLARE @KGProductName VARCHAR(30)= '';
            DECLARE @KGProductId CHAR(12)= '';

            DECLARE @KVProductName VARCHAR(30)= '';
            DECLARE @KVProductId CHAR(12)= '';

            SELECT  @KGProductName = prdname, @KVProductName = prdname
            FROM    dbo.Product (NOLOCK)
            WHERE   ProductId = @MProductId;
	
            SELECT  @KGProductId = ISNULL(ProductId, '')
            FROM    dbo.Product
            WHERE   prdname = 'KG' + @KGProductName;

            SELECT  @KVProductId = ISNULL(ProductId, '')
            FROM    dbo.Product
            WHERE   prdname = 'KV' + @KVProductName;
           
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
                            WHERE   a.LinkType = 2 AND b.LinkType = 2 AND a.LinkMOId = @MOId;
			    	
			    	
			    	--DELETE @MOList WHERE MOId = @Moid;
                END;			    	
            END; 

            IF NOT EXISTS ( SELECT TOP 1
                                    MOItemId
                            FROM    MOItem WITH ( NOLOCK )			-- Modify by Wang AL 2020.04.24 以前是按BOM数量来卡， 已经添加按工单用量数来卡， 目前是工单用量和BOM用量都有才能扫描。
                            WHERE   MOId IN ( SELECT DISTINCT
                                                        MOId
                                              FROM      @MOList ) -- MODIFY BY LZH 2023.07.05 增加可以扫描关联工单的物料
                                    AND ProductId IN ( @MProductId, @KGProductId, @KVProductId ) --ADD BY 1001570 增加KG的料号，2021-04-06
                                    AND ISNULL(ItemQtyRequired, 0) > 0 AND ISNULL(BOMQtyRequired, 0) > 0 )
            BEGIN
		  
                DECLARE @serviceMsg NVARCHAR(MAX);
                EXEC [dbo].[Proc_CallWebServiceDoId]
                    @I_ReturnMessage = @serviceMsg OUTPUT ,
                    @parameter = @MOName ,
                    @methodName = N'UpDateMO';	
            END;

           
            IF NOT EXISTS ( SELECT TOP 1
                                    MOItemId
                            FROM    MOItem WITH ( NOLOCK )			-- Modify by Wang AL 2020.04.24 以前是按BOM数量来卡， 已经添加按工单用量数来卡， 目前是工单用量和BOM用量都有才能扫描。
                            WHERE   MOId IN ( SELECT DISTINCT
                                                        MOId
                                              FROM      @MOList ) -- MODIFY BY LZH 2023.07.05 增加可以扫描关联工单的物料
                                    AND ProductId IN ( @MProductId, @KGProductId, @KVProductId ) --ADD BY 1001570 增加KG的料号，2021-04-06
                                    AND ISNULL(ItemQtyRequired, 0) > 0 AND ISNULL(BOMQtyRequired, 0) > 0 )
            BEGIN
		    --if not exists(select top 1 oldproductid from backupdb.dbo.Productrootref where oldproductid = @MProductId or newproductid = @MProductId)
			--begin
                SELECT  '' AS SLOtNO, '' AS ScanSN;
                SET @I_ReturnMessage = 'ServerMessage:工单 [' + @MOName + '] 【错料】!' + @MProductId + '/' + @KGProductId;
                RETURN -1;
			--end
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
                SET @I_ReturnMessage = 'ServerMessage:产品 [' + @ProductName + '] 面别 [' + @Side + '] 机台 [' + @MachineNumber + '] 不存在该站位 [' + @SLotNO + ']，请检查!' + @SMTMountId;
                RETURN -1;
            END;
		
		-- 免检物料预警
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

		--如果料站表物料不等于物料批号物料
            IF ISNULL(@SProductId, '') <> ISNULL(@MProductId, '')
            BEGIN
                SET @IsReplace = 0;

			--检查是否替代物料
			--if exists(select top 1 moitemid from MOItem with(nolock) where MOId=@MOId and ProductId=@SProductId and ISNULL(ReplaceGroup,'')<>'')
			--begin	
                SELECT  @ReplaceGroup = ISNULL(ReplaceGroup, '')
                FROM    MOItem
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
                    SET @I_ReturnMessage = 'ServerMessage:机台 [' + @MachineNumber + '] 站位 [' + @SLotNO + '] 【错料】 [' + @MProductName + '] !' + @MProductId + '/' + ISNULL(@SProductId,
                                                                                                        '') + @Enter;

                    SET @Remarks = @I_ReturnMessage;   		-- RemindType 	
                    INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, RemindType, SideType, LotId, LotSN, SLotNO,
                                                        ProductId, Workcenter_MachineId, Operator, WorkcenterId,
                                                        MachineModel, ResourceId, UserId, SMTMountId, CreateDate,
                                                        Remarks, QCCheckFlag, QCCheckUser, QCCheckDate )
                    VALUES  ( @MOId, @MachineNumber, 9, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO,
                              @ProductId, @Workcenter_MachineId, @Operator, @WorkcenterId, @MachineModel, @I_ResourceId,
                              @I_OrBitUserId, @SMTMountId, GETDATE(), @Remarks, 0, '', '' );
                    RETURN -1;
                END;
            END;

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
                FROM    MO
                WHERE   MOId = @TempMOId;

                SELECT  '' AS SLOtNO, '' AS ScanSN;
                SET @I_ReturnMessage = 'ServerMessage:物料批号 [ ' + @ScanSN + ' ] 已在工单 [ ' + @TempMOName + ' ] 机台 [' + @TempMachineNumber + '] 站位 [' + @TempSLotNO + '] 上，请检查!' + @Enter;

                SET @Remarks = @I_ReturnMessage;   		-- RemindType 	
                INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, RemindType, SideType, LotId, LotSN, SLotNO,
                                                    ProductId, Workcenter_MachineId, Operator, WorkcenterId,
                                                    MachineModel, ResourceId, UserId, SMTMountId, CreateDate, Remarks,
                                                    QCCheckFlag, QCCheckUser, QCCheckDate )
                VALUES  ( @MOId, @MachineNumber, 10, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO,
                          @ProductId, @Workcenter_MachineId, @Operator, @WorkcenterId, @MachineModel, @I_ResourceId,
                          @I_OrBitUserId, @SMTMountId, GETDATE(), @Remarks, 0, '', '' );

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
                        FROM    Specification
                        WHERE   SpecificationId = @LotSpecificationId AND IsAssemblyStep = 1 )
            BEGIN
			--检查上料数量是否多于两盘
                IF ISNULL(@LotOnSMTCN, 0) >= 2
                BEGIN	
                    SELECT  '' AS SLOtNO, '' AS ScanSN;
                    SET @I_ReturnMessage = 'ServerMessage:机台 [' + @MachineNumber + '] 站位 [' + @SLotNO + '] 不允许同时上料多于两盘，请检查!' + @Enter;

                    SET @Remarks = @I_ReturnMessage;   		-- RemindType 	
                    INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, RemindType, SideType, LotId, LotSN, SLotNO,
                                                        ProductId, Workcenter_MachineId, Operator, WorkcenterId,
                                                        MachineModel, ResourceId, UserId, SMTMountId, CreateDate,
                                                        Remarks, QCCheckFlag, QCCheckUser, QCCheckDate )
                    VALUES  ( @MOId, @MachineNumber, 11, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO,
                              @ProductId, @Workcenter_MachineId, @Operator, @WorkcenterId, @MachineModel, @I_ResourceId,
                              @I_OrBitUserId, @SMTMountId, GETDATE(), @Remarks, 0, '', '' );
                    RETURN -1;			
                END;
            END;
		
		--检查是否线外备料，是，则把物料条码对应的飞达编号写入 MOFeederRecord 表
            IF EXISTS ( SELECT TOP 1
                                MOId
                        FROM    MOFeederStock
                        WHERE   MOId = @MOId AND LotSN = @MLotSN )
            BEGIN
                SET @FeederNumber = '';
                SELECT  @FeederNumber = FeederNumber
                FROM    MOFeederStock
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
                                    BeginQty, IsReplace, Side, MachineNumber, SLotNO, BaseQty, FeederNumber,
                                    WorkcenterId, ResourceId, Operator, UserId )
            VALUES  ( @LotOnSMTId, @MOId, @MOItemTaskId, @ProductId, @MLotId, @MLotSN, @MProductId, @SProductId,
                      @MLotQty, @IsReplace, @Side, @MachineNumber, @SLotNO, @BaseQty, @FeederNumber, @WorkcenterId,
                      @I_ResourceId, @Operator, @I_OrBitUserId );
		---update for billy  2017.06.25 记录飞达的使用次数
            IF ISNULL(@FeederNumber, '') <> ''
            BEGIN
			--取飞达的已使用次数 
                SELECT  @CanuseNumber = ISNULL(CanuseNumber, 0)
                FROM    ToolManage
                WHERE   ToolTypeId = 'URC1000000OA' AND ToolNumber = @FeederNumber; 
                SET @CanuseNumber = @CanuseNumber + @MLotQty;

			--更新飞达使用数量
                UPDATE  ToolManage
                SET     CanuseNumber = @CanuseNumber, ModifyDate = GETDATE()
                WHERE   ToolTypeId = 'URC1000000OA' AND ToolNumber = @FeederNumber; 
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
            UPDATE  dbo.WW_RMInventory
            SET     IsIssueToPickingList = 1
            WHERE   LotSN = @MLotSN AND IsIssueToPickingList = 0;

            SET @Remarks = '上料成功';   		-- RemindType 	0 上料成功
            INSERT  INTO dbo.MOLotOnRecordLog ( MOId, MachineNumber, RemindType, SideType, LotId, LotSN, SLotNO,
                                                ProductId, Workcenter_MachineId, Operator, WorkcenterId, MachineModel,
                                                ResourceId, UserId, SMTMountId, CreateDate, Remarks, QCCheckFlag,
                                                QCCheckUser, QCCheckDate )
            VALUES  ( @MOId, @MachineNumber, 0, @Side, ISNULL(@MLotId, ''), ISNULL(@MLotSN, ''), @SLotNO, @ProductId,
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
		
            --SET @NGuid = '';
            --SET @NGuid = NEWID();
            --INSERT  INTO WorkCenterCellOn ( NGuid, FactoryId, DivisionId, WorkcneterId, CellId, ProductId, IsOn,
            --                                IsMobile )
            --VALUES  ( @NGuid, @UFactoryId, @UDivisionId, @WorkcenterId, @MobileCellId, @MProductId, 0, 1 );

			--IF @WorkcenterId='WKC10000009C'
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
		--end
           
--add by LZH 2023.08.30 增加替代料检查和物料超量使用检查
            DECLARE @ReplaceGroupProductName VARCHAR(MAX);
            DECLARE @ReplaceGroupName NVARCHAR(50);
            DECLARE @ItemRequiredQty DECIMAL(18, 4);
            DECLARE @UsedQty DECIMAL(18, 4);
           
            /*INSERT INTO @ReplaceGroupProduct(ProductId, ProductName)
            SELECT a.ProductId, b.ProductName
            FROM dbo.MOItem a
            INNER JOIN dbo.ProductRoot b ON a.ProductId = b.DefaultProductId
            WHERE a.MOId = @MOId AND a.ReplaceGroup = (
	            SELECT c.ReplaceGroup
	            FROM dbo.MOItem c
	            WHERE c.MOId = @MOId AND c.ProductId = @Oldproductid
            )
            AND ISNULL(a.ReplaceGroup, '') <> ''
            AND a.ItemQtyRequired > 0;
           
            IF (SELECT COUNT(1) FROM @ReplaceGroupProduct) > 1
            BEGIN
            	SELECT @ReplaceGroupProductName = STUFF(
					(SELECT '/' + ProductName
					 FROM @ReplaceGroupProduct
					 ORDER BY ProductName
					 FOR XML PATH('')), 1, 1, '')
            END
            ELSE 
            BEGIN
            	SET @ReplaceGroupProductName = @OldPrdname;
            END*/
            
            SELECT  @ItemRequiredQty = ISNULL(ItemQtyRequired, 0), @ReplaceGroupName = ReplaceGroup
            FROM    dbo.MOItem
            WHERE   MOId = @MOId AND ProductId = @MProductId;
            
            SELECT  @UsedQty = ISNULL(SUM(UsedQty), 0)
            FROM    dbo.LotOnSMT
            WHERE   MOId = @MOId AND LotProductId = @MProductId;
            
            IF @UsedQty >= @ItemRequiredQty AND ISNULL(@ReplaceGroupName, '') <> ''
                SET @I_ReturnMessage = 'ServerMessage:警告！该物料使用数量已超过工单需求，请及时更换物料！,';
           
            UPDATE  WW_RMInventory
            SET     IsIssueToPickingList = 1, CellId = '', CellName = '', StorageUser = StorageUser + '->SmtUpline'
            WHERE   FactoryId = @UFactoryId AND LotSN = @MLotSN;

            UPDATE  dbo.MaterialIssuanceItemLot
            SET     IsUpline = 1
            WHERE   LotSN = @MLotSN AND IsUpline = 0;

            SELECT  '' AS SLotNO, '' AS ScanSN;
            SET @I_ReturnMessage = 'ServerMessage:机台 [' + @MachineNumber + '] 站位 [' + @SLotNO + '] 上料成功!' + @I_ReturnMessage + @Enter;
			
            RETURN 0;
        END;

    END TRY
    BEGIN CATCH

        INSERT  INTO SysErrorInfo ( SysObject, ErrorLine, SqlErrorInfo, CreateUser, CreateDate, Plugin )
        VALUES  ( ERROR_PROCEDURE(),        -- SysObject - nvarchar(50)
                  ERROR_LINE(),        -- ErrorLine - int
                  ERROR_MESSAGE(),       -- SqlErrorInfo - nvarchar(max)
                  @I_OrBitUserName,        -- CreateUser - nvarchar(50)
                  GETDATE(), -- CreateDate - datetime
                  @I_PlugInCommand           -- Plugin - char(5)
                  );

        SET @I_ReturnMessage = 'ServerMessage:' + CAST(ERROR_LINE() AS NVARCHAR(10)) + ',' + ERROR_MESSAGE();
        RETURN -1;
    END CATCH;
    RETURN 0;
END;



