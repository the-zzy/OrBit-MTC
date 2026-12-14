/*
DECLARE @p1 NVARCHAR(4000);
SET @p1 = N'';
DECLARE @p2 BIT;
SET @p2 = 0;
DECLARE @p3 NVARCHAR(100);
SET @p3 = N'';
EXEC ProcessRouteSaveData
    @I_ReturnMessage = @p1 OUTPUT ,
    @I_IsNewRow = @p2 OUTPUT ,
    @I_ExceptionFieldName = @p3 OUTPUT ,
    @I_LanguageId = N'2' ,
    @I_OrBitUserId = N'SUR1000004LJ' ,
    @I_OrBitUserName = N'1001714' ,
    @I_ResourceId = N'RES1000001ZD' ,
    @I_ResourceName = N'A4003997N' ,
    @I_PlugInCommand = N'PCRT' ,
    @I_SourcePKId = N'' ,
    @I_PKId = N'PCRT000000T1' ,
    @I_ParentPKId = N'' ,
    @I_Parameter = N'' ,
    @ProductId = N'PRD100006H50' ,
    @ProductName = N'514C5006M66' ,
    @Workcenter = N'1000SC12' ,
    @CompRhythm = 3.00 ,
    @BaseQty = 1 ,
    @StdRhythm = 3.8571 ,
    @PlugInPerson = 7 ,
    @FactoryCode = N'1000' ,
    @CommUsedTo = N'1' ,
    @CommStatus = N'4' ,
    @KeyDate = '2019-12-20 11:10:06.180' ,
    @ProcessStep = N'0100' ,
    @ControlKey = N'ZP10' ,
    @TotalPerson = 8 ,
    @ManHour = 90 ,
    @BOMQty = 45 ,
    @PerHour = 3600 ,
    @BOMQty_S = 175 ,
    @BOMQty_J = 31 ,
    @BOMQty_W = 37 ,
    @Mat314 = 4 ,
    @Mat317 = 0 ,
    @SMTCompRhythm = 1.20 ,
    @SMTPlugInPerson = 1 ,
    @PlusQty = 10.00 ,
    @CompPrice = 50 ,
    @HourPrice = 25.0000 ,
    @TranBoardTime = 5.0000 ,
    @MiniBoard = 0 ,
    @Prep1CoolingFin = 1 ,
    @Prep2RemoteControl = 0 ,
    @Prep3LEDLight = 0 ,
    @Prep4BOSA = 0 ,
    @Prep5SwitchCap = 0 ,
    @Prep6Jumper = 0 ,
    @OnLine1Tape = 0 ,
    @OnLine2Split = 0 ,
    @OnLine3PackCase = 0 ,
    @OnLine4PlugIn = 7 ,
    @OnLine5PressComp = 0 ,
    @OnLine6RemoveCase = 0 ,
    @OnLine7FixBOSA = 0 ,
    @OnLine8Soldering = 0 ,
    @OnLine9AspectCheck = 0 ,
    @OnLine10AddGlue = 0 ,
    @OnLine11HighVol = 0 ,
    @OnLine12FirstTest = 0 ,
    @OnLine13FuncTest = 0 ,
    @OnLine14WriteMAC = 0 ,
    @OnLine15LoadTruck = 0 ,
    @OnLine16LineAssist = 0 ,
    @Aging1AgingTest = 0 ,
    @OffLine1WIFITest = 0 ,
    @OffLine2HandPress = 0 ,
    @OffLine3Other = 0 ,
    @Other1FixAntenna = 0 ,
    @Other2MoveCapacitor = 0 ,
    @Other3SKDPack = 0 ,
    @IsUpload = 0 ,
    @UploadDesc = N'' ,
    @UploadDate = '1900-01-01 00:00:00';
SELECT  @p1, @p2, @p3;

*/
-- =============================================
-- Author:		<1001714>
-- Create date: <12 18 2019  8:55PM>
-- Description:	为ProcessRoute创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE dbo.ProcessRouteSaveData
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
    @ProductId CHAR(12) = '' ,
    @ProductName VARCHAR(50) ,
    @ManHour NUMERIC(18, 3) = 0 ,		-- 人工工时
    @BOMQty INT = 0 ,					-- BOM 元件总数
    @BOMQty_S INT = 0 ,					-- S阶 BOM 元件总数
    @BOMQty_J INT = 0 ,					-- J阶 BOM 元件总数
    @BOMQty_W INT = 0 ,					-- W阶 BOM 元件总数
    @CKSELKZ VARCHAR(10) = '' ,			-- 成本核算标识
    @KText NVARCHAR(60) = '' ,				-- 工序描述
    @FactoryCode VARCHAR(10) = '' ,		-- 工厂代码
    @KeyDate DATETIME = '' ,			-- 关键日期
    @CommUsedTo VARCHAR(20) = '' ,		-- 通用 用途
    @CommStatus VARCHAR(20) = '' ,		-- 通用 状态
    @ProcessStep VARCHAR(20) = '' ,		-- 工序 操作 活动
    @Workcenter VARCHAR(20) = '' ,		-- 工作中心
    @ControlKey VARCHAR(20) = '' ,		-- 控制键
    @BaseQty INT = 0 ,					-- 基本数量
    @CompRhythm NUMERIC(18, 2) = 0 ,	-- 单个元件节拍
    @SMTCompRhythm NUMERIC(18, 2) = 0 ,	-- 单个元件节拍
    @SMTSplit VARCHAR(20) = '' ,		-- 分隔线
    @Mat314 INT = 0 ,					-- 料号314
    @Mat317 INT = 0 ,					-- 料号317
    @PlusQty NUMERIC(18, 2) = 0 ,					-- 系数
    @CompPrice NUMERIC(18, 4) = 0 ,		-- 单点单价
    @HourPrice NUMERIC(18, 4) = 0 ,		-- 单小时单价
    @TranBoardTime NUMERIC(18, 4) = 0 , -- 转板时间
    @PlugInPerson INT = 0 ,				-- DIP插件人数
    @SMTPlugInPerson INT = 0 ,			-- SMT插件人数
    @TotalPerson INT = 0 ,				-- DIP总人数
    @StdRhythm NUMERIC(18, 4) = 0 ,		-- 标准节拍
    @PerHour INT = 3600 ,				-- 时间换算/S
    @PreProc VARCHAR(20) = '' ,			-- 分隔线
    @MiniBoard NUMERIC(18, 2) = 0 ,		-- 小板系数
    @Prep1CoolingFin INT = 0 ,			-- 工序用人 前加工 散热器
    @Prep2RemoteControl INT = 0 ,		-- 工序用人 前加工 遥控头
    @Prep3LEDLight INT = 0 ,			-- 工序用人 前加工 LED灯
    @Prep4BOSA INT = 0 ,				-- 工序用人 前加工 BOSA
    @Prep5SwitchCap INT = 0 ,			-- 工序用人 前加工 装开关帽
    @Prep6Jumper INT = 0 ,				-- 工序用人 前加工 二极管、压敏电阻、跳线
    @IsOnLine VARCHAR(20) = '' ,		-- 分隔线
    @OnLine1Tape INT = 0 ,				-- 工序用人 在线 贴胶纸
    @OnLine2Split INT = 0 ,				-- 工序用人 在线 分板
    @OnLine3PackCase INT = 0 ,			-- 工序用人 在线 装套模
    @OnLine4PlugIn INT = 0 ,			-- 工序用人 在线 插件
    @OnLine5PressComp INT = 0 ,			-- 工序用人 在线 压件
    @OnLine6RemoveCase INT = 0 ,		-- 工序用人 在线 取套模
    @OnLine7FixBOSA INT = 0 ,			-- 工序用人 在线 贴胶纸固定BOSA
    @OnLine8Soldering INT = 0 ,			-- 工序用人 在线 执锡
    @OnLine9AspectCheck INT = 0 ,		-- 工序用人 在线 外观检查
    @OnLine10AddGlue INT = 0 ,			-- 工序用人 在线 点胶
    @OnLine11HighVol INT = 0 ,			-- 工序用人 在线 高压
    @OnLine12FirstTest INT = 0 ,		-- 工序用人 在线 初测
    @OnLine13FuncTest INT = 0 ,			-- 工序用人 在线 功能测试
    @OnLine14WriteMAC INT = 0 ,			-- 工序用人 在线 写值
    @OnLine15LoadTruck INT = 0 ,		-- 工序用人 在线 装车
    @OnLine16LineAssist INT = 0 ,		-- 工序用人 在线 上料员、助拉
    @IsOffLine VARCHAR(20) = '' ,		-- 分隔线
    @Aging1AgingTest INT = 0 ,			-- 工序用人 老化
    @OffLine1WIFITest INT = 0 ,			-- 工序用人 线外测试 WIFI测试
    @OffLine2HandPress INT = 0 ,		-- 工序用人 线外测试 手压测试
    @OffLine3Other INT = 0 ,			-- 工序用人	线外测试 其它
    @Other1FixAntenna INT = 0 ,			-- 工序用人	其它 焊天线
    @Other2MoveCapacitor INT = 0 ,		-- 工序用人 其它 移电容
    @Other3SKDPack INT = 0 ,			-- 工序用人 其它 SKD包装
    @IsUpload BIT = 0 ,
    @UploadDesc NVARCHAR(500) = '' ,
    @UploadDate DATETIME = '' ,
    @Workflowid VARCHAR(12) = '' ,
    @WorkflowName NVARCHAR(50) = ''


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

    DECLARE @FieldsValueOld NVARCHAR(MAX);
    DECLARE @FieldsValueNew NVARCHAR(MAX);
    DECLARE @FieldsChanged NVARCHAR(MAX);
    DECLARE @ProductName_S VARCHAR(50)= '';
    DECLARE @ProductName_J VARCHAR(50)= '';
    DECLARE @ProductName_W VARCHAR(50)= '';
    DECLARE @ManHour_S NUMERIC(18, 3) = 0;
    DECLARE @ManHour_J NUMERIC(18, 3) = 0;
    DECLARE @ManHour_W NUMERIC(18, 3) = 0;
    DECLARE @ProcessRouteItemId VARCHAR(20)= '';
    DECLARE @VGW01 NUMERIC(18, 3)= 0;  -- 人工工时
    DECLARE @SMTWorkcenter VARCHAR(20)= '';
    DECLARE @IdQty INT= 0;
    DECLARE @AcessIdQty INT= 0;
    DECLARE @serviceMsg NVARCHAR(MAX);

    SET @I_ReturnMessage = '';
    SET @I_IsNewRow = 0;
    SET @I_ExceptionFieldName = '';
    SET @ModifyObject = 'ProcessRoute';   --这里必须要是当前操作的表名
    SET @ModifyType = '';
	
	--没有申请到主键就退出
    IF LTRIM(@I_PKId) = ''
    BEGIN
        SET @I_ReturnMessage = 'No PKId applied';
        RETURN -1;
    END;

    SET @ProductId = '';
    SELECT  @ProductId = ProductId, @ProductName = UPPER(@ProductName) -- 把品号全部转换为大写
    FROM    dbo.Product(NOLOCK)
    WHERE   prdname = @ProductName;

    IF LEFT(RIGHT(@ProductName, 3), 1) = 'S'
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:不允许创建S阶品号！';
        RETURN -1; 
    END

    IF ISNULL(@ProductId, '') = ''
    BEGIN 
        EXEC [dbo].[Proc_CallWebServiceDoId]
            @I_ReturnMessage = @serviceMsg OUTPUT ,
            @parameter = @ProductName ,
            @methodName = N'GetSapMaterial';	
    END; 

    IF ISNULL(@ProductId, '') = ''
    BEGIN 
        SET @I_ReturnMessage = '该机型在MES中不存在' + @serviceMsg;
		--必须选择机型!	
        RETURN -1;
    END; 

    IF ISNULL(@Workcenter, '') = ''
    BEGIN 
        SET @I_ReturnMessage = '工作中心必须输入!';
        RETURN -1; 
    END; 

    IF ISNULL(@OnLine4PlugIn, 0) = 0 AND ISNULL(@StdRhythm, 0) = 0
    BEGIN 
        SET @I_ReturnMessage = '标准节拍为零 工序用人中， 插件人员 必须输入!';
        RETURN -1; 
    END; 

    IF LEFT(@ProductName, 3) IN ( '511', '513', '523' ) AND ISNULL(@MiniBoard, 0) = 0
    BEGIN 
        SET @I_ReturnMessage = '小板系数必须输入!';
        RETURN -1; 
    END; 

    IF ISNULL(@ControlKey, '') <> ( 'ZP03' )
    BEGIN 
        SET @I_ReturnMessage = '控制码 不正确， 应该为  ZP03!';
        RETURN -1; 
    END; 

    IF ISNULL(@PlugInPerson, 0) = 0
        SET @PlugInPerson = ISNULL(@OnLine4PlugIn, 0);

    IF ISNULL(@CompRhythm, 0) = 0
        SET @CompRhythm = 3;

    IF ISNULL(@SMTCompRhythm, 0) = 0
        SET @SMTCompRhythm = 1.2;

    IF ISNULL(@SMTPlugInPerson, 0) = 0
        SET @SMTPlugInPerson = 1;

    IF ISNULL(@PlusQty, 0) = 0
        SET @PlusQty = 10;

    IF ISNULL(@BaseQty, 0) = 0
        SET @BaseQty = 1;

    IF ISNULL(@CompPrice, 0) = 0
        SET @CompPrice = 0.0025;

    IF ISNULL(@HourPrice, 0) = 0
        SET @HourPrice = 25;

    IF ISNULL(@TranBoardTime, 0) = 0
        SET @TranBoardTime = 5;

    IF ISNULL(@FactoryCode, '') = ''
        SET @FactoryCode = '1000';
	
    IF ISNULL(@CommUsedTo, '') = ''
        SET @CommUsedTo = '1';

    IF ISNULL(@CommStatus, '') = ''
        SET @CommStatus = '4';
		
    IF ISNULL(@ProcessStep, '') = ''
        SET @ProcessStep = '0010';

    IF ISNULL(@ControlKey, '') = 'ZP10'
        SET @CKSELKZ = '';
    ELSE
        SET @CKSELKZ = 'X';

    SET @PerHour = 3600;

	-- WHEN @Workcenter = '1000SC12' THEN '1000SC10'
    SELECT  @SMTWorkcenter = CASE WHEN @Workcenter = '1000SC11' THEN '1000SC09'
                             END; 

    DECLARE @TempProcessRouteAccessories TABLE
        (
          SeqId INT IDENTITY(1, 1) ,
          ProcessRouteAccessoriesId CHAR(12) ,
          ProcessRouteItemId CHAR(12) ,
          ProductId CHAR(12) ,
          BOMQty NUMERIC(18, 4) -- 用量
	    );

    DECLARE @TempAccessoriesId TABLE
        (
          SeqId INT ,
          ProcessRouteAccessoriesId CHAR(12)
        );

    DECLARE @TempProcessRouteItem TABLE
        (
          SeqId INT IDENTITY(1, 1) ,
          ProcessRouteItemId CHAR(12) ,
          ProcessRouteId CHAR(12) ,
          MATNR VARCHAR(50) ,	-- 物料编号
          WERKS VARCHAR(20) ,	-- 工厂
          ARBPL VARCHAR(20) ,	-- 工作中心
          STEUS VARCHAR(20) ,	-- 控制码
          VGW01 NUMERIC(18, 4) ,-- 标准值
          BMSCH NUMERIC(18, 4) ,-- 基础数量
          VGW02 NUMERIC(18, 4) , --机器工时
          VGW03 NUMERIC(18, 4) ,  --其他工时        
          CKSELKZ VARCHAR(10) , 	-- 成本核算标识
          KTEXT NVARCHAR(60)	-- 工序描述
	    );

    DECLARE @TempItemId TABLE
        (
          SeqId INT ,
          ProcessRouteItemId CHAR(12)
        );
	
    DECLARE @TempMOItem TABLE
        (
          MOType VARCHAR(10) ,
          BOMQty INT
        );

		SELECT @ProductName

    IF LEFT(RIGHT(@ProductName, 4), 1) = 'M'
    BEGIN

        IF ISNUMERIC(RIGHT(@ProductName, 2)) = 0
        BEGIN  
            SELECT  @ProductName_S = LEFT(@ProductName, LEN(@ProductName) - 4) + 'S' + RIGHT(@ProductName, 3),
                    @ProductName_J = LEFT(@ProductName, LEN(@ProductName) - 4) + 'J' + RIGHT(@ProductName, 3),
                    @ProductName_W = LEFT(@ProductName, LEN(@ProductName) - 4) + 'W' + RIGHT(@ProductName, 3);

			
        END; 
        ELSE
        BEGIN 
            SELECT  @ProductName_S = LEFT(@ProductName, LEN(@ProductName) - 3) + 'S' + RIGHT(@ProductName, 2),
                    @ProductName_J = LEFT(@ProductName, LEN(@ProductName) - 3) + 'J' + RIGHT(@ProductName, 2),
                    @ProductName_W = LEFT(@ProductName, LEN(@ProductName) - 3) + 'W' + RIGHT(@ProductName, 2);
        END; 

    END;
	ELSE IF  LEFT(RIGHT(@ProductName, 7), 1) = 'M'
	BEGIN
        SELECT  @ProductName_S = LEFT(@ProductName, LEN(@ProductName) - 7) + 'S' + RIGHT(@ProductName, 6),
                @ProductName_J = LEFT(@ProductName, LEN(@ProductName) - 7) + 'J' + RIGHT(@ProductName, 6),
                @ProductName_W = LEFT(@ProductName, LEN(@ProductName) - 7) + 'W' + RIGHT(@ProductName, 6);
    END
	ELSE IF  LEFT(RIGHT(@ProductName, 3), 1) = 'M'
		BEGIN
	
			SELECT  @ProductName_S = LEFT(@ProductName, LEN(@ProductName) - 3) + 'S' + RIGHT(@ProductName, 2),
					@ProductName_J = LEFT(@ProductName, LEN(@ProductName) - 3) + 'J' + RIGHT(@ProductName, 2),
					@ProductName_W = LEFT(@ProductName, LEN(@ProductName) - 3) + 'W' + RIGHT(@ProductName, 2);
		END
	ELSE IF  LEFT(RIGHT(@ProductName, 8), 1) = 'M'
	BEGIN
        SELECT  @ProductName_S = LEFT(@ProductName, LEN(@ProductName) - 8) + 'S' + RIGHT(@ProductName, 7),
                @ProductName_J = LEFT(@ProductName, LEN(@ProductName) - 8) + 'J' + RIGHT(@ProductName, 7),
                @ProductName_W = LEFT(@ProductName, LEN(@ProductName) - 8) + 'W' + RIGHT(@ProductName, 7);
    END
	ELSE
    BEGIN
		SELECT 'else'
		IF RIGHT(@ProductName, 1) = 'X' AND LEFT(RIGHT(@ProductName, 5),1) = 'M'  --墨西哥物料
		BEGIN
			SELECT  @ProductName_S = LEFT(@ProductName, LEN(@ProductName) - 5) + 'S' + RIGHT(@ProductName, 4),
					@ProductName_J = LEFT(@ProductName, LEN(@ProductName) - 5) + 'J' + RIGHT(@ProductName, 4),
					@ProductName_W = LEFT(@ProductName, LEN(@ProductName) - 5) + 'W' + RIGHT(@ProductName, 4);
		END
		ELSE
		BEGIN
	
			SELECT  @ProductName_S = LEFT(@ProductName, LEN(@ProductName) - 3) + 'S' + RIGHT(@ProductName, 2),
					@ProductName_J = LEFT(@ProductName, LEN(@ProductName) - 3) + 'J' + RIGHT(@ProductName, 2),
					@ProductName_W = LEFT(@ProductName, LEN(@ProductName) - 3) + 'W' + RIGHT(@ProductName, 2);
		END
    END;

	EXEC dbo.Proc_CallWebServiceDoId
		@FactoryName = N'JB' , -- nvarchar(20)
		@parameter = @ProductName , -- varchar(20)
		@methodName = 'GetSapMaterial'; -- varchar(100)

	EXEC dbo.Proc_CallWebServiceDoId
		@FactoryName = N'JB' , -- nvarchar(20)
		@parameter = @ProductName_S , -- varchar(20)
		@methodName = 'GetSapMaterial'; -- varchar(100)

			EXEC dbo.Proc_CallWebServiceDoId
		@FactoryName = N'JB' , -- nvarchar(20)
		@parameter = @ProductName_J , -- varchar(20)
		@methodName = 'GetSapMaterial'; -- varchar(100)


			EXEC dbo.Proc_CallWebServiceDoId
		@FactoryName = N'JB' , -- nvarchar(20)
		@parameter = @ProductName , -- varchar(20)
		@methodName = 'GetSAPBOM'; -- varchar(100)

	EXEC dbo.Proc_CallWebServiceDoId
		@FactoryName = N'JB' , -- nvarchar(20)
		@parameter = @ProductName_S , -- varchar(20)
		@methodName = 'GetSAPBOM'; -- varchar(100)

			EXEC dbo.Proc_CallWebServiceDoId
		@FactoryName = N'JB' , -- nvarchar(20)
		@parameter = @ProductName_J , -- varchar(20)
		@methodName = 'GetSAPBOM'; -- varchar(100)

		SELECT @ProductName_S
	-- 去除替代料， 正常的物料是以'0' 结尾
    INSERT  INTO @TempMOItem ( MOType, BOMQty )
            SELECT  'M' AS MOType,
                    SUM(CASE WHEN (
                                    c.prdname LIKE '60%' OR c.prdname LIKE 'KG60%' OR c.prdname LIKE 'KV60%' OR c.prdname LIKE '216%' OR c.prdname LIKE 'KG216%' OR c.prdname LIKE 'KV216%'
                                  ) THEN 1
                             ELSE FLOOR(b.QtyRequired)
                        END) AS BOMQty
            FROM    BOMRoot a ( NOLOCK )
            LEFT JOIN dbo.BOMItem b ( NOLOCK ) ON b.BOMId = a.DefaultBOMId
            LEFT JOIN dbo.Product c ( NOLOCK ) ON c.ProductId = b.ProductId
            WHERE   a.BOMName = @ProductName AND a.FactoryId = 'FAC10000000L' 
			AND ISNULL(b.ReplaceGroup, '') = '' AND b.QtyRequired > 0  -- ReplaceGroup 为空， 没有替代料 不为空 有替代料
            UNION ALL
            SELECT  'M' AS MOType,
                    SUM(CASE WHEN (
                                    c.prdname LIKE '60%' OR c.prdname LIKE 'KG60%' OR c.prdname LIKE 'KV60%' OR c.prdname LIKE '216%' OR c.prdname LIKE 'KG216%' OR c.prdname LIKE 'KV216%'
                                  ) THEN 1
                             ELSE FLOOR(b.QtyRequired)
                        END) AS BOMQty
            FROM    BOMRoot a ( NOLOCK )
            LEFT JOIN dbo.BOMItem b ( NOLOCK ) ON b.BOMId = a.DefaultBOMId
            LEFT JOIN dbo.Product c ( NOLOCK ) ON c.ProductId = b.ProductId
            WHERE   a.BOMName = @ProductName AND a.FactoryId = 'FAC10000000L' 
			AND ISNULL(b.ReplaceGroup, '') <> '' AND RIGHT(b.ItemSequence, 1) = '0' AND b.QtyRequired > 0; 

    INSERT  INTO @TempMOItem ( MOType, BOMQty )
            SELECT  'S' AS MOType,
                    SUM(CASE WHEN (
                                    c.prdname LIKE '60%' OR c.prdname LIKE 'KG60%' OR c.prdname LIKE 'KV60%' OR c.prdname LIKE '216%' OR c.prdname LIKE 'KG216%' OR c.prdname LIKE 'KV216%'
                                  ) THEN 1
                             ELSE FLOOR(b.QtyRequired)
                        END) AS BOMQty
            FROM    BOMRoot a ( NOLOCK )
            LEFT JOIN dbo.BOMItem b ( NOLOCK ) ON b.BOMId = a.DefaultBOMId
            LEFT JOIN dbo.Product c ( NOLOCK ) ON c.ProductId = b.ProductId
            WHERE   a.BOMName = @ProductName_S AND a.FactoryId = 'FAC10000000L'
			 AND ISNULL(b.ReplaceGroup, '') = '' AND b.QtyRequired > 0
            UNION ALL
            SELECT  'S' AS MOType,
                    SUM(CASE WHEN (
                                    c.prdname LIKE '60%' OR c.prdname LIKE 'KG60%' OR c.prdname LIKE 'KV60%' OR c.prdname LIKE '216%' OR c.prdname LIKE 'KG216%' OR c.prdname LIKE 'KV216%'
                                  ) THEN 1
                             ELSE FLOOR(b.QtyRequired)
                        END) AS BOMQty
            FROM    BOMRoot a ( NOLOCK )
            LEFT JOIN dbo.BOMItem b ( NOLOCK ) ON b.BOMId = a.DefaultBOMId
            LEFT JOIN dbo.Product c ( NOLOCK ) ON c.ProductId = b.ProductId
            WHERE   a.BOMName = @ProductName_S AND a.FactoryId = 'FAC10000000L' 
			AND ISNULL(b.ReplaceGroup, '') <> '' AND RIGHT(b.ItemSequence, 1) = '0' AND b.QtyRequired > 0; 

    INSERT  INTO @TempMOItem ( MOType, BOMQty )
            SELECT  'Mat314' AS MOType, SUM(CASE WHEN b.QtyRequired < 1 THEN 1
                                                 ELSE FLOOR(b.QtyRequired)
                                            END) AS BOMQty
            FROM    BOMRoot a ( NOLOCK )
            LEFT JOIN dbo.BOMItem b ( NOLOCK ) ON b.BOMId = a.DefaultBOMId
            LEFT JOIN dbo.Product c ( NOLOCK ) ON c.ProductId = b.ProductId
            WHERE   a.BOMName = @ProductName_S AND a.FactoryId = 'FAC10000000L' 
			AND ISNULL(b.ReplaceGroup, '') = '' AND ( CHARINDEX('314',
                                                                                                   LEFT(c.prdname, 5)) > 0 ) AND b.QtyRequired > 0
            UNION ALL
            SELECT  'Mat314' AS MOType, SUM(CASE WHEN b.QtyRequired < 1 THEN 1
                                                 ELSE FLOOR(b.QtyRequired)
                                            END) AS BOMQty
            FROM    BOMRoot a ( NOLOCK )
            LEFT JOIN dbo.BOMItem b ( NOLOCK ) ON b.BOMId = a.DefaultBOMId
            LEFT JOIN dbo.Product c ( NOLOCK ) ON c.ProductId = b.ProductId
            WHERE   a.BOMName = @ProductName_S AND a.FactoryId = 'FAC10000000L' 
			AND ISNULL(b.ReplaceGroup, '') <> '' AND RIGHT(b.ItemSequence, 1) = '0' AND ( CHARINDEX('314',
                                                                                                        LEFT(c.prdname,
                                                                                                        5)) > 0 ) AND b.QtyRequired > 0; 

    INSERT  INTO @TempMOItem ( MOType, BOMQty )
            SELECT  'Mat317' AS MOType, SUM(CASE WHEN b.QtyRequired < 1 THEN 1
                                                 ELSE FLOOR(b.QtyRequired)
                                            END) AS BOMQty
            FROM    BOMRoot a ( NOLOCK )
            LEFT JOIN dbo.BOMItem b ( NOLOCK ) ON b.BOMId = a.DefaultBOMId
            LEFT JOIN dbo.Product c ( NOLOCK ) ON c.ProductId = b.ProductId
            WHERE   a.BOMName = @ProductName_S AND a.FactoryId = 'FAC10000000L'
			 AND ISNULL(b.ReplaceGroup, '') = '' AND ( CHARINDEX('317',
                                                                                                   LEFT(c.prdname, 5)) > 0 ) AND b.QtyRequired > 0
            UNION ALL
            SELECT  'Mat317' AS MOType, SUM(CASE WHEN b.QtyRequired < 1 THEN 1
                                                 ELSE FLOOR(b.QtyRequired)
                                            END) AS BOMQty
            FROM    BOMRoot a ( NOLOCK )
            LEFT JOIN dbo.BOMItem b ( NOLOCK ) ON b.BOMId = a.DefaultBOMId
            LEFT JOIN dbo.Product c ( NOLOCK ) ON c.ProductId = b.ProductId
            WHERE   a.BOMName = @ProductName_S AND a.FactoryId = 'FAC10000000L'
			 AND ISNULL(b.ReplaceGroup, '') <> '' AND RIGHT(b.ItemSequence, 1) = '0' AND ( CHARINDEX('317',
                                                                                                        LEFT(c.prdname,
                                                                                                        5)) > 0 ) AND b.QtyRequired > 0;

    INSERT  INTO @TempMOItem ( MOType, BOMQty )
            SELECT  'J' AS MOType,
                    SUM(CASE WHEN (
                                    c.prdname LIKE '60%' OR c.prdname LIKE 'KG60%' OR c.prdname LIKE 'KV60%' OR c.prdname LIKE '216%' OR c.prdname LIKE 'KG216%' OR c.prdname LIKE 'KV216%'
                                  ) THEN 1
                             ELSE FLOOR(b.QtyRequired)
                        END) AS BOMQty
            FROM    BOMRoot a ( NOLOCK )
            LEFT JOIN dbo.BOMItem b ( NOLOCK ) ON b.BOMId = a.DefaultBOMId
            LEFT JOIN dbo.Product c ( NOLOCK ) ON c.ProductId = b.ProductId
            WHERE   a.BOMName = @ProductName_J AND a.FactoryId = 'FAC10000000L' 
			AND ISNULL(b.ReplaceGroup, '') = '' AND b.QtyRequired > 0
            UNION ALL
            SELECT  'J' AS MOType,
                    SUM(CASE WHEN (
                                    c.prdname LIKE '60%' OR c.prdname LIKE 'KG60%' OR c.prdname LIKE 'KV60%' OR c.prdname LIKE '216%' OR c.prdname LIKE 'KG216%' OR c.prdname LIKE 'KV216%'
                                  ) THEN 1
                             ELSE FLOOR(b.QtyRequired)
                        END) AS BOMQty
            FROM    BOMRoot a ( NOLOCK )
            LEFT JOIN dbo.BOMItem b ( NOLOCK ) ON b.BOMId = a.DefaultBOMId
            LEFT JOIN dbo.Product c ( NOLOCK ) ON c.ProductId = b.ProductId
            WHERE   a.BOMName = @ProductName_J AND a.FactoryId = 'FAC10000000L' 
			AND ISNULL(b.ReplaceGroup, '') <> '' AND RIGHT(b.ItemSequence, 1) = '0' AND b.QtyRequired > 0;

    INSERT  INTO @TempMOItem ( MOType, BOMQty )
            SELECT  'W' AS MOType,
                    SUM(CASE WHEN (
                                    c.prdname LIKE '60%' OR c.prdname LIKE 'KG60%' OR c.prdname LIKE 'KV60%' OR c.prdname LIKE '216%' OR c.prdname LIKE 'KG216%' OR c.prdname LIKE 'KV216%'
                                  ) THEN 1
                             ELSE FLOOR(b.QtyRequired)
                        END) AS BOMQty
            FROM    BOMRoot a ( NOLOCK )
            LEFT JOIN dbo.BOMItem b ( NOLOCK ) ON b.BOMId = a.DefaultBOMId
            LEFT JOIN dbo.Product c ( NOLOCK ) ON c.ProductId = b.ProductId
            WHERE   a.BOMName = @ProductName_W AND a.FactoryId = 'FAC10000000L'
			 AND ISNULL(b.ReplaceGroup, '') = '' AND b.QtyRequired > 0
            UNION ALL
            SELECT  'W' AS MOType,
                    SUM(CASE WHEN (
                                    c.prdname LIKE '60%' OR c.prdname LIKE 'KG60%' OR c.prdname LIKE 'KV60%' OR c.prdname LIKE '216%' OR c.prdname LIKE 'KG216%' OR c.prdname LIKE 'KV216%'
                                  ) THEN 1
                             ELSE FLOOR(b.QtyRequired)
                        END) AS BOMQty
            FROM    BOMRoot a ( NOLOCK )
            LEFT JOIN dbo.BOMItem b ( NOLOCK ) ON b.BOMId = a.DefaultBOMId
            LEFT JOIN dbo.Product c ( NOLOCK ) ON c.ProductId = b.ProductId
            WHERE   a.BOMName = @ProductName_W AND a.FactoryId = 'FAC10000000L'
			 AND ISNULL(b.ReplaceGroup, '') <> '' AND RIGHT(b.ItemSequence, 1) = '0' AND b.QtyRequired > 0;

			 SELECT * FROM @TempMOItem

    SELECT  @BOMQty = SUM(ISNULL(BOMQty, 0))
    FROM    @TempMOItem
    WHERE   MOType = 'M';
	 
    IF ISNULL(@BOMQty, 0) = 0
    BEGIN 
        SET @I_ReturnMessage = 'ServerMessage:' + @ProductName + '的BOM数量为零，请检查!';
        RETURN -1; 
    END; 

    SELECT  @BOMQty_S = SUM(ISNULL(BOMQty, 0))
    FROM    @TempMOItem
    WHERE   MOType = 'S';

    SELECT  @BOMQty_J = SUM(ISNULL(BOMQty, 0))
    FROM    @TempMOItem
    WHERE   MOType = 'J';

    SELECT  @BOMQty_W = SUM(ISNULL(BOMQty, 0))
    FROM    @TempMOItem
    WHERE   MOType = 'W';

    SELECT  @Mat314 = SUM(ISNULL(BOMQty, 0))
    FROM    @TempMOItem
    WHERE   MOType = 'Mat314';

    SELECT  @Mat317 = SUM(ISNULL(BOMQty, 0))
    FROM    @TempMOItem
    WHERE   MOType = 'Mat317';

    IF ISNULL(@BOMQty_S, 0) <> 0 AND NOT EXISTS ( SELECT    1
                                                  FROM      dbo.Product(NOLOCK)
                                                  WHERE     prdname = ISNULL(@ProductName_S, '') )
    BEGIN 
        SET @I_ReturnMessage = 'S阶在系统中不存在：' + ISNULL(@ProductName_S, '');
        RETURN -1; 
    END; 

    IF ISNULL(@BOMQty_J, 0) <> 0 AND NOT EXISTS ( SELECT    1
                                                  FROM      dbo.Product(NOLOCK)
                                                  WHERE     prdname = ISNULL(@ProductName_J, '') )
    BEGIN 
        SET @I_ReturnMessage = 'J阶在系统中不存在：' + ISNULL(@ProductName_J, '');
        RETURN -1; 
    END; 

    IF ISNULL(@BOMQty_W, 0) <> 0 AND NOT EXISTS ( SELECT    1
                                                  FROM      dbo.Product(NOLOCK)
                                                  WHERE     prdname = ISNULL(@ProductName_W, '') )
    BEGIN 
        SET @I_ReturnMessage = 'W阶在系统中不存在：' + ISNULL(@ProductName_W, '');
        RETURN -1; 
    END; 



    SET @TotalPerson = ISNULL(@Prep1CoolingFin, 0) + ISNULL(@Prep2RemoteControl, 0) + ISNULL(@Prep3LEDLight, 0) + ISNULL(@Prep4BOSA,
                                                                                                        0) + ISNULL(@Prep5SwitchCap,
                                                                                                        0) + ISNULL(@Prep6Jumper,
                                                                                                        0) + ISNULL(@OnLine1Tape,
                                                                                                        0) + ISNULL(@OnLine2Split,
                                                                                                        0) + ISNULL(@OnLine3PackCase,
                                                                                                        0) + ISNULL(@OnLine4PlugIn,
                                                                                                        0) + ISNULL(@OnLine5PressComp,
                                                                                                        0) + ISNULL(@OnLine6RemoveCase,
                                                                                                        0) + ISNULL(@OnLine7FixBOSA,
                                                                                                        0) + ISNULL(@OnLine8Soldering,
                                                                                                        0) + ISNULL(@OnLine9AspectCheck,
                                                                                                        0) + ISNULL(@OnLine10AddGlue,
                                                                                                        0) + ISNULL(@OnLine11HighVol,
                                                                                                        0) + ISNULL(@OnLine12FirstTest,
                                                                                                        0) + ISNULL(@OnLine13FuncTest,
                                                                                                        0) + ISNULL(@OnLine14WriteMAC,
                                                                                                        0) + ISNULL(@OnLine15LoadTruck,
                                                                                                        0) + ISNULL(@OnLine16LineAssist,
                                                                                                        0) + ISNULL(@Aging1AgingTest,
                                                                                                        0) + ISNULL(@OffLine1WIFITest,
                                                                                                        0) + ISNULL(@OffLine2HandPress,
                                                                                                        0) + ISNULL(@OffLine3Other,
                                                                                                        0) + ISNULL(@Other1FixAntenna,
                                                                                                        0) + ISNULL(@Other2MoveCapacitor,
                                                                                                        0) + ISNULL(@Other3SKDPack,
                                                                                                        0);

    IF ISNULL(@TotalPerson, 0) = 0
    BEGIN 
        SET @I_ReturnMessage = '必须输入作业人数!';
        RETURN -1; 
    END; 

    IF ISNULL(@StdRhythm, 0) = 0 AND ISNULL(@OnLine4PlugIn, 0) <> 0
        SET @StdRhythm = @BOMQty * 1.0 * @CompRhythm / @PlugInPerson;


    SET @ManHour = @TotalPerson * @StdRhythm / @PerHour; 


	--排查对应机型是否有相关的钢网、工装夹具
    IF LEFT(@ProductName, 2) = '51'
    BEGIN 
        DECLARE @PCBProductId VARCHAR(50) = ''
        DECLARE @PCBProductName VARCHAR(50) = ''
        DECLARE @ToolGroupid CHAR(12) = ''
        DECLARE @ToolTypeName NVARCHAR(20) = ''
        DECLARE @JsonData NVARCHAR(MAX) = ''
        DECLARE @ReturnJson NVARCHAR(MAX) = ''

		--查询出PCB料号和对应的工具组别
        SELECT  @PCBProductId = c.ProductId, @PCBProductName = c.prdname, @ToolGroupid = c.ToolGroupid
        FROM    BOMRoot a ( NOLOCK )
        LEFT JOIN dbo.BOMItem b ( NOLOCK ) ON b.BOMId = a.DefaultBOMId
        LEFT JOIN dbo.Product c ( NOLOCK ) ON c.ProductId = b.ProductId
        WHERE   a.BOMName = @ProductName_S AND a.FactoryId = 'FAC10000000L' AND (
                                                 c.prdname LIKE '303%' OR c.prdname LIKE 'KG303%' OR c.prdname LIKE 'KV303%' OR c.prdname LIKE 'K303%'
                                               )

		--判断该PCB料号的工具组别里面的工具类型是否在工具列表里面都存在绑定，如果有未绑定的工具类型，则创建OA单流程0712


		--{
		--	"creator":"1001670",
		--	"workflowid":"29023",
		--	"isNextFlow":"1",
		--	"title":"123测试",
		--	"main":[
		--		{
		--		"config_shenqr":"1002950",
		--			"sqsl":"1000",
		--			"zjms":"套模",
		--			"lcly":"MES",
		--			"config_gcs":"1002950,1002951,1002952"
		--		}
		--	]
		--}
        DECLARE cursor1 CURSOR
        FOR
        SELECT  c.UserCodeName AS ToolTypeName
        FROM    dbo.ToolGroupItem a
        LEFT JOIN dbo.UserCode c ON a.ToolTypeid = c.UserCodeId
        WHERE   a.ToolGroupId = @ToolGroupid AND (
                                                   SELECT   COUNT(1)
                                                   FROM     dbo.ToolManage b
                                                   INNER JOIN dbo.ToolManageItem c ON b.ToolManageId = c.ToolManageID
                                                   WHERE    b.ProductId = @PCBProductId AND b.ToolTypeId = a.ToolTypeid
                                                 ) = 0

        OPEN cursor1;
        FETCH NEXT FROM cursor1 
		INTO @ToolTypeName
        WHILE @@FETCH_STATUS = 0
        BEGIN
		
            SET @JsonData = (
                              SELECT    @PCBProductName AS title, '29023' AS workflowid, '1' AS isNextFlow,
                                        '1' AS ifhead,
                                        (
                                          SELECT    CASE WHEN @ToolTypeName = '测试工装'
                                                         THEN IIF(LEFT(@PCBProductName, 3) = '303', '2007914,2006107,1001908', IIF(LEFT(@PCBProductName,
                                                                                                        3) IN ( 'KG303',
                                                                                                        'K303' ), '1002184,1002158,2041234,2000366,1001955,1001586', '2009063'))
                                                         WHEN @ToolTypeName = '高压工装'
                                                         THEN IIF(LEFT(@PCBProductName, 3) IN ( '303', 'KV303' ), '2009063', '1002184,1002158,2041234,2000366,1001955,1001586')
                                                         WHEN @ToolTypeName = '手压工装'
                                                         THEN IIF(LEFT(@PCBProductName, 3) = '303', '2007914,2006107,1001908', IIF(LEFT(@PCBProductName,
                                                                                                        3) IN ( 'KG303',
                                                                                                        'K303' ), '1002184,1002158,2041234,2000366,1001955,1001586', '2009063'))
                                                         WHEN @ToolTypeName = 'WFIF测试工装'
                                                         THEN IIF(LEFT(@PCBProductName, 3) = '303', '2007914,2006107,1001908', IIF(LEFT(@PCBProductName,
                                                                                                        3) IN ( 'KG303',
                                                                                                        'K303' ), '1002184,1002158,2041234,2000366,1001955,1001586', '2009063'))
                                                         WHEN @ToolTypeName = '分板夹具'
                                                         THEN IIF(LEFT(@PCBProductName, 3) IN ( '303', 'KV303' ), '1001460', '2090274,2080434')
                                                         WHEN @ToolTypeName = '套模'
                                                         THEN IIF(LEFT(@PCBProductName, 3) IN ( '303', 'KV303' ), '1001460', '2090274,2080434')
                                                         ELSE ''
                                                    END AS config_gcs, IIF(@ToolTypeName = '套模', '50', '1') AS sqsl,
                                                    'MES' AS lcly, '1001460' AS config_shenqr
                                        FOR
                                          JSON PATH
                                        ) AS [main]
                            FOR
                              JSON PATH ,
                                   WITHOUT_ARRAY_WRAPPER
                            )

            EXEC dbo.Interface_CallAPIService
                @I_ReturnMessage = @I_ReturnMessage OUTPUT , -- nvarchar(max)
                @SystemType = 1 ,                            -- int
                @Url = N'https://172.16.8.220:8021/api/system/oa/create_workflow' ,                                 -- nvarchar(max)
                @Auth = N'TOKEN' ,                                -- nvarchar(10)
                @DataSourceId = N'' ,                        -- nvarchar(10)
                @Json = @JsonData ,                                -- nvarchar(max)
                @ReqMethod = N'POST' ,                           -- nvarchar(10)
                @ReturnJson = @ReturnJson OUTPUT            -- nvarchar(max)
		

		
            FETCH NEXT FROM cursor1 
			INTO @ToolTypeName
        END;
        CLOSE cursor1;
        DEALLOCATE cursor1;



    END


    IF NOT EXISTS ( SELECT  ProcessRouteId
                    FROM    ProcessRoute
                    WHERE   ProcessRouteId = @I_PKId )
    BEGIN

        IF EXISTS ( SELECT  *
                    FROM    dbo.ProcessRoute
                    WHERE   ProductId = @ProductId )
        BEGIN 
            SET @I_ReturnMessage = '该料号已经有相应的工艺流程!';
            RETURN -1;
        END; 

        INSERT  INTO ProcessRoute ( ProcessRouteId, ProductId, ManHour, BOMQty, BOMQty_S, BOMQty_J, BOMQty_W, CKSELKZ,
                                    FactoryCode, KeyDate, CommUsedTo, CommStatus, ProcessStep, Workcenter, ControlKey,
                                    KText, BaseQty, CompRhythm, SMTCompRhythm, Mat314, Mat317, PlusQty, CompPrice,
                                    HourPrice, TranBoardTime, PlugInPerson, SMTPlugInPerson, TotalPerson, StdRhythm,
                                    PerHour, MiniBoard, Prep1CoolingFin, Prep2RemoteControl, Prep3LEDLight, Prep4BOSA,
                                    Prep5SwitchCap, Prep6Jumper, OnLine1Tape, OnLine2Split, OnLine3PackCase,
                                    OnLine4PlugIn, OnLine5PressComp, OnLine6RemoveCase, OnLine7FixBOSA, OnLine8Soldering,
                                    OnLine9AspectCheck, OnLine10AddGlue, OnLine11HighVol, OnLine12FirstTest,
                                    OnLine13FuncTest, OnLine14WriteMAC, OnLine15LoadTruck, OnLine16LineAssist,
                                    Aging1AgingTest, OffLine1WIFITest, OffLine2HandPress, OffLine3Other,
                                    Other1FixAntenna, Other2MoveCapacitor, Other3SKDPack, IsUpload, UploadDesc,
                                    UploadDate, ResourceId, CreateUser )
        VALUES  ( @I_PKId, @ProductId, ISNULL(@ManHour, 0), ISNULL(@BOMQty, 0), ISNULL(@BOMQty_S, 0),
                  ISNULL(@BOMQty_J, 0), ISNULL(@BOMQty_W, 0), ISNULL(@CKSELKZ, ''), ISNULL(@FactoryCode, '1000'),
                  ISNULL(@KeyDate, GETDATE()), ISNULL(@CommUsedTo, '1'), ISNULL(@CommStatus, '4'),
                  ISNULL(@ProcessStep, '0010'), ISNULL(@Workcenter, ''), ISNULL(@ControlKey, 'ZP10'), ISNULL(@KText, ''),
                  ISNULL(@BaseQty, 1), ISNULL(@CompRhythm, 3), ISNULL(@SMTCompRhythm, 1.2), ISNULL(@Mat314, 0),
                  ISNULL(@Mat317, 0), ISNULL(@PlusQty, 10), ISNULL(@CompPrice, 0.0025), ISNULL(@HourPrice, 25),
                  ISNULL(@TranBoardTime, 5), ISNULL(@PlugInPerson, 0), ISNULL(@SMTPlugInPerson, 1),
                  ISNULL(@TotalPerson, 0), ISNULL(@StdRhythm, 0), ISNULL(@PerHour, 3600), ISNULL(@MiniBoard, 0),
                  ISNULL(@Prep1CoolingFin, 0), ISNULL(@Prep2RemoteControl, 0), ISNULL(@Prep3LEDLight, 0),
                  ISNULL(@Prep4BOSA, 0), ISNULL(@Prep5SwitchCap, 0), ISNULL(@Prep6Jumper, 0), ISNULL(@OnLine1Tape, 0),
                  ISNULL(@OnLine2Split, 0), ISNULL(@OnLine3PackCase, 0), ISNULL(@OnLine4PlugIn, 0),
                  ISNULL(@OnLine5PressComp, 0), ISNULL(@OnLine6RemoveCase, 0), ISNULL(@OnLine7FixBOSA, 0),
                  ISNULL(@OnLine8Soldering, 0), ISNULL(@OnLine9AspectCheck, 0), ISNULL(@OnLine10AddGlue, 0),
                  ISNULL(@OnLine11HighVol, 0), ISNULL(@OnLine12FirstTest, 0), ISNULL(@OnLine13FuncTest, 0),
                  ISNULL(@OnLine14WriteMAC, 0), ISNULL(@OnLine15LoadTruck, 0), ISNULL(@OnLine16LineAssist, 0),
                  ISNULL(@Aging1AgingTest, 0), ISNULL(@OffLine1WIFITest, 0), ISNULL(@OffLine2HandPress, 0),
                  ISNULL(@OffLine3Other, 0), ISNULL(@Other1FixAntenna, 0), ISNULL(@Other2MoveCapacitor, 0),
                  ISNULL(@Other3SKDPack, 0), ISNULL(@IsUpload, 0), ISNULL(@UploadDesc, 0), ISNULL(@UploadDate, ''),
                  ISNULL(@I_ResourceId, ''), ISNULL(@I_OrBitUserId, '') );
 
        
        SET @I_IsNewRow = 1;		
        SET @ModifyType = 'Insert';
			--获取刚刚插入的记录
        EXEC SysGetTableFieldsCombine
            @ModifyObject ,
            @I_PKId ,
            @FieldsChanged OUTPUT;

    END;
    ELSE
    BEGIN
			--获更新前的记录
        EXEC SysGetTableFieldsCombine
            @ModifyObject ,
            @I_PKId ,
            @FieldsValueOld OUTPUT;

        UPDATE  ProcessRoute
        SET     ProductId = @ProductId, ManHour = ISNULL(@ManHour, 0), BOMQty = ISNULL(@BOMQty, 0),
                BOMQty_S = ISNULL(@BOMQty_S, 0), BOMQty_J = ISNULL(@BOMQty_J, 0), BOMQty_W = ISNULL(@BOMQty_W, 0),
                CKSELKZ = ISNULL(@CKSELKZ, ''), FactoryCode = ISNULL(@FactoryCode, '1000'),
                KeyDate = ISNULL(@KeyDate, GETDATE()), CommUsedTo = ISNULL(@CommUsedTo, '1'),
                CommStatus = ISNULL(@CommStatus, '4'), ProcessStep = ISNULL(@ProcessStep, '0010'),
                Workcenter = ISNULL(@Workcenter, ''), BaseQty = ISNULL(@BaseQty, 1), KText = ISNULL(@KText, ''),
                ControlKey = ISNULL(@ControlKey, 'ZP10'), CompRhythm = ISNULL(@CompRhythm, 3),
                SMTCompRhythm = ISNULL(@SMTCompRhythm, 1.2), Mat314 = ISNULL(@Mat314, 0), Mat317 = ISNULL(@Mat317, 0),
                PlusQty = ISNULL(@PlusQty, 10), CompPrice = ISNULL(@CompPrice, 0.0025),
                HourPrice = ISNULL(@HourPrice, 25), TranBoardTime = ISNULL(@TranBoardTime, 5),
                PlugInPerson = ISNULL(@PlugInPerson, 0), SMTPlugInPerson = ISNULL(@SMTPlugInPerson, 1),
                TotalPerson = ISNULL(@TotalPerson, 0), StdRhythm = ISNULL(@StdRhythm, 0),
                PerHour = ISNULL(@PerHour, 3600), MiniBoard = ISNULL(@MiniBoard, 0),
                Prep1CoolingFin = ISNULL(@Prep1CoolingFin, 0), Prep2RemoteControl = ISNULL(@Prep2RemoteControl, 0),
                Prep3LEDLight = ISNULL(@Prep3LEDLight, 0), Prep4BOSA = ISNULL(@Prep4BOSA, 0),
                Prep5SwitchCap = ISNULL(@Prep5SwitchCap, 0), Prep6Jumper = ISNULL(@Prep6Jumper, 0),
                OnLine1Tape = ISNULL(@OnLine1Tape, 0), OnLine2Split = ISNULL(@OnLine2Split, 0),
                OnLine3PackCase = ISNULL(@OnLine3PackCase, 0), OnLine4PlugIn = ISNULL(@OnLine4PlugIn, 0),
                OnLine5PressComp = ISNULL(@OnLine5PressComp, 0), OnLine6RemoveCase = ISNULL(@OnLine6RemoveCase, 0),
                OnLine7FixBOSA = ISNULL(@OnLine7FixBOSA, 0), OnLine8Soldering = ISNULL(@OnLine8Soldering, 0),
                OnLine9AspectCheck = ISNULL(@OnLine9AspectCheck, 0), OnLine10AddGlue = ISNULL(@OnLine10AddGlue, 0),
                OnLine11HighVol = ISNULL(@OnLine11HighVol, 0), OnLine12FirstTest = ISNULL(@OnLine12FirstTest, 0),
                OnLine13FuncTest = ISNULL(@OnLine13FuncTest, 0), OnLine14WriteMAC = ISNULL(@OnLine14WriteMAC, 0),
                OnLine15LoadTruck = ISNULL(@OnLine15LoadTruck, 0), OnLine16LineAssist = ISNULL(@OnLine16LineAssist, 0),
                Aging1AgingTest = ISNULL(@Aging1AgingTest, 0), OffLine1WIFITest = ISNULL(@OffLine1WIFITest, 0),
                OffLine2HandPress = ISNULL(@OffLine2HandPress, 0), OffLine3Other = ISNULL(@OffLine3Other, 0),
                Other1FixAntenna = ISNULL(@Other1FixAntenna, 0), Other2MoveCapacitor = ISNULL(@Other2MoveCapacitor, 0),
                Other3SKDPack = ISNULL(@Other3SKDPack, 0)
        WHERE   ProcessRouteId = @I_PKId;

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
    IF ISNULL(@Workflowid, '') <> ''
    BEGIN
        UPDATE  Product
        SET     WorkflowId = @Workflowid
        WHERE   ProductId = @ProductId;
    END;
	/*
		小板的识别方式就是511和513开头的组件品号，这类组件品号的计算方式就是BOM里的总点数 * 小板的系数就可以了，不需要区别什么314和317
	*/
    IF LEFT(@ProductName, 3) IN ( '511', '513', '523' )
    BEGIN 
        SET @ManHour_S = ( @BOMQty_S * @MiniBoard ) * @CompPrice / @HourPrice;
    END; 
    ELSE
    BEGIN 
        SET @ManHour_S = ( ( @Mat314 + @Mat317 ) * @PlusQty + @BOMQty_S - @Mat314 - @Mat317 ) * @CompPrice / @HourPrice;
    END; 
   
    PRINT @Mat314
    PRINT @Mat317
    PRINT @PlusQty
    PRINT @BOMQty_S
    PRINT @CompPrice
    PRINT @HourPrice

    SET @ManHour_J = ( @BOMQty_J * @SMTCompRhythm + @TranBoardTime ) / @SMTPlugInPerson / @PerHour;
    SET @ManHour_W = ( @BOMQty_W * @SMTCompRhythm + @TranBoardTime ) / @SMTPlugInPerson / @PerHour;

	--SELECT @BOMQty_J, @SMTCompRhythm, @TranBoardTime, @SMTPlugInPerson, @PerHour, @ManHour_J

    INSERT  INTO @TempProcessRouteItem ( ProcessRouteItemId, ProcessRouteId, MATNR, WERKS, ARBPL, STEUS, VGW01, BMSCH,
                                         VGW02, VGW03, CKSELKZ, KTEXT )
            SELECT  '' AS ProcessRouteItemId, @I_PKId AS ProcessRouteId, @ProductName AS MATNR, @FactoryCode AS WERKS,
                    @Workcenter AS ARBPL, @ControlKey AS STEUS, ManHour AS VGW01, BaseQty AS BMSCH, ManHour AS VGW02,
                    ManHour AS VGW03, CKSELKZ, KText
            FROM    ProcessRoute
            WHERE   ProcessRouteId = @I_PKId;

			SELECT @BOMQty_S
    IF ISNULL(@BOMQty_S, 0) > 0
    BEGIN 
        INSERT  INTO @TempProcessRouteItem ( ProcessRouteItemId, ProcessRouteId, MATNR, WERKS, ARBPL, STEUS, VGW01,
                                             BMSCH, VGW02, VGW03, CKSELKZ, KTEXT )
                SELECT  '' AS ProcessRouteItemId, @I_PKId AS ProcessRouteId, @ProductName_S AS MATNR,
                        @FactoryCode AS WERKS, @SMTWorkcenter AS ARBPL, @ControlKey AS STEUS, @ManHour_S AS VGW01,
                        @BaseQty AS BMSCH, @ManHour_S AS VGW02, @ManHour_S AS VGW03, ISNULL(@CKSELKZ, '') AS CKSELKZ,
                        ISNULL(@KText, '') AS KTEXT;
    END; 

    IF ISNULL(@BOMQty_J, 0) > 0
    BEGIN 
        INSERT  INTO @TempProcessRouteItem ( ProcessRouteItemId, ProcessRouteId, MATNR, WERKS, ARBPL, STEUS, VGW01,
                                             BMSCH, VGW02, VGW03, CKSELKZ, KTEXT )
                SELECT  '' AS ProcessRouteItemId, @I_PKId AS ProcessRouteId, @ProductName_J AS MATNR,
                        @FactoryCode AS WERKS, @SMTWorkcenter AS ARBPL, @ControlKey AS STEUS, @ManHour_J AS VGW01,
                        @BaseQty AS BMSCH, @ManHour_J AS VGW02, @ManHour_J AS VGW03, ISNULL(@CKSELKZ, '') AS CKSELKZ,
                        ISNULL(@KText, '') AS KTEXT;
	
    END; 

    IF ISNULL(@BOMQty_W, 0) > 0
    BEGIN 
        INSERT  INTO @TempProcessRouteItem ( ProcessRouteItemId, ProcessRouteId, MATNR, WERKS, ARBPL, STEUS, VGW01,
                                             BMSCH, VGW02, VGW03, CKSELKZ, KTEXT )
                SELECT  '' AS ProcessRouteItemId, @I_PKId AS ProcessRouteId, @ProductName_W AS MATNR,
                        @FactoryCode AS WERKS, @SMTWorkcenter AS ARBPL, @ControlKey AS STEUS, @ManHour_W AS VGW01,
                        @BaseQty AS BMSCH, @ManHour_W AS VGW02, @ManHour_W AS VGW03, ISNULL(@CKSELKZ, '') AS CKSELKZ,
                        ISNULL(@KText, '') AS KTEXT;
    END;

	SELECT * FROM @TempProcessRouteItem
	--RETURN 0

	-- 重新生成明细表里的数据
    BEGIN 
        SELECT  @IdQty = MAX(SeqId)
        FROM    @TempProcessRouteItem;

        INSERT  INTO @TempItemId ( SeqId, ProcessRouteItemId )
                EXEC dbo.SysGetBatchObjectPKId
                    @ObjectId = '' ,
                    @ObjectName = N'ProcessRouteItem' ,
                    @RowCount = @IdQty;
	
        UPDATE  a
        SET     a.ProcessRouteItemId = b.ProcessRouteItemId
        FROM    @TempProcessRouteItem a
        INNER JOIN @TempItemId b ON b.SeqId = a.SeqId;

		-- 如果明细表里已经有， 就直接删除
        IF EXISTS ( SELECT  *
                    FROM    @TempProcessRouteItem a
                    INNER JOIN dbo.ProcessRouteItem b ON b.ProcessRouteId = a.ProcessRouteId )
        BEGIN
            UPDATE  a
            SET     a.ProcessRouteItemId = c.ProcessRouteItemId
            FROM    dbo.ProcessRouteAccessories a
            INNER JOIN dbo.ProcessRouteItem b ON b.ProcessRouteItemId = a.ProcessRouteItemId
            INNER JOIN @TempProcessRouteItem c ON c.MATNR = b.MATNR;
			
            INSERT  INTO dbo.Temp_ProcessRouteItem ( ProcessRouteItemId, ProcessRouteId, MATNR, WERKS, ARBPL, STEUS,
                                                     VGW01, BMSCH, VGW02, VGW03, CKSELKZ, KTEXT, IsUpload, UploadDesc,
                                                     UploadDate, CreateUser, CreateDate )
                    SELECT  ProcessRouteItemId, ProcessRouteId, MATNR, WERKS, ARBPL, STEUS, VGW01, BMSCH, VGW02, VGW03,
                            CKSELKZ, KTEXT, IsUpload, UploadDesc, UploadDate, CreateUser, CreateDate
                    FROM    dbo.ProcessRouteItem
                    WHERE   ProcessRouteId = @I_PKId;
					
            DELETE  FROM dbo.ProcessRouteItem
            WHERE   ProcessRouteId = @I_PKId;
 
        END;
        ELSE
        BEGIN
            DECLARE cursor1 CURSOR
            FOR
            SELECT DISTINCT
                    a.ProcessRouteItemId
            FROM    @TempItemId a;
            OPEN cursor1;
            FETCH NEXT FROM cursor1
			INTO @ProcessRouteItemId;
            WHILE @@FETCH_STATUS = 0
            BEGIN 
                INSERT  INTO @TempProcessRouteAccessories ( ProcessRouteAccessoriesId, dbo.ProcessRouteItemId, ProductId,
                                                            BOMQty )
                        SELECT  '' AS ProcessRouteAccessoriesId, @ProcessRouteItemId AS ProcessRouteItemId, b.ProductId,
                                b.QtyPack AS BOMQty
                        FROM    dbo.BOMRoot a
                        LEFT JOIN dbo.BOMItem b ON b.BOMId = a.DefaultBOMId
                        LEFT JOIN dbo.Product c ON c.ProductId = b.ProductId
                        LEFT JOIN dbo.ProcessRouteItem d ON d.MATNR = a.BOMName
                        WHERE   d.ProcessRouteItemId = @ProcessRouteItemId AND a.FactoryId = 'FAC10000000L' AND (
                                                                                 LEFT(c.prdname, 2) = '60' OR LEFT(c.prdname,
                                                                                                        4) = 'KG60' OR c.prdname LIKE '%32606000005' OR LEFT(c.prdname,
                                                                                                        4) = 'KV60'
                                                                               );


                FETCH NEXT FROM cursor1 
				INTO @ProcessRouteItemId;
            END;
            CLOSE cursor1;
            DEALLOCATE cursor1; 

            SELECT  @AcessIdQty = MAX(SeqId)
            FROM    @TempProcessRouteAccessories;

            INSERT  INTO @TempAccessoriesId ( SeqId, ProcessRouteAccessoriesId )
                    EXEC dbo.SysGetBatchObjectPKId
                        @ObjectId = '' ,
                        @ObjectName = N'ProcessRouteAccessories' ,
                        @RowCount = @AcessIdQty;
	
            UPDATE  a
            SET     a.ProcessRouteAccessoriesId = b.ProcessRouteAccessoriesId
            FROM    @TempProcessRouteAccessories a
            INNER JOIN @TempAccessoriesId b ON b.SeqId = a.SeqId;

            INSERT  INTO dbo.ProcessRouteAccessories ( ProcessRouteAccessoriesId, ProcessRouteItemId, ProductId, BOMQty,
                                                       CreateDate, CreateUserId )
                    SELECT  ProcessRouteAccessoriesId, ProcessRouteItemId, ProductId, BOMQty, GETDATE() AS CreateDate,
                            @I_OrBitUserId AS CreateUser
                    FROM    @TempProcessRouteAccessories;
        END;

        IF RIGHT(@ProductName, 1) = 'C' --AND LEFT(@ProductName,1)='514C5507M01C'
        BEGIN
            UPDATE  @TempProcessRouteItem
            SET     VGW01 = IIF(LEFT(RIGHT(MATNR, 4), 1) IN ( 'S', 'J', 'W' ), 0.001, VGW01),
                    VGW02 = IIF(LEFT(RIGHT(MATNR, 4), 1) IN ( 'S', 'J', 'W' ), 0.001, VGW02),
                    VGW03 = IIF(LEFT(RIGHT(MATNR, 4), 1) IN ( 'S', 'J', 'W' ), 0.001, VGW03)
        END

        INSERT  INTO dbo.ProcessRouteItem ( ProcessRouteItemId, ProcessRouteId, MATNR, WERKS, ARBPL, STEUS, VGW01, BMSCH,
                                            VGW02, VGW03, CKSELKZ, KTEXT, IsUpload, UploadDesc, UploadDate, CreateUser,
                                            CreateDate )
                SELECT  ProcessRouteItemId, ProcessRouteId, MATNR, WERKS, ARBPL, STEUS, VGW01, BMSCH, VGW02, VGW03,
                        CKSELKZ, KTEXT, 0 AS IsUpload, '' AS UploadDesc, '' AS UploadDate, @I_OrBitUserId AS CreateUser,
                        GETDATE() AS CreateDate
                FROM    @TempProcessRouteItem;

    END;


	---- 如果明细表里已经有， 就直接删除
 --   IF EXISTS ( SELECT  *
 --               FROM    @TempProcessRouteItem a
 --               INNER JOIN dbo.ProcessRouteItem b ON b.ProcessRouteId = a.ProcessRouteId )
 --   BEGIN 		
 --       DELETE  FROM dbo.ProcessRouteItem
 --       WHERE   ProcessRouteId = @I_PKId;
      
 --   END;

	---- 重新生成明细表里的数据
 --   BEGIN 
 --       SELECT  @IdQty = MAX(SeqId)
 --       FROM    @TempProcessRouteItem;

 --       INSERT  INTO @TempItemId ( SeqId, ProcessRouteItemId )
 --               EXEC dbo.SysGetBatchObjectPKId
 --                   @ObjectId = '' ,
 --                   @ObjectName = N'ProcessRouteItem' ,
 --                   @RowCount = @IdQty;
	
 --       UPDATE  a
 --       SET     a.ProcessRouteItemId = b.ProcessRouteItemId
 --       FROM    @TempProcessRouteItem a
 --       INNER JOIN @TempItemId b ON b.SeqId = a.SeqId;

 --       INSERT  INTO dbo.ProcessRouteItem ( ProcessRouteItemId, ProcessRouteId, MATNR, WERKS, ARBPL, STEUS, VGW01, BMSCH,
 --                                           VGW02, VGW03, CKSELKZ, KTEXT, IsUpload, UploadDesc, UploadDate, CreateUser,
 --                                           CreateDate )
 --               SELECT  ProcessRouteItemId, ProcessRouteId, MATNR, WERKS, ARBPL, STEUS, VGW01, BMSCH, VGW02, VGW03,
 --                       CKSELKZ, KTEXT, 0 AS IsUpload, '' AS UploadDesc, '' AS UploadDate, @I_OrBitUserId AS CreateUser,
 --                       GETDATE() AS CreateDate
 --               FROM    @TempProcessRouteItem;
 --   END;

    --ELSE
    --BEGIN 
    --    UPDATE  b
    --    SET     b.ARBPL = a.ARBPL, b.VGW01 = a.VGW01, b.BMSCH = a.BMSCH, b.VGW02 = a.VGW02, b.VGW03 = a.VGW03,
    --            b.CKSELKZ = a.CKSELKZ, b.KTEXT = a.KTEXT
    --    FROM    @TempProcessRouteItem a
    --    INNER JOIN dbo.ProcessRouteItem b ON b.ProcessRouteId = a.ProcessRouteId AND b.MATNR = a.MATNR; 
    --END; 
	
	--  自动审核
    EXEC dbo.ProcessRouteCheckDoMethod
        @I_Sender = N'' , -- nvarchar(200)
        @I_ReturnMessage = N'' , -- nvarchar(max)
        @I_ExceptionFieldName = N'' , -- nvarchar(100)
        @I_LanguageId = '' , -- char(1)
        @I_PlugInCommand = '' , -- varchar(5)
        @I_OrBitUserId = @I_OrBitUserId , -- char(12)
        @I_OrBitUserName = N'' , -- nvarchar(100)
        @I_ResourceId = @I_ResourceId , -- char(12)
        @I_ResourceName = N'' , -- nvarchar(100)
        @I_PKid = '' , -- char(12)
        @I_ParentPKId = @I_PKid , -- char(12)
        @I_Parameter = N''; -- nvarchar(100)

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







































