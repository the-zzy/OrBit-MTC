
-- =============================================
-- Author:		<OrBit Andraw>
-- Create Date: <2016.12.03>
-- Description: 客验判定 合格或不合格以及是否免检
-- =============================================
CREATE PROCEDURE [dbo].[Txn_CustomerInspectionAffirmDoMethod]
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
    @PersonNumber NVARCHAR(50) = ''   --员工号
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

 --SET @I_ReturnMessage = 'ServerMessage:暂时取消!';
 --           RETURN -1;

	--基本信息
    DECLARE @return_value INT= -1;
    DECLARE @MESTxnObjectName NVARCHAR(50)= 'Customer Inspection';
    DECLARE @TxnCode NVARCHAR(50)= 'DC';
    DECLARE @LotId CHAR(12)= '';
    DECLARE @LotSN NVARCHAR(50)= '';
    DECLARE @PalletSN NVARCHAR(50)= '';
    DECLARE @LotStatus CHAR(1)= '';
    DECLARE @ProductId CHAR(12)= '';
    DECLARE @MOId CHAR(12)= '';
    DECLARE @WorkflowId CHAR(12)= '';
    DECLARE @SpecificationId CHAR(12)= '';
    DECLARE @WorkflowStepId CHAR(12)= '';
    DECLARE @WorkcenterId CHAR(12)= '';   --线别
    DECLARE @MESSpecificationId CHAR(12);
	DECLARE @UserName VARCHAR(20) = '';

    DECLARE @JudgementQty INT= 0;        --判定数量
    DECLARE @NowDate NVARCHAR(50)= CONVERT(VARCHAR, GETDATE(), 23);
    DECLARE @LotQty INT= 0;
    DECLARE @StartTime DATETIME= GETDATE();
    DECLARE @EndTime DATETIME = NULL;

	--检查元对象方法用户授权
    EXEC @return_value= [dbo].[MetadataPermissionCheckDoMethod]
        @I_ReturnMessage = @I_ReturnMessage OUTPUT ,
        @I_OrBitUserId = @I_OrBitUserId ,
        @I_OrBitUserName = @I_OrBitUserName ,
        @I_Sender = @I_Sender;

    IF @return_value = -1
    BEGIN
        SET @I_ReturnMessage = @I_ReturnMessage;
        RETURN -1;
    END;

	--锁住存储过程
    DECLARE @SystemMethodLockId CHAR(12)= '';
    DECLARE @OrderName NVARCHAR(50)= '';
    DECLARE @CustomerInspectionItemId CHAR(12)= '';
    DECLARE @CustomerInspectionId VARCHAR(20)= '';
    DECLARE @i INT= 0;

    SET @MESSpecificationId = '';

    DECLARE @TempPallet TABLE
        (
          PalletSN NVARCHAR(50) ,
          CustomerInspectionId VARCHAR(20) ,
          CustomerInspectionItemId CHAR(12)
        );

	--数据链
    DECLARE @DataChainId CHAR(12)= '' ,
        @DataChainCustomerInspectionId CHAR(12)= '';

	--判定、抽检记录
    DECLARE @JudgementResult CHAR(1)= '' ,
        @JudgementDate DATETIME= NULL ,
        @JudgementOperator NVARCHAR(50)= '' ,
        @IsSampling BIT= 0 ,
        @SamplingResult CHAR(1)= '' ,
        @SamplingDate DATETIME= NULL ,
        @SamplingOperator NVARCHAR(50)= '' ,
        @DefectCodeName NVARCHAR(50)= '' ,
        @DefectDescription NVARCHAR(50)= ''; 

	--撤销确认
    IF ISNULL(@I_Sender, '') = 'AffirmRepeal'
    BEGIN
        IF ISNULL(@I_PKid, '') = ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:请选择要撤销的行!';
            RETURN -1;
        END;

        IF NOT EXISTS ( SELECT  1  FROM    CustomerInspectionItem WITH(NOLOCK)   WHERE   CustomerInspectionItemId = @I_PKid AND JudgementResult <> '0' AND IsCancel = 0 )
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:此栈板未确认，不需要撤销!';
            RETURN -1;
        END;

		--更新可发货数
        UPDATE  CustomerInspectionItem
        SET     JudgementResult = '0', JudgementDate = NULL, JudgementOperator = ''
        WHERE   CustomerInspectionItemId = @I_PKid;

        SET @I_ReturnMessage = 'ServerMessage:栈板撤销成功.';
        RETURN 0;
    END;
	
	--判断为空
    IF ISNULL(@PersonNumber, '') = ''
    BEGIN
        SET @I_ExceptionFieldName = 'PersonNumber';
        SET @I_ReturnMessage = 'ServerMessage:请输入工号!';
        RETURN -1;
    END;

	--判断为空
    IF NOT EXISTS ( SELECT  1
                    FROM    PersonInfo WITH(NOLOCK)
                    WHERE   PersonNumber = @PersonNumber AND IsActivity = 1 )
    BEGIN
        SET @I_ExceptionFieldName = 'PersonNumber';
        SET @I_ReturnMessage = 'ServerMessage:员工工号 [' + @PersonNumber + '] 无效，请检查!';
        RETURN -1;
    END;

	--判断是否选择√ 同时是否有待判定
    IF NOT EXISTS ( SELECT  1
                    FROM    CustomerInspectionItem WITH(NOLOCK)
                    WHERE   CustomerInspectionItem.CustomerInspectionId = @I_ParentPKId AND CustomerInspectionItem.IsSelect = 1 AND ISNULL(CustomerInspectionItem.JudgementResult,
                                                                                                        '') = '0' AND CustomerInspectionItem.IsCancel = 0 )
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:当前没有可确认记录，请检查!';
        RETURN -1;
    END;

    INSERT  INTO @TempPallet ( PalletSN, CustomerInspectionId, CustomerInspectionItemId )
            SELECT  PalletSN, CustomerInspectionId, CustomerInspectionItemId
            FROM    CustomerInspectionItem WITH(NOLOCK)
            WHERE   CustomerInspectionId = @I_ParentPKId AND IsCancel = 0 AND IsSelect = 1 AND JudgementResult = '0';

	--确认不合格
    IF ISNULL(@I_Sender, '') = 'AffirmNG'
    BEGIN
        SET @i = 0;

        DECLARE cursor1 CURSOR
        FOR
        SELECT  CustomerInspectionItemId, CustomerInspectionId
        FROM    @TempPallet;
        OPEN cursor1; 
        FETCH NEXT FROM cursor1  
		INTO @CustomerInspectionItemId, @CustomerInspectionId;
        WHILE @@FETCH_STATUS = 0
        BEGIN 
            SET @i = @i + 1;

			--更新可发货数
            UPDATE  CustomerInspectionItem
            SET     JudgementResult = '2', JudgementDate = GETDATE(), IsSelect = 0, JudgementOperator = @PersonNumber
            WHERE   CustomerInspectionItemId = @CustomerInspectionItemId;

            UPDATE  dbo.CustomerInspection
            SET     AffirmResult = '2'
            WHERE   CustomerInspectionId = @CustomerInspectionId;

            FETCH NEXT FROM cursor1 
			INTO @CustomerInspectionItemId, @CustomerInspectionId;  
        END;
        CLOSE cursor1; 
        DEALLOCATE cursor1; 

        SET @I_ReturnMessage = 'ServerMessage:客验不合格，栈板数 [' + CAST(@i AS VARCHAR) + '].';
        RETURN 0;
    END;

	--确认合格
    IF ISNULL(@I_Sender, '') = 'AffirmOK'
    BEGIN	
		--获取客验规程ID
        SELECT  @MESSpecificationId = TB.SpecificationId
        FROM    MESTxnObject TA WITH(NOLOCK)
        INNER JOIN MESTxnObjectSpecification TB WITH(NOLOCK) ON TA.MESTxnObjectId = TB.MESTxnObjectId
        WHERE   TA.MESTxnObjectName = 'Customer Inspection';

		--确认判定表（ok 之后的批号）
        DECLARE @T TABLE ( LotId CHAR(12) NULL );

        INSERT  INTO @T ( LotId )
                SELECT  CustomerInspectionItemLot.LotId
                FROM    CustomerInspectionItemLot
                INNER JOIN CustomerInspectionItem ON CustomerInspectionItem.CustomerInspectionItemId = CustomerInspectionItemLot.CustomerInspectionItemId AND CustomerInspectionItem.CustomerInspectionId = @I_ParentPKId AND CustomerInspectionItem.IsSelect = 1 AND ISNULL(CustomerInspectionItem.JudgementResult,
                                                                                                        '') = '0' AND CustomerInspectionItem.IsCancel = 0
                WHERE   ISNULL(CustomerInspectionItemLot.SamplingResult, '0') <> '2';

		--检查事务是否被锁定
        SELECT  @OrderName = OrderName
        FROM    PredictInStorage WITH(NOLOCK)
        WHERE   PredictInStorageId = @I_ParentPKId;

        IF EXISTS ( SELECT  1
                    FROM    SystemMethodLock
                    WHERE   MethodName = @I_Sender AND FlagName = @OrderName )
        BEGIN

			SELECT @UserName = b.UserName FROM SystemMethodLock a
			LEFT JOIN dbo.SysUser b ON a.UserId = b.UserId
            WHERE   MethodName = @I_Sender AND FlagName = @OrderName

            SET @I_ReturnMessage = 'ServerMessage:此操作用户['+@UserName+']正在执行中，已被锁定，不允许重复操作!';
            RETURN -1;
        END;

		--创建方法事务锁记录
        EXEC SysGetObjectPKId
            '' ,
            'SystemMethodLock' ,
            @SystemMethodLockId OUTPUT;
        INSERT  INTO SystemMethodLock ( SystemMethodLockId, MethodName, FlagName, IsLock, LockDate, UserId, ResourceId )
        VALUES  ( @SystemMethodLockId, @I_Sender, @OrderName, 1, GETDATE(), @I_OrBitUserId, @I_ResourceId );

		--产生数据链、传送节点
        DECLARE cursor2 CURSOR
        FOR
        SELECT  LotId
        FROM    @T;
        OPEN cursor2; 
        FETCH NEXT FROM cursor2 INTO @LotId; 
        WHILE @@FETCH_STATUS = 0
        BEGIN 
			--获取 Lot 信息
            SELECT  @LotSN = LotSN, @MOId = MOId, @LotQty = Qty, @LotStatus = LotStatus,
                    @SpecificationId = SpecificationId
            FROM    Lot
            WHERE   LotId = @LotId;

            IF ISNULL(@MESSpecificationId, '') = ISNULL(@SpecificationId, '')
            BEGIN
				--传送 LotSN				
                EXEC [dbo].[TxnBase_LotMove]
                    @I_ReturnMessage = @I_ReturnMessage OUTPUT ,
                    @I_PlugInCommand = @I_PlugInCommand ,
                    @I_OrBitUserId = @I_OrBitUserId ,
                    @I_ResourceId = @I_ResourceId ,
                    @LotSN = @LotSN; 
            END;

            FETCH NEXT FROM cursor2 INTO @LotId;     
        END;
        CLOSE cursor2; 
        DEALLOCATE cursor2; 

		--跟新判定状态
        UPDATE  CustomerInspectionItem
        SET     JudgementResult = '1', JudgementOperator = @PersonNumber, JudgementDate = GETDATE(), IsSelect = 0
        WHERE   CustomerInspectionId = @I_ParentPKId AND IsSelect = 1 AND ISNULL(JudgementResult, '') = '0' AND IsCancel = 0;

		--获取OK判定数量
        SELECT  @JudgementQty = ISNULL(COUNT(DISTINCT LotId), 0)
        FROM    @T;

		--更新可发货数
        UPDATE  CustomerInspection
        SET     AllowDeliveringQty = AllowDeliveringQty + @JudgementQty, DetectedQty = DetectedQty - @JudgementQty;

		--删除方法事务锁记录
        DELETE  SystemMethodLock
        WHERE   SystemMethodLockId = @SystemMethodLockId;

        SET @EndTime = GETDATE();

        SET @I_ReturnMessage = 'ServerMessage:客验确认成功! 本次确认数量：【' + CAST(@JudgementQty AS VARCHAR) + '】. 耗时 ' + CAST(DATEDIFF(SECOND,
                                                                                                        @StartTime,
                                                                                                        @EndTime) AS VARCHAR) + ' 秒.';

        RETURN 0;

    END;

	--确认是否免检
    IF ISNULL(@I_Sender, '') = 'Nocheck'
    BEGIN	
		--获取客验规程ID
        SELECT  @MESSpecificationId = TB.SpecificationId
        FROM    MESTxnObject TA WITH(NOLOCK)
        INNER JOIN MESTxnObjectSpecification TB WITH(NOLOCK) ON TA.MESTxnObjectId = TB.MESTxnObjectId
        WHERE   TA.MESTxnObjectName = 'Customer Inspection';

		--确认判定表（免检之后的批号）
        DECLARE @TM TABLE ( LotId CHAR(12) NULL );

        INSERT  INTO @TM ( LotId )
                SELECT  CustomerInspectionItemLot.LotId
                FROM    CustomerInspectionItemLot
                INNER JOIN CustomerInspectionItem ON CustomerInspectionItem.CustomerInspectionItemId = CustomerInspectionItemLot.CustomerInspectionItemId AND CustomerInspectionItem.CustomerInspectionId = @I_ParentPKId AND CustomerInspectionItem.IsSelect = 1 AND ISNULL(CustomerInspectionItem.JudgementResult,
                                                                                                        '') = '0' AND CustomerInspectionItem.IsCancel = 0
                WHERE   ISNULL(CustomerInspectionItemLot.SamplingResult, '0') <> '2';

		--检查事务是否被锁定
        SELECT  @OrderName = OrderName
        FROM    PredictInStorage WITH(NOLOCK)
        WHERE   PredictInStorageId = @I_ParentPKId;

        IF EXISTS ( SELECT  1
                    FROM    SystemMethodLock
                    WHERE   MethodName = @I_Sender AND FlagName = @OrderName )
        BEGIN
			
			SELECT @UserName = b.UserName FROM SystemMethodLock a
			LEFT JOIN dbo.SysUser b ON a.UserId = b.UserId
            WHERE   MethodName = @I_Sender AND FlagName = @OrderName

            SET @I_ReturnMessage = 'ServerMessage:此操作用户['+@UserName+']正在执行中，已被锁定，不允许重复操作!';
            RETURN -1;
        END;

		--创建方法事务锁记录
        EXEC SysGetObjectPKId
            '' ,
            'SystemMethodLock' ,
            @SystemMethodLockId OUTPUT;
        INSERT  INTO SystemMethodLock ( SystemMethodLockId, MethodName, FlagName, IsLock, LockDate, UserId, ResourceId )
        VALUES  ( @SystemMethodLockId, @I_Sender, @OrderName, 1, GETDATE(), @I_OrBitUserId, @I_ResourceId );

		--产生数据链、传送节点
        DECLARE cursor2 CURSOR
        FOR
        SELECT  LotId
        FROM    @TM;
        OPEN cursor2; 
        FETCH NEXT FROM cursor2 INTO @LotId; 
        WHILE @@FETCH_STATUS = 0
        BEGIN 
			--获取 Lot 信息
            SELECT  @LotSN = LotSN, @MOId = MOId, @LotQty = Qty, @LotStatus = LotStatus,
                    @SpecificationId = SpecificationId
            FROM    Lot
            WHERE   LotId = @LotId;

            IF ISNULL(@MESSpecificationId, '') = ISNULL(@SpecificationId, '')
            BEGIN
				--传送 LotSN				
                EXEC [dbo].[TxnBase_LotMove]
                    @I_ReturnMessage = @I_ReturnMessage OUTPUT ,
                    @I_PlugInCommand = @I_PlugInCommand ,
                    @I_OrBitUserId = @I_OrBitUserId ,
                    @I_ResourceId = @I_ResourceId ,
                    @LotSN = @LotSN; 
            END;

            FETCH NEXT FROM cursor2 INTO @LotId; 
        END;
        CLOSE cursor2; 
        DEALLOCATE cursor2; 

		--跟新判定状态
        UPDATE  CustomerInspectionItem
        SET     JudgementResult = '1', JudgementOperator = @PersonNumber, JudgementDate = GETDATE(), IsSelect = 0
        WHERE   CustomerInspectionId = @I_ParentPKId AND IsSelect = 1 AND ISNULL(JudgementResult, '') = '0' AND IsCancel = 0;

		--获取OK判定数量
        SELECT  @JudgementQty = ISNULL(COUNT(DISTINCT LotId), 0)
        FROM    @TM;

		--更新可发货数
        UPDATE  CustomerInspection
        SET     AllowDeliveringQty = AllowDeliveringQty + @JudgementQty, DetectedQty = DetectedQty - @JudgementQty;

		--删除方法事务锁记录
        DELETE  SystemMethodLock
        WHERE   SystemMethodLockId = @SystemMethodLockId;

        SET @EndTime = GETDATE();

        SET @I_ReturnMessage = 'ServerMessage:此订单号产品为免检产品! 本次免检数量：【' + CAST(@JudgementQty AS VARCHAR) + '】. 耗时 ' + CAST(DATEDIFF(SECOND,
                                                                                                        @StartTime,
                                                                                                        @EndTime) AS VARCHAR) + ' 秒.';

        RETURN 0;

    END;

END;




