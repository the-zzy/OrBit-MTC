
-- =============================================
-- Author:		<Orbit andraw>
-- Create date: <2016.08.12>
-- Description:	为OrderFieldSetting创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[OrderFieldSettingTVSaveData]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_IsNewRow BIT = 0 OUTPUT ,				--向客户端报告是否是新行
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT , --向客户端报告引起冲突的字段
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKId CHAR(12) = '' ,				--主键
    @I_SourcePKId CHAR(12) = '' ,			--执行拷贝时传入的源主键  
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(100) = '' ,		--插件参数
--以上变量为服务固定接口参数，必须在每一个Save过程中实现。

--以下参与必须与该元对象数据在MetadataField表中提供的字段一一对应。

--警告:	以下变量请一定要赋以默认值，否则前台程序会报错
--提示：元数据在MetadataField表中提供的所有字段必须全部包含在Save过程中
--      否则会导致因在更新时为参数不找到出前台程序报错。>
--提示：以下是用户变量定义段，如有用户变量定义段，请将上面@I_Parameter nvarchar(100)=''后面加上,号！
    @OrderName NVARCHAR(50) = '' ,
    @SOName NVARCHAR(50) = '' ,
    @MOId CHAR(12) = '' ,
    @MOName NVARCHAR(50) = '' ,
    @HwVersion NVARCHAR(30) = '' ,
    @SwVersion NVARCHAR(30) = '' ,
    @Destination NVARCHAR(50) = '' ,
    @FactoryModel NVARCHAR(50) = '' ,
    @Coreband NVARCHAR(50) = '' ,
    @Quantity DECIMAL(18, 2) = 0 ,
    @IsLock BIT = 0 ,
    @IsClose BIT = 0 ,
    @CreateUserName NVARCHAR(50) = '' ,
    @ModifyDate DATETIME = NULL ,
    @CreateDate DATETIME = NULL ,
    @ModelSettingId CHAR(12) = '' ,
    @ModelName NVARCHAR(50) = '' ,
    @PackContinuous BIT = 0 ,
    @PalletContinuous BIT = 0 ,
    @Customer NVARCHAR(50) = '' ,
    @BoxLotQty INT = 0 ,
    @BatchNumber NVARCHAR(50) = '' ,
    @RepeatPrintControl BIT = 1 ,
    @FGWeightMax DECIMAL(18, 2) = 0 ,
    @FGWeightMin DECIMAL(18, 2) = 0 ,
    @BoxCounter INT = 0 ,
    @PalletCounter INT = 0 ,
    @ProductId CHAR(12) = '' ,
    @ProductName NVARCHAR(50) = '' ,
    @IsHdden BIT = 0 ,
    @WorkflowId CHAR(12) = '' ,
    @WorkflowName NVARCHAR(50) = '' ,
    @CustomerModel NVARCHAR(50) = '' ,
    @TagIdName NVARCHAR(50) = '' ,
    @EMCC NVARCHAR(50) = '' ,
    @Trademark NVARCHAR(50) = '' ,    --客户商标
    @device_idName NVARCHAR(50) ,
    @HTCPONE NVARCHAR(50) = '' ,
    @HTCPTWO NVARCHAR(50) = '',
	@DDR NVARCHAR(50) = '',
	@IsTrial BIT = 0,
	@Country NVARCHAR(20)='',
	@ROKUP NVARCHAR(50)='',
	@IsLOGOTEST BIT = 0,
	@IsAUTOTEST BIT = 0,
	@IsHIGHVOL BIT = 0,
	@IsWHITEBALANCE BIT = 0,
	@GZBUnBind VARCHAR(10) = '',
	@IsFACTORYRESET BIT = 0,
	@NewProductStatus CHAR(20)=0

    --@HTCPONE NVARCHAR(50) = '' ,
    --@HTCPTWO NVARCHAR(50) = ''

--用户变量结束
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行SaveData,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解SaveData过程如何编写，请参考我们提供的示例_SampleProjectSaveData

    DECLARE @ModifyObject NVARCHAR(50);
    DECLARE @ModifyType NVARCHAR(20);
    DECLARE @return_value INT;
    DECLARE @S_ReturnMessage NVARCHAR(100);
    DECLARE @PProductName NVARCHAR(100)= '';

	--采集项和规则字段
    DECLARE @Product_CollectSettingId CHAR(12) ,
        @Order_CollectSettingId CHAR(12) ,
        @Order_CollectSettingCheckId CHAR(12) ,
        @CollectItemId CHAR(12) ,
        @SpecificationId CHAR(12) ,
        @ItemProductId CHAR(12) ,
        @Sequence INT ,
        @CollectGroup NVARCHAR(50) ,
        @OrderIsSole BIT ,
        @IsEqual BIT ,
        @IsEqualStep BIT ,
        @PairField NVARCHAR(50) ,
        @CollectItemPrefix NVARCHAR(50) ,
        @CollectItemLength NVARCHAR(50) ,
        @ContainsChar NVARCHAR(50) ,
        @StartValue NVARCHAR(50) ,
        @AbortValue NVARCHAR(50);

    DECLARE @FieldsValueOld NVARCHAR(MAX);
    DECLARE @FieldsValueNew NVARCHAR(MAX);
    DECLARE @FieldsChanged NVARCHAR(MAX);

    SET @I_ReturnMessage = '';
    SET @I_IsNewRow = 0;
    SET @I_ExceptionFieldName = '';
    SET @ModifyObject = 'OrderFieldSetting';   --这里必须要是当前操作的表名
    SET @ModifyType = '';

	

    DECLARE @InterfaceAutoExecId CHAR(12);

    SET @InterfaceAutoExecId = '';

	--IF @ModelName = 'ROKU'
	--	SET @IsFACTORYRESET = 1

	----使用正则表达式判断字段
 --   DECLARE @ItemNameCheck VARCHAR(50);
 --   IF ISNULL(@HTCPONE, '') <> ''
 --   BEGIN
 --       SELECT  @ItemNameCheck = dbo.RegexMatch(@HTCPONE,'^[+]{0,1}(\d+)$', 0);   
 --       IF @ItemNameCheck<> '1'
 --       BEGIN 
 --           SET @I_ReturnMessage = 'ServerMessage:HTCP1.4参数规则不匹配，请重新输入!';
 --           RETURN -1;
 --       END;
 --   END;
 --   IF ISNULL(@HTCPTWO, '') <> ''
 --   BEGIN
 --       SELECT  @ItemNameCheck = dbo.RegexMatch(@HTCPTWO, '^[+]{0,1}(\d+)$', 0);   
 --       IF @ItemNameCheck <>'1'
 --       BEGIN 
 --           SET @I_ReturnMessage = 'ServerMessage:HTCP2.2参数规则不匹配，请重新输入!';
 --           RETURN -1;
 --       END;
 --   END;

	--没有申请到主键就退出
    IF LTRIM(@I_PKId) = ''
    BEGIN
        SET @I_ReturnMessage = 'No PKId applied';
        RETURN -1;
    END;


	IF @NewProductStatus='正常大货'
	BEGIN
	SET @NewProductStatus='0'
	END

	IF @NewProductStatus='新品首次量产转产'
	BEGIN
	SET @NewProductStatus='1'
	END

	IF @NewProductStatus='新品首次试产转产'
    BEGIN
    SET @NewProductStatus='2'
	end


    IF @I_OrBitUserName = '1000339'
    BEGIN
        UPDATE  dbo.OrderFieldSetting
        SET     NewProductStatus = @NewProductStatus
        WHERE   OrderFieldSettingId = @I_PKId;

		--SET @I_ReturnMessage = '11111';
        RETURN 0;;
    END;

    IF ISNULL(@SOName, '') = ''
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:请输入销售订单号!';
        SET @I_ExceptionFieldName = 'SOName';
        RETURN -1;
    END;
	
    IF NOT EXISTS ( SELECT  1
                    FROM    SO
                    WHERE   SOName = @SOName ) AND NOT EXISTS ( SELECT  1
                                                                FROM    MO
                                                                WHERE   SOName = @SOName )
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:销售订单号 [' + @SOName + '] 无效,请重新输入';
        SET @I_ExceptionFieldName = 'SOName';
        RETURN -1;
    END;

	--更新NewProductStatus字段，add by 1001570 2021-02-25
	IF ISNULL(@NewProductStatus,'')<>'' AND @NewProductStatus NOT IN ('正常大货','新品首次量产转产','新品首次试产转产','0','1','2')
	BEGIN
        SET @I_ReturnMessage = 'ServerMessage:新品标识 [' + @NewProductStatus + '] 无效,请重新输入';
        SET @I_ExceptionFieldName = 'NewProductStatus';
        RETURN -1;    
	end

	--add end


	--按工单建立  TV无效，因为TV按品号建立，不管工单
	--if ISNULL(@MOId,'')<>''
	--begin
	--	if exists(select 1 from OrderFieldSetting where SOName=@SOName and MOId=@MOId and OrderFieldSettingId<>@I_PKId)
	--	begin
	--		set @I_ReturnMessage='ServerMessage:销售订单 ['+@SOName+'] 工单 ['+@MOName+'] 记录已存在，不允许重复!'
	--		return -1
	--	end
	--end
	
		--根据料号得出3个参数
    IF ISNULL(@EMCC, '') = ''
    BEGIN
        SELECT  @EMCC = a.EMCC
        FROM    dbo.ProductRoot a
        INNER JOIN dbo.OrderFieldSetting b ON b.ProductName = a.ProductName
        WHERE   b.OrderFieldSettingId = @I_PKId;
    END;
    
    IF ISNULL(@TagIdName, '') = ''
    BEGIN
        SELECT  @TagIdName = a.XiaoMiTagId
        FROM    dbo.ProductRoot a
        INNER JOIN dbo.OrderFieldSetting b ON b.ProductName = a.ProductName
        WHERE   b.OrderFieldSettingId = @I_PKId;
    END;
    
    IF ISNULL(@device_idName, '') = ''
    BEGIN
        SELECT  @device_idName = a.Device_Id
        FROM    dbo.ProductRoot a
        INNER JOIN dbo.OrderFieldSetting b ON b.ProductName = a.ProductName
        WHERE   b.OrderFieldSettingId = @I_PKId;
    END;

    IF ISNULL(@HTCPONE, '') = ''
    BEGIN
        SELECT  @HTCPONE = a.HTCPONE
        FROM    dbo.ProductRoot a
        INNER JOIN dbo.OrderFieldSetting b ON b.ProductName = a.ProductName
        WHERE   b.OrderFieldSettingId = @I_PKId;
    END;

    IF ISNULL(@HTCPTWO, '') = ''
    BEGIN
        SELECT  @HTCPTWO = a.HTCPTWO
        FROM    dbo.ProductRoot a
        INNER JOIN dbo.OrderFieldSetting b ON b.ProductName = a.ProductName
        WHERE   b.OrderFieldSettingId = @I_PKId;
    END;
	
	IF ISNULL(@DDR, '') = ''
    BEGIN
        SELECT  @DDR = a.DDR
        FROM    dbo.ProductRoot a
        INNER JOIN dbo.OrderFieldSetting b ON b.ProductName = a.ProductName
        WHERE   b.OrderFieldSettingId = @I_PKId;
    END;

	--IF ISNULL(@Country, '') = ''
 --   BEGIN
 --       SELECT  @Country = a.Country
 --       FROM    dbo.ProductRoot a
 --       INNER JOIN dbo.OrderFieldSetting b ON b.ProductName = a.ProductName
 --       WHERE   b.OrderFieldSettingId = @I_PKId;
 --   END;

	    IF ISNULL(@ROKUP, '') = ''
    BEGIN
        SELECT  @ROKUP = a.ROKUPID
        FROM    dbo.ProductRoot a
        INNER JOIN dbo.OrderFieldSetting b ON b.ProductName = a.ProductName
        WHERE   b.OrderFieldSettingId = @I_PKId;
    END;
	----


	----根据订单号，从OA得出2个参数
    DECLARE @ServiceUrl VARCHAR(500);
    SET @ServiceUrl = 'http://oa.szmtc.com.cn:88/westvalley/qw/query/0301.jsp?dh=' + @SOName;
    DECLARE @FunName VARCHAR(50);
    SET @FunName = 'getMobileCodeInfo';  
    DECLARE @Object AS INT;
    DECLARE @ResponseText AS VARCHAR(8000);
    DECLARE @i NVARCHAR(100);
	EXEC sp_OACreate
            'MSXML2.XMLHTTP' ,
            @Object OUT;
        EXEC sp_OAMethod
            @Object ,
            'open' ,
            NULL ,
            'get' ,
            @ServiceUrl ,
            'false';
        EXEC sp_OAMethod
            @Object ,
            'send';
        EXEC sp_OAMethod
            @Object ,
            'responseText' ,
            @ResponseText OUTPUT;
	 IF LEN(REPLACE(REPLACE(@ResponseText, CHAR(10), ''), CHAR(13), ''))=16
	 --IF ISNULL(@ResponseText,'')=''
	 BEGIN
	 SET @ServiceUrl = 'http://oa.szmtc.com.cn:8087/westvalley/qw/query/0301.jsp?dh=' + @SOName;
	 SET @FunName = 'getMobileCodeInfo';
	 EXEC sp_OACreate
            'MSXML2.XMLHTTP' ,
            @Object OUT;
        EXEC sp_OAMethod
            @Object ,
            'open' ,
            NULL ,
            'get' ,
            @ServiceUrl ,
            'false';
        EXEC sp_OAMethod
            @Object ,
            'send';
        EXEC sp_OAMethod
            @Object ,
            'responseText' ,
            @ResponseText OUTPUT;
	 end

	--商标
    IF ISNULL(@Trademark, '') = '' 
    BEGIN              


        SET @i = REPLACE(REPLACE(@ResponseText, CHAR(10), ''), CHAR(13), '');
		IF LEN(@i)>16
		begin
        SET @i = STUFF(@i, 1, 14, '');
        SET @i = SUBSTRING(@i, CHARINDEX('[', @i) + 1, CHARINDEX('}', @i) - 4); 
        SET @i = REPLACE(@i, '"', '');
        SELECT  @Trademark = LEFT(@i, CHARINDEX(',', @i) - 1);
        EXEC sp_OADestroy
            @Object;
		end
    END;

	--客户型号
    IF ISNULL(@CustomerModel, '') = ''
    BEGIN              


        SET @i = REPLACE(REPLACE(@ResponseText, CHAR(10), ''), CHAR(13), '');
		IF LEN(@i)>16
		begin
  --      SET @i = STUFF(@i, 1, 14, '');
  --      SET @i = SUBSTRING(@i, CHARINDEX('[', @i) + 1, CHARINDEX('}', @i) - 4); 
  --      SET @i = REPLACE(@i, '"', '');
  --      SELECT  @CustomerModel = RIGHT(@i, LEN(@i) - CHARINDEX(',', @i));
        SET @i = STUFF(@i, 1, 14, '');
        SET @i = SUBSTRING(@i, CHARINDEX('[', @i) + 1, CHARINDEX('}', @i) - 4); 
        SET @i = REPLACE(@i, '"', '');
        set @i=  RIGHT(@i, LEN(@i) - CHARINDEX(',', @i));
		SELECT @CustomerModel= LEFT (@i,  CHARINDEX(',', @i)-1)
        EXEC sp_OADestroy
            @Object;
		end
    END;

	--国家
	IF ISNULL(@Country, '') = '' 
    BEGIN              


        SET @i = REPLACE(REPLACE(@ResponseText, CHAR(10), ''), CHAR(13), '');
		IF LEN(@i)>16
		begin
        SET @i = STUFF(@i, 1, 14, '');
        SET @i = SUBSTRING(@i, CHARINDEX('[', @i) + 1, CHARINDEX('}', @i) - 4); 
        SET @i = REPLACE(@i, '"', '');
        set @i=  RIGHT(@i, LEN(@i) - CHARINDEX(',', @i));
		SELECT @Country= right (@i, LEN(@i)- CHARINDEX(',', @i))
        EXEC sp_OADestroy
            @Object;
		end
    END;
	--按品号建立检查（TV）
    IF ISNULL(@ProductId, '') <> ''
    BEGIN
        IF EXISTS ( SELECT  1
                    FROM    OrderFieldSetting
                    WHERE   OrderType = 'TV' AND SOName = @SOName AND ProductId = @ProductId AND OrderFieldSettingId <> @I_PKId )
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:销售订单 [' + @SOName + '] 品号 [' + @ProductName + '] 记录已存在，不允许重复!';
            RETURN -1;
        END;
    END;
	
	


	--

    SELECT  @PProductName = [dbo].[RemoveZero](ProductRoot.ProductName)
    FROM    Product
    INNER JOIN ProductRoot ON ProductRoot.ProductRootId = Product.ProductRootId
    WHERE   ProductId = @ProductId;

    IF ISNULL(@WorkflowId, '') = ''
    BEGIN
        SELECT  @WorkflowId = WorkflowId
        FROM    Product
        WHERE   ProductId = @ProductId;
    END;

	--已失效的工作流,不使用
    IF NOT EXISTS ( SELECT  1
                    FROM    Workflow a
                    INNER JOIN WorkflowRoot b ON a.WorkflowRootId = b.WorkflowRootId
                    WHERE   a.WorkflowId = @WorkflowId AND a.IsActivity = 1 )
    BEGIN
        SET @WorkflowId = '';
    END;


    IF NOT EXISTS ( SELECT  OrderFieldSettingId
                    FROM    OrderFieldSetting
                    WHERE   OrderFieldSettingId = @I_PKId )
    BEGIN

		--关联品号
        IF ISNULL(@ProductId, '') <> ''
        BEGIN
            DECLARE @ProductCount INT;
            SET @ProductCount = 0;

            SELECT  @ProductCount = ISNULL(COUNT(OrderFieldSettingId), 0)
            FROM    OrderFieldSetting
            WHERE   SOName = @SOName;

			--如果是新建的第一个，则默认添加00
            IF @ProductCount = 0
            BEGIN
                SET @OrderName = @SOName + '00';
            END;
            ELSE
            BEGIN
                IF @ProductCount <= 9
                    SET @OrderName = @SOName + '0' + CAST(@ProductCount AS VARCHAR);
                ELSE
                    SET @OrderName = @SOName + CAST(@ProductCount AS VARCHAR);
            END;
        END;


        IF EXISTS ( SELECT  OrderFieldSettingId
                    FROM    OrderFieldSetting
                    WHERE   OrderName = @OrderName AND OrderFieldSettingId != @I_PKId )
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:订单号不能重复';
            SET @I_ExceptionFieldName = 'OrderName';
            RETURN -1;
        END;

		--自动复制采集项和规则
        DECLARE Cursor10 CURSOR
        FOR
        SELECT  Product_CollectSettingId, CollectItemId, Sequence, SpecificationId, ItemProductId, CollectGroup, IsSole,
                IsEqual, IsEqualStep, PairField
        FROM    Product_CollectSetting
        WHERE   ProductId = @ProductId;

        OPEN Cursor10; 
        FETCH NEXT FROM Cursor10 INTO @Product_CollectSettingId, @CollectItemId, @Sequence, @SpecificationId,
            @ItemProductId, @CollectGroup, @OrderIsSole, @IsEqual, @IsEqualStep, @PairField; 
        WHILE @@FETCH_STATUS = 0
        BEGIN
			--申请主PK
            EXEC [dbo].[SysGetObjectPKId]
                @ObjectName = 'Order_CollectSetting' ,
                @PKID = @Order_CollectSettingId OUTPUT;
			--订单采集项
            INSERT  INTO Order_CollectSetting ( Order_CollectSettingId, OrderFieldSettingId, Product_CollectSettingId,
                                                CollectItemId, Sequence, SpecificationId, ItemProductId, CollectGroup,
                                                IsSole, IsEqual, IsEqualStep, PairField )
            VALUES  ( @Order_CollectSettingId, @I_PKId, @Product_CollectSettingId, @CollectItemId, @Sequence,
                      @SpecificationId, @ItemProductId, @CollectGroup, @OrderIsSole, @IsEqual, @IsEqualStep, @PairField );
	                
			--订单采集项规则
            DECLARE Cursor11 CURSOR
            FOR
            SELECT  CollectItemPrefix, CollectItemLength, ContainsChar, StartValue, AbortValue
            FROM    Product_CollectSettingCheck
            WHERE   Product_CollectSettingId = @Product_CollectSettingId;
            OPEN Cursor11; 
            FETCH NEXT FROM Cursor11 INTO @CollectItemPrefix, @CollectItemLength, @ContainsChar, @StartValue,
                @AbortValue;
            WHILE @@FETCH_STATUS = 0
            BEGIN
				--清除旧的
                DELETE  FROM Order_CollectSetting
                WHERE   OrderFieldSettingId = @I_PKId;
				--申请主PK
                EXEC [dbo].[SysGetObjectPKId]
                    @ObjectName = 'Order_CollectSettingCheck' ,
                    @PKID = @Order_CollectSettingCheckId OUTPUT;
				--订单采集项规则
                INSERT  INTO Order_CollectSettingCheck ( Order_CollectSettingCheckId, Order_CollectSettingId,
                                                         Product_CollectSettingId, CollectItemPrefix, CollectItemLength,
                                                         ContainsChar, StartValue, AbortValue )
                VALUES  ( @Order_CollectSettingCheckId, @Order_CollectSettingId, @Product_CollectSettingId,
                          @CollectItemPrefix, @CollectItemLength, @ContainsChar, @StartValue, @AbortValue ); 		

                FETCH NEXT FROM Cursor11 
				INTO @CollectItemPrefix, @CollectItemLength, @ContainsChar, @StartValue, @AbortValue;
            END;
            CLOSE Cursor11; 
            DEALLOCATE Cursor11; 
			
            FETCH NEXT FROM Cursor10 
			INTO @Product_CollectSettingId, @CollectItemId, @Sequence, @SpecificationId, @ItemProductId, @CollectGroup,
                @OrderIsSole, @IsEqual, @IsEqualStep, @PairField; 
        END;
        CLOSE Cursor10; 
        DEALLOCATE Cursor10; 

        INSERT  INTO OrderFieldSetting ( OrderFieldSettingId, ModelSettingId, OrderName, SOName, MOId, ProductId,
                                         ProductName, HwVersion, SwVersion, Destination, FactoryModel, BatchNumber,
                                         Customer, CustomerModel, Trademark, EquipmentModel, BoxLotQty, Quantity,
                                         PackContinuous, PalletContinuous, FGWeightMax, FGWeightMin, IsLock,
                                         RepeatPrintControl, OrderType, WorkflowId, TagIdName, EMCC, Device_IdName,
                                         htcpone, htcptwo, DDR,CreateUserId, ModifyUserId,IsTrial,Country,ROKUPId,
										 IsLOGOTEST, IsAUTOTEST, IsHIGHVOL, IsWHITEBALANCE, GZBUnBind, IsFACTORYRESET,NewProductStatus )
        VALUES  ( @I_PKId, @ModelSettingId, @OrderName, @SOName, @MOId, @ProductId, @PProductName, @HwVersion,
                  @SwVersion, @Destination, @FactoryModel, @BatchNumber, @Customer, @CustomerModel, @Trademark,
                  @Coreband, @BoxLotQty, @Quantity, @PackContinuous, @PalletContinuous, @FGWeightMax, @FGWeightMin,
                  @IsLock, @RepeatPrintControl, 'TV', @WorkflowId, @TagIdName, @EMCC, @device_idName, @HTCPONE, @HTCPTWO,@DDR,
                  @I_OrBitUserId, @I_OrBitUserId,@IsTrial ,@Country, @ROKUP, @IsLOGOTEST, @IsAUTOTEST, 
				  @IsHIGHVOL, @IsWHITEBALANCE, @GZBUnBind, @IsFACTORYRESET,@NewProductStatus);

        SET @I_IsNewRow = 1;		
        SET @ModifyType = 'Insert';
		--获取刚刚插入的记录
        EXEC SysGetTableFieldsCombine
            @ModifyObject ,
            @I_PKId ,
            @FieldsChanged OUTPUT;

		--订单字段设置明细表一起复制
        IF @I_SourcePKId <> ''
        BEGIN
			-- 声明表变量
            DECLARE @tempOrderSettingItem TABLE
                (
                  OrderFieldSettingItemId CHAR(12) ,
                  OrderFieldSettingId CHAR(12) ,
                  FieldSettingId CHAR(12) ,
                  FewHex INT ,
                  AllBits INT ,
                  PrefixBits VARCHAR(50) ,
                  StartBits INT ,
                  Endbits INT ,
                  MinValue VARCHAR(30) ,
                  MaxValue VARCHAR(30) ,
                  IsSole BIT
                );

			-- 将源表中的数据插入到表变量中
            INSERT  INTO @tempOrderSettingItem ( OrderFieldSettingItemId, OrderFieldSettingId, FieldSettingId, FewHex,
                                                 AllBits, PrefixBits, StartBits, Endbits, MinValue, MaxValue, IsSole )
                    SELECT  OrderFieldSettingItemId, OrderFieldSettingId, FieldSettingId, FewHex, AllBits, PrefixBits,
                            StartBits, EndBits, MinValue, MaxValue, IsSole
                    FROM    dbo.OrderFieldSettingItem
                    WHERE   OrderFieldSettingId = @I_SourcePKId;

			-- 声明变量
            DECLARE @NewOrderFieldSettingItemId CHAR(12) ,
                @OrderFieldSettingItemId CHAR(12) ,
                @OrderFieldSettingId CHAR(12) ,
                @FieldSettingId CHAR(12) ,
                @FewHex INT ,
                @AllBits INT ,
                @PrefixBits VARCHAR(50) ,
                @StartBits INT ,
                @EndBits INT ,
                @MinValue VARCHAR(30) ,
                @MaxValue VARCHAR(30) ,
                @IsSole BIT;

			--循环追加到订单字段明细表,即和订单一起复制
            WHILE EXISTS ( SELECT   OrderFieldSettingItemId
                           FROM     @tempOrderSettingItem )
            BEGIN
                SELECT TOP 1
                        @OrderFieldSettingItemId = OrderFieldSettingItemId, @OrderFieldSettingId = OrderFieldSettingId,
                        @FieldSettingId = FieldSettingId, @FewHex = FewHex, @AllBits = AllBits, @PrefixBits = PrefixBits,
                        @StartBits = StartBits, @EndBits = Endbits, @MinValue = MinValue, @MaxValue = MaxValue,
                        @IsSole = IsSole
                FROM    @tempOrderSettingItem;

                EXEC SysGetObjectPKId
                    '' ,
                    'OrderFieldSettingItem' ,
                    @NewOrderFieldSettingItemId OUTPUT;
                INSERT  INTO OrderFieldSettingItem ( OrderFieldSettingItemId, OrderFieldSettingId, FieldSettingId,
                                                     FewHex, AllBits, PrefixBits, StartBits, EndBits, MinValue, MaxValue,
                                                     IsSole )
                VALUES  ( @NewOrderFieldSettingItemId, @I_PKId, @FieldSettingId, @FewHex, @AllBits, @PrefixBits,
                          @StartBits, @EndBits, @MinValue, @MaxValue, @IsSole );		
												
                DELETE  FROM @tempOrderSettingItem
                WHERE   OrderFieldSettingItemId = @OrderFieldSettingItemId;
            END;	
        END;											
    END;
    ELSE
    BEGIN
		--锁定，不允许修改
        IF EXISTS ( SELECT TOP 1
                            OrderFieldSettingId
                    FROM    OrderFieldSetting
                    WHERE   IsLock = 1 AND OrderFieldSettingId = @I_PKId )
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:订单设置已被锁定，不允许修改!';
            RETURN -1;
        END;
		

		
		--获更新前的记录
        EXEC SysGetTableFieldsCombine
            @ModifyObject ,
            @I_PKId ,
            @FieldsValueOld OUTPUT;

        UPDATE  OrderFieldSetting
        SET     SOName = @SOName, MOId = @MOId, ProductId = @ProductId, ProductName = @PProductName,
                ModelSettingId = @ModelSettingId, HwVersion = @HwVersion, SwVersion = @SwVersion,
                Destination = @Destination, FactoryModel = @FactoryModel, EquipmentModel = @Coreband,
                Customer = @Customer, CustomerModel = @CustomerModel, Trademark = @Trademark, BatchNumber = @BatchNumber,
                BoxLotQty = @BoxLotQty, Quantity = @Quantity, PackContinuous = @PackContinuous,
                PalletContinuous = @PalletContinuous, IsLock = @IsLock, RepeatPrintControl = @RepeatPrintControl,
                FGWeightMax = @FGWeightMax, FGWeightMin = @FGWeightMin, TagIdName = @TagIdName, EMCC = @EMCC,
                Device_IdName = @device_idName, htcpone = @HTCPONE, htcptwo = @HTCPTWO, DDR=@DDR,ModifyUserId = @I_OrBitUserId,
                ModifyDate = GETDATE(),IsTrial = @IsTrial,Country=@Country,ROKUPId=@ROKUP,
				IsLOGOTEST=@IsLOGOTEST,	IsAUTOTEST=@IsAUTOTEST,	IsHIGHVOL=@IsHIGHVOL,IsWHITEBALANCE=@IsWHITEBALANCE,GZBUnBind=@GZBUnBind,
				IsFACTORYRESET=@IsFACTORYRESET,NewProductStatus=@NewProductStatus
        WHERE   OrderFieldSettingId = @I_PKId;

        SET @ModifyType = 'Update';
		--获更新后的记录,并进行比较
        EXEC SysGetTableFieldsCombine
            @ModifyObject ,
            @I_PKId ,
            @FieldsValueNew OUTPUT;
        EXEC SysGetTableFieldsCompare
            @FieldsValueOld ,
            @FieldsValueNew ,
            @FieldsChanged OUTPUT;

    END;

	--创建订单时，要求更新工单数据
    IF ISNULL(@MOId, '') <> ''
    BEGIN
        SELECT  @MOName = MOName
        FROM    MO
        WHERE   MOId = @MOId;
		
        EXEC SysGetObjectPKId
            '' ,
            'InterfaceAutoExec' ,
            @InterfaceAutoExecId OUTPUT;
        INSERT  INTO InterfaceAutoExec ( InterfaceAutoExecId, ItemName, ItemValue, CreateUserId )
        VALUES  ( @InterfaceAutoExecId, 'MO', @MOName, @I_OrBitUserId );
    END;

    --最后将所做的修改入修改历史中
    IF @FieldsChanged <> ''
        EXEC [dbo].[SysWriteInModifyHistory]
            @ObjectName = @ModifyObject ,
            @TablePKId = @I_PKId ,
            @ModifyType = @ModifyType ,
            @UserName = @I_OrBitUserName ,
            @ModifyHistory = @FieldsChanged;

    RETURN 0;

END;















