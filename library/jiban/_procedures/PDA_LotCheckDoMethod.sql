
CREATE PROCEDURE [dbo].[PDA_LotCheckDoMethod]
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
    @PersonNumber NVARCHAR(30) = '' , --员工工号
    @PersonName NVARCHAR(30) = '' ,  --员工姓名
    @ScanNumber NVARCHAR(50) = '' ,  --扫描条码
    @ScanQty INT = 0 ,               --扫描数量
    @ProductName NVARCHAR(50) = '' ,
    @MOName NVARCHAR(50) = '' ,
    @MachineModel NVARCHAR(50) = '' ,
    @ScanSN NVARCHAR(200) = '' ,
    @MachineNumber NVARCHAR(50) = '' ,
    @SlotNO NVARCHAR(50) = '' ,
    @Side VARCHAR(2) = '' ,
    @WorkcenterName NVARCHAR(50) = '' ,
    @MOid_Workid_Machid VARCHAR(MAX) = '' ,
    @AIIsW BIT = 0
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    DECLARE @Enter NVARCHAR(50);
    DECLARE @Workcenter_MachineId CHAR(12)= '';
    DECLARE @VendorId CHAR(12);               --厂商ID
    DECLARE @ProductionLotNO NVARCHAR(50);    --生产批次
    DECLARE @MLotId CHAR(12);
    DECLARE @MLotSN NVARCHAR(50);
    DECLARE @MLotStatus CHAR(1);
    DECLARE @MLotQty DECIMAL(18, 4);
    DECLARE @MProductId CHAR(12);
    DECLARE @MProductName VARCHAR(50);
    DECLARE @ILotSN NVARCHAR(50)= '';
    DECLARE @ProductId CHAR(12)= '';
    DECLARE @MOId CHAR(12)= '';
    DECLARE @WorkcenterId CHAR(12)= '';
    DECLARE @MWorkcenterId CHAR(12)= '';
    DECLARE @DIPQCCheckId CHAR(12)= '';
    DECLARE @MMachineModel NVARCHAR(50)= '';
    DECLARE @iscancle BIT;
    DECLARE @SMTMountId CHAR(12)= '';
    DECLARE @SMTMountItemId CHAR(12)= '';
    DECLARE @SProductId CHAR(12)= '';
    DECLARE @SProductName VARCHAR(50)= '';
    DECLARE @ProductDescription NVARCHAR(50)= '';
    DECLARE @sqlstr NVARCHAR(100) = '';
    DECLARE @MOProductName VARCHAR(50) = '';

	DECLARE @MLotType CHAR(1) = '';

    IF @I_Sender = 'Tab'
    BEGIN
        SELECT  @MachineNumber AS MachineNumber, @SlotNO AS SlotNO, @MOName AS MOName, @Side AS Side, '' AS ProductName;
        SET @I_ExceptionFieldName = 'SlotNO';
        RETURN 0;
    END;

    CREATE TABLE #TempProduct
        (
          ProductId CHAR(12) ,
          ProductName VARCHAR(50)
        );

    IF @I_Sender = 'MachineNumberShow'
    BEGIN
        SELECT TOP 1
                @MOName = RIGHT(b.MOName, 10), @Side = a.Side
        FROM    dbo.MOLotOnRecord a ( NOLOCK )
        LEFT JOIN dbo.MO b ( NOLOCK ) ON a.MOId = b.MOId
        WHERE   a.CreateDate > GETDATE() - 1 AND a.MachineNumber = @MachineNumber
        ORDER BY a.CreateDate DESC;

        SELECT  @MOName AS MOName, @Side AS Side;

        RETURN 0;
    END;

    IF NOT EXISTS ( SELECT  1
                    FROM    dbo.PersonInfo(NOLOCK)
                    WHERE   PersonNumber = @PersonNumber )
    BEGIN
        SELECT  '' AS PersonNumber;
        SET @I_ReturnMessage = 'ServerMessage:工号[' + ISNULL(@PersonNumber, '') + ']无效，请输入有效操作员工号！';
        SET @I_ExceptionFieldName = 'PersonNumber';
        RETURN -1;
    END; 

    IF NOT EXISTS ( SELECT  1
                    FROM    dbo.MO(NOLOCK)
                    WHERE   MOName = '00' + @MOName )
    BEGIN
        SELECT  '' AS MOName;
        SET @I_ReturnMessage = 'ServerMessage:输入有效工单号！请检查';
        SET @I_ExceptionFieldName = 'MOName';
        RETURN -1;
    END; 



	--获取工作中心编号
    SELECT  @MMachineModel = MachineModel, @WorkcenterId = WorkcenterId
    FROM    dbo.Workcenter_Machine WITH ( NOLOCK )
    WHERE   MachineNumber = @MachineNumber;

	--获取物料规格
    SELECT  @ProductDescription = ProductDescription
    FROM    dbo.Product WITH ( NOLOCK )
    WHERE   prdname = @ProductName;

   
    SELECT  @MOId = a.MOId, @ProductId = a.ProductId, @MOProductName = b.prdname
    FROM    MO a WITH ( NOLOCK )
    INNER JOIN Product b WITH ( NOLOCK ) ON a.ProductId = b.ProductId
    WHERE   a.MOName = '00' + @MOName;
   
    IF @AIIsW = 1 AND (
                        LEFT(RIGHT(@MOProductName, 3), 1) = 'J' OR LEFT(RIGHT(@MOProductName, 4), 1) = 'J'
                      )
    BEGIN
        IF LEFT(RIGHT(@MOProductName, 3), 1) = 'J'
            SET @MOProductName = STUFF(@MOProductName, LEN(@MOProductName) - 2, 1, 'W');
        IF LEFT(RIGHT(@MOProductName, 4), 1) = 'J'
            SET @MOProductName = STUFF(@MOProductName, LEN(@MOProductName) - 3, 1, 'W');
    	
        SELECT  @ProductId = ProductId
        FROM    Product WITH ( NOLOCK )
        WHERE   prdname = @MOProductName;	    	
    END;



    /*SELECT  @MOId = MOId, @ProductId = ProductId
    FROM    MO WITH ( NOLOCK )
    WHERE   MOName = '00' + @MOName;*/


    --IF @I_Sender = 'SlotNOShow'
    --BEGIN
    --    SELECT  @SMTMountId AS MOid_Workid_Machid;
    --    SET @I_ExceptionFieldName = 'SlotNO';
    --    RETURN 0;
    --END; 


    SELECT  @SMTMountId = a.SMTMountId
    FROM    dbo.SMTMount a WITH ( NOLOCK )
    WHERE   a.ProductId = @ProductId AND a.MachineModel = @MMachineModel AND a.Side = @Side AND a.MOId = @MOId AND a.IsActivity = 1;

    IF ISNULL(@SMTMountId, '') = ''
    BEGIN 
        SELECT  @SMTMountId = a.SMTMountId
        FROM    dbo.SMTMount a WITH ( NOLOCK )
        WHERE   a.ProductId = @ProductId AND a.MachineModel = @MMachineModel AND a.Side = @Side AND ISNULL(a.MOId, '') = '' AND a.IsActivity = 1;
    END; 

    PRINT '333';

    IF ISNULL(@SMTMountId, '') = ''
    BEGIN
        SELECT  '' AS MachineNumber;
        SET @I_ReturnMessage = 'ServerMessage:没找到机型 [' + @MachineNumber + '] 工单 [' + @MOName + ']对应的料站表，请检查!';
        SET @I_ExceptionFieldName = 'MachineNumber';
        RETURN -1;
    END; 

    DECLARE @SSlotNO NVARCHAR(50) = ''; 
	--检查槽位号是否存在

    IF EXISTS ( SELECT TOP 1
                        SMTMountItemId
                FROM    SMTMountItem WITH ( NOLOCK )
                WHERE   SMTMountId = @SMTMountId AND SLotNO = @SlotNO )
    BEGIN
        SELECT TOP 1
                @SSlotNO = SLotNO
        FROM    SMTMountItem WITH ( NOLOCK )
        WHERE   SMTMountId = @SMTMountId AND SLotNO = @SlotNO;	 
    END;	
			

		

			PRINT '@SSlotNO '

				PRINT  @SSlotNO

			--检查料站表明细是否作了站位转换
    IF ISNULL(@SSlotNO, '') = ''
    BEGIN
        SELECT TOP 1
                @SSlotNO = SLotNO
        FROM    SMTMountItem WITH ( NOLOCK )
        WHERE   SMTMountId = @SMTMountId AND ContrastSLotNO = @SlotNO; 
    END;

		

			--检查是否使用了对照站位，是，则找到对应的站位			
    IF ISNULL(@SSlotNO, '') = ''
    BEGIN	 
        SELECT TOP 1
                @SSlotNO = SLotNO
        FROM    Machine_SLotNO (NOLOCK)
        WHERE   Workcenter_MachineId IN ( SELECT    Workcenter_MachineId
                                          FROM      dbo.Workcenter_Machine (NOLOCK)
                                          WHERE     MachineModel = @MMachineModel ) AND ContrastSLotNO = @SlotNO;	
    END;

			--检查槽位号是否存在
    IF ISNULL(@SSlotNO, '') = ''
    BEGIN
        SELECT  '' AS ScanSN, '' AS SLotNO;
        SET @I_ReturnMessage = 'ServerMessage:扫描的站位[' + @SlotNO + '] 无效!';
        SET @I_ExceptionFieldName = 'SlotNO';
        RETURN -1;
    END;

    SET @SSlotNO = RTRIM(@SSlotNO);

    --IF ISNULL(@SlotNO, '') = ''
    --BEGIN
    --    SET @I_ReturnMessage = 'ServerMessage:站位 [' + @SlotNO + ']为空，请检查!';
    --    SET @I_ExceptionFieldName = 'SlotNO';
    --    RETURN -1;
    --END; 


--如果料站表工单为空，则根据机器，料号，站位筛选
    SELECT  @SMTMountItemId = b.SMTMountItemId, @SProductId = b.ProductId, @SProductName = p.prdname
    FROM    dbo.SMTMount a WITH ( NOLOCK )
    INNER JOIN dbo.SMTMountItem b WITH ( NOLOCK ) ON a.SMTMountId = b.SMTMountId
    LEFT JOIN dbo.Product p WITH ( NOLOCK ) ON p.ProductId = b.ProductId
    WHERE   a.ProductId = @ProductId AND a.MachineModel = @MMachineModel AND a.Side = @Side AND a.MOId = @MOId AND b.SLotNO = @SSlotNO AND a.IsActivity = 1;

    IF ISNULL(@SMTMountItemId, '') = ''
    BEGIN 
        SELECT  @SMTMountItemId = b.SMTMountItemId, @SProductId = b.ProductId, @SProductName = p.prdname
        FROM    dbo.SMTMount a WITH ( NOLOCK )
        INNER JOIN dbo.SMTMountItem b WITH ( NOLOCK ) ON a.SMTMountId = b.SMTMountId
        LEFT JOIN dbo.Product p WITH ( NOLOCK ) ON p.ProductId = b.ProductId
        WHERE   a.ProductId = @ProductId AND a.MachineModel = @MMachineModel AND a.Side = @Side AND ISNULL(a.MOId, '') = '' AND b.SLotNO = @SSlotNO AND a.IsActivity = 1;
    END; 

    --SELECT  @SMTMountItemId = t.SMTMountItemId, @SProductId = t.ProductId, @SProductName = t.prdname
    --FROM    (
    --          SELECT    a.SMTMountItemId, a.ProductId, a.prdname
    --          FROM      [dbo].[SMTTest] a
    --          WHERE     a.ProductId = @ProductId AND a.MachineModel = @MMachineModel AND a.Side = @Side AND a.MOId = @MOId AND a.SLotNO = @SlotNO AND a.IsActivity = 1
    --          UNION ALL
    --          SELECT    a.SMTMountItemId, a.ProductId, a.prdname
    --          FROM      [dbo].[SMTTest] a
    --          WHERE     a.ProductId = @ProductId AND a.MachineModel = @MMachineModel AND a.Side = @Side AND ISNULL(a.MOId,
    --                                                                                                    '') = '' AND a.SLotNO = @SlotNO AND a.IsActivity = 1
    --        ) t;

    IF ISNULL(@SMTMountItemId, '') = ''
    BEGIN
        SELECT  '' AS SMTMountItemId, '' AS SlotNO;
        SET @I_ReturnMessage = 'ServerMessage:没找到站位 [' + @SSlotNO + '] 机型 [' + @MachineNumber + '] 工单 [' + @MOName + ']对应的料站表，请检查!';
        SET @I_ExceptionFieldName = 'SlotNO';
        RETURN -1;
    END; 

    INSERT  INTO #TempProduct ( ProductId, ProductName )
    VALUES  ( ISNULL(@SProductId, ''), ISNULL(@SProductName, '') );

	--是否有替换料
    IF EXISTS ( SELECT TOP 1
                        ProductId
                FROM    dbo.SMTMountItemReplace WITH ( NOLOCK )
                WHERE   SMTMountItemId = @SMTMountItemId )
    BEGIN
        INSERT  INTO #TempProduct ( ProductId, ProductName )
                SELECT  a.ProductId, p.prdname
                FROM    dbo.SMTMountItemReplace a WITH ( NOLOCK )
                LEFT JOIN dbo.Product p ON p.ProductId = a.ProductId
                WHERE   SMTMountItemId = @SMTMountItemId;
    END;



    IF @I_Sender = 'ProductShow'
    BEGIN
        SELECT  @sqlstr = @SMTMountItemId + @MOName;
        SELECT  @sqlstr AS SMTMountItemId;
        SET @I_ExceptionFieldName = 'ProductName';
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
	 
    IF EXISTS ( SELECT  1
                FROM    dbo.WW_RMInventory
                WHERE   LotSN = @ScanSN )
        SET @MLotType = 'R';
    ELSE
        SET @MLotType = 'B';

    IF @MLotType <> 'R'
    BEGIN
        SELECT  '' AS ScanSN; --,'' AS SLotNO
        SET @I_ReturnMessage = 'ServerMessage:[' + @ScanSN + '] 非物料批号，请重新扫描站位!';
        SET @I_ExceptionFieldName = 'ScanSN';
        RETURN -1;
    END;

		--Lot 是否存在
    IF NOT EXISTS ( SELECT TOP 1
                            WWId
                    FROM    WW_RMInventory WITH ( NOLOCK )
                    WHERE   LotSN = @ScanSN )
    BEGIN

        SELECT  '' AS SLotNO, '' AS ScanSN;
        SET @I_ReturnMessage = 'ServerMessage:物料批号 [' + @ScanSN + '] 不存在，请重新扫描站位!';
        SET @I_ExceptionFieldName = 'ScanSN';
        RETURN -1;

    END;

		--获取发料表数据
    SELECT TOP 1
            @MLotSN = WW.LotSN, @MLotStatus = WW.LotStatus, @MLotQty = WW.LotQty, @MProductId = WW.ProductId,
            @MProductName = p.prdname, @iscancle = WW.IsCancel
    FROM    WW_RMInventory WW WITH ( NOLOCK )
    LEFT JOIN dbo.Product p ON p.ProductId = WW.ProductId
    WHERE   LotSN = @ScanSN; 

		--物料批号是否存在
    IF @iscancle <> 0
    BEGIN
        SELECT  '' AS SLOtNO, '' AS ScanSN;
        SET @I_ReturnMessage = 'ServerMessage:物料批号 [' + @MLotSN + '] 无效，请重新扫描站位!';
        SET @I_ExceptionFieldName = 'ScanSN';
        RETURN -1;
    END;
		
		--如果没有上料记录，就报错
    IF NOT EXISTS ( SELECT  1
                    FROM    dbo.MOLotOnRecord WITH ( NOLOCK )
                    WHERE   LotSN = @ScanSN )
    BEGIN 
        SELECT  '' AS SLotNO, '' AS ScanSN;
        SET @I_ReturnMessage = 'ServerMessage:物料[' + @ScanSN + '] ，没有上料记录, 检查不通过！';
        SET @I_ExceptionFieldName = 'ScanSN';
        RETURN -1;
	
    END;
    PRINT '333';
	--获取物料批号信息
    IF EXISTS ( SELECT  ProductId
                FROM    #TempProduct
                WHERE   ProductName = @MProductName ) AND @MProductName = @ProductName
    BEGIN
        PRINT '333';

        EXEC SysGetObjectPKId
            '' ,
            'DIPQCCheck' ,
            @DIPQCCheckId OUTPUT; --申请主键
        INSERT  INTO DIPQCCheck ( DIPQCCheckId, MOId, LotSN, ProductId, MachineNumber, SLotNO, WorkcenterId, QCCheckFlag,
                                  QCCheckUser, QCCheckDate )
        VALUES  ( @DIPQCCheckId, @MOId, @MLotSN, @MProductId, @MachineNumber, @SSlotNO, @WorkcenterId, 1, @PersonNumber,
                  GETDATE() );

	--更新列表
        UPDATE  MOLotOnRecord
        SET     QCCheckFlag = 1, QCCheckUser = @PersonNumber, QCCheckDate = GETDATE()
        WHERE   LotSN = @ScanSN AND SLotNO = @SSlotNO;

        SELECT TOP 1
                @SlotNO = ISNULL(a.SLotNO, '')
        FROM    MOLotOnRecord a WITH ( NOLOCK )
        LEFT JOIN SMTOnLineVerify b WITH ( NOLOCK ) ON a.LotSN = b.LotSN AND b.CreateDate > CONVERT(VARCHAR(10), GETDATE(), 120)
        LEFT JOIN dbo.MO c WITH ( NOLOCK ) ON a.MOId = c.MOId
        WHERE   a.CreateDate > CONVERT(VARCHAR(10), GETDATE() - 1, 120) --AND a.CreateDate > '2020-09-03 14:30:00' 
                AND a.MOId = @MOId AND ISNULL(QCCheckFlag, 0) = 0 AND b.SMTOnLineVerifyId IS NULL AND a.MachineNumber = @MachineNumber AND a.MachineNumber IS NOT NULL
		--AND DATEDIFF(MINUTE,a.CreateDate,GETDATE()) > 30 
                AND DATEDIFF(MINUTE, a.CreateDate, GETDATE()) < 120
        ORDER BY DATEDIFF(MINUTE, a.CreateDate, GETDATE()) DESC;

        SELECT  '' AS ScanSN;

		-- 检查是否为电容/电阻类（2026-11-06 V2：白名单增加 陶瓷电容/钽电容/电解电容，覆盖捷豹「大容量陶瓷电容(...)」类描述）
		-- 2026-11-12 V3：白名单再增加 片式厚膜电阻器/厚膜电阻/片式电阻，覆盖捷豹 K7JB、K7D6 系列
		--（描述形如「片式厚膜电阻器-0.05W-10000ohm-+/-1%-0201」，原 6 个关键字全部命不中，整段被跳过）
        IF CHARINDEX('贴片电容', @ProductDescription) > 0 OR CHARINDEX('陶瓷电容', @ProductDescription) > 0 OR CHARINDEX('钽电容',
                                                                                                        @ProductDescription) > 0 OR CHARINDEX('电解电容',
                                                                                                        @ProductDescription) > 0 OR CHARINDEX('贴片电阻', @ProductDescription) > 0 OR CHARINDEX('贴片排阻',
                                                                                                        @ProductDescription) > 0 OR CHARINDEX('片式厚膜电阻器', @ProductDescription) > 0 OR CHARINDEX('厚膜电阻',
                                                                                                        @ProductDescription) > 0 OR CHARINDEX('片式电阻', @ProductDescription) > 0
        BEGIN
				--误差值定义
            DECLARE @Lower VARCHAR(20);
            DECLARE @Upper VARCHAR(20);
            DECLARE @Specification NVARCHAR(20);
            DECLARE @ErrorValue NVARCHAR(20);
            DECLARE @unit CHAR(8);

				--获取误差值
            IF EXISTS ( SELECT  1
                        FROM    dbo.Capacity
                        WHERE   ProductName = @ProductName )
            BEGIN
                SELECT  @Lower = c.Lower, @Upper = c.Upper, @ErrorValue = c.ErrorValue, @Specification = c.Specification
                FROM    dbo.Capacity c
                WHERE   c.ProductName = @ProductName;

				-- 查询单位
                SELECT  @unit = CASE WHEN PATINDEX('%PF%', Description) > 0 THEN 'PF'
                                     WHEN PATINDEX('%KΩ%', Description) > 0 THEN 'KΩ'
                                     WHEN PATINDEX('%MΩ%', @ProductDescription) > 0 THEN 'MΩ'
                                     WHEN PATINDEX('%Ω%', Description) > 0 THEN 'Ω'
                                     WHEN PATINDEX('%uF%', Description) > 0 THEN 'uF'
                                     WHEN PATINDEX('%nF%', Description) > 0 THEN 'nF'
                                     WHEN PATINDEX('%μF%', Description) > 0 THEN 'μF'
                                     WHEN PATINDEX('%pF%', Description) > 0 THEN 'pF'
                                     ELSE NULL
                                END
                FROM    Capacity c
                WHERE   c.ProductName = @ProductName;
                PRINT '444';
                SET @I_ReturnMessage = 'ServerMessage:核对正确！站位：[' + @SSlotNO + '],物料规格:' + @ProductDescription + ' ' + '规格是:' + @Specification + @unit + ',误差是:' + @ErrorValue + @unit + ',上限是:' + @Upper + @unit + ',下限是:' + @Lower + @unit + ',!请继续核对下一站位[' + @SlotNO + ']';
                RETURN 0;
            END;
            ELSE
            BEGIN
                DECLARE @Number NVARCHAR(20);
                DECLARE @Result NVARCHAR(10);
                DECLARE @Error NVARCHAR(20);
                DECLARE @upValue NVARCHAR(20);
                DECLARE @lowValue NVARCHAR(20);
                DECLARE @OriginalError NVARCHAR(20); -- 保存带百分号的误差
                DECLARE @Temp NVARCHAR(20);--Z类型临时存储
                DECLARE @Temp2 NVARCHAR(20);--Z类型临时存储

				--获取单位
                SELECT  @unit = CASE WHEN PATINDEX('%PF%', @ProductDescription) > 0 THEN 'PF'
                                     WHEN PATINDEX('%KΩ%', @ProductDescription) > 0 THEN 'KΩ'
                                     WHEN PATINDEX('%MΩ%', @ProductDescription) > 0 THEN 'MΩ'
                                     WHEN PATINDEX('%Ω%', @ProductDescription) > 0 THEN 'Ω'
                                     WHEN PATINDEX('%uF%', @ProductDescription) > 0 THEN 'uF'
                                     WHEN PATINDEX('%nF%', @ProductDescription) > 0 THEN 'nF'
                                     WHEN PATINDEX('%μF%', @ProductDescription) > 0 THEN 'μF'
                                     WHEN PATINDEX('%pF%', @ProductDescription) > 0 THEN 'pF'
                                     WHEN PATINDEX('%K%', @ProductDescription) > 0 THEN 'K'
                                     ELSE ''
                                END;

				-- 获取数值部分
                SELECT  @Number = CASE WHEN PATINDEX('%[0-9.]%[0-9.]%', @ProductDescription) > 0
                                       THEN CAST(LEFT(SUBSTRING(@ProductDescription,
                                                                PATINDEX('%[0-9.]%[0-9.]%', @ProductDescription), 20),
                                                      PATINDEX('%[^0-9.]%',
                                                               SUBSTRING(@ProductDescription,
                                                                         PATINDEX('%[0-9.]%[0-9.]%', @ProductDescription),
                                                                         20) + ' ') - 1) AS FLOAT)
                                       ELSE NULL
                                  END;

				-- ===== 2026-11-06 V2 修正：捷豹BOM公差为直写百分数（+/-20%、±10%、+-10%），优先于字母误差代码 =====
                -- 公称值取「紧贴单位左侧的数字」；单位命中优先级 nF > uF > pF > KΩ > MΩ > Ω
                -- （nF 优先，避免取到 "(>=1uf)" 区间限定词；同一单位取最后一次出现，兼顾 "(>=1uf)...470uF" 形态。
                --  CI 排序规则下 mΩ 与 MΩ 不区分，故只列 MΩ。未命中则落入下方原字母误差代码逻辑，行为不变。）
                DECLARE @pctFrom INT, @pctStr NVARCHAR(30);
                DECLARE @dgPos INT, @tokScan INT, @numSeg NVARCHAR(60), @numRev NVARCHAR(60), @numStop INT, @numStr NVARCHAR(50);
                -- 2026-11-12 V3：@scanDesc 由 NVARCHAR(50) 放宽到 NVARCHAR(200)。
                --  原 50 字符对「片式厚膜电阻器-0.0625W-180000ohm-+/-1%-0402-多元化 防硫化」这类
                --  44~60 字符的描述会截断，截到单位之后解析即失败；只放宽长度，不改变任何取值逻辑。
                DECLARE @scanDesc NVARCHAR(200) = @ProductDescription;
                DECLARE @ohmUnit NVARCHAR(4) = NULL; -- 2026-11-12 V3：ohm 系列单位临时变量
                DECLARE @hasPct BIT = 0;    -- 2026-12-08 V4：是否命中直写百分数公差

				-- 1) 定位直接百分数公差
                SET @pctFrom = CASE WHEN PATINDEX(N'%[+]/-%', @scanDesc) > 0 THEN PATINDEX(N'%[+]/-%', @scanDesc) + 3 ELSE 0 END;
                IF ISNULL(@pctFrom, 0) = 0
                    SET @pctFrom = CASE WHEN PATINDEX(N'%±[0-9]%', @scanDesc) > 0 THEN PATINDEX(N'%±[0-9]%', @scanDesc) + 1 ELSE 0 END;
                IF ISNULL(@pctFrom, 0) = 0
                    SET @pctFrom = CASE WHEN PATINDEX(N'%[+]-[0-9]%', @scanDesc) > 0 THEN PATINDEX(N'%[+]-[0-9]%', @scanDesc) + 2 ELSE 0 END;

                -- 2026-12-08 V4：直写百分数判定与「公称值提取」解耦。
                --  旧版把整段提取包在 IF @pctFrom>0 内，捷豪字母公差（F/K/M，描述中无 +/-x%）走不到，
                --  @Number 仍是描述里第一个数字：
                --    片式厚膜电阻器-0.05W-33Ω-F-...        → 取到功率 0.05 → 显示 0.05Ω
                --    大容量陶瓷电容(&gt;=1uF)...4.7μF-K-... → 取到区间限定词 1 → 显示 1uF
                --  V4：公称值提取无条件执行；只有直写百分数沿用原提前 RETURN 的报文，
                --      字母公差用修正后的 @Number/@unit 交给下方原误差代码逻辑。
                IF ISNULL(@pctFrom, 0) > 0
                BEGIN
                    SET @pctStr = LEFT(SUBSTRING(@scanDesc, @pctFrom, 30),
                                       CHARINDEX('%', SUBSTRING(@scanDesc, @pctFrom, 30) + '%') - 1);
                    IF LEN(@pctStr) <= 8 AND @pctStr LIKE '%[0-9]%' AND @pctStr NOT LIKE '%[^0-9.]%' AND @pctStr NOT LIKE '%.%.%'
                       AND CAST(@pctStr AS FLOAT) > 0
                        SET @hasPct = 1;
                END;
                ELSE
                BEGIN
                    SET @pctStr = N'0';  -- 合法且不满足 >0，避免 CAST('') 报错
                END;

                BEGIN  -- V4：以下提取对所有白名单物料执行，不再受 @hasPct 限制
						-- 2) 公称值：找最后一个「数字紧贴单位」的命中
                        SET @dgPos = 0;
                        SET @tokScan = CHARINDEX(N'nF', @scanDesc);
                        WHILE @tokScan > 0
                        BEGIN
                            IF @tokScan >= 2 AND SUBSTRING(@scanDesc, @tokScan - 1, 1) LIKE '[0-9.]'
                                SET @dgPos = @tokScan;
                            SET @tokScan = CHARINDEX(N'nF', @scanDesc, @tokScan + 1);
                        END;
                        IF @dgPos > 0 SET @unit = N'nF';

                        -- 2026-12-08 V4：μF 提前到 uF 之前，避免把 (&gt;=1uF) 当公称值
                        IF @dgPos = 0
                        BEGIN
                            SET @tokScan = CHARINDEX(N'μF', @scanDesc);
                            WHILE @tokScan > 0
                            BEGIN
                                IF @tokScan >= 2 AND SUBSTRING(@scanDesc, @tokScan - 1, 1) LIKE '[0-9.]'
                                    SET @dgPos = @tokScan;
                                SET @tokScan = CHARINDEX(N'μF', @scanDesc, @tokScan + 1);
                            END;
                            IF @dgPos > 0 SET @unit = N'μF';
                        END;

                        IF @dgPos = 0
                        BEGIN
                            SET @tokScan = CHARINDEX(N'uF', @scanDesc);
                            WHILE @tokScan > 0
                            BEGIN
                                IF @tokScan >= 2 AND SUBSTRING(@scanDesc, @tokScan - 1, 1) LIKE '[0-9.]'
                                    SET @dgPos = @tokScan;
                                SET @tokScan = CHARINDEX(N'uF', @scanDesc, @tokScan + 1);
                            END;
                            IF @dgPos > 0 SET @unit = N'uF';
                        END;

                        IF @dgPos = 0
                        BEGIN
                            SET @tokScan = CHARINDEX(N'pF', @scanDesc);
                            WHILE @tokScan > 0
                            BEGIN
                                IF @tokScan >= 2 AND SUBSTRING(@scanDesc, @tokScan - 1, 1) LIKE '[0-9.]'
                                    SET @dgPos = @tokScan;
                                SET @tokScan = CHARINDEX(N'pF', @scanDesc, @tokScan + 1);
                            END;
                            IF @dgPos > 0 SET @unit = N'pF';
                        END;

                        IF @dgPos = 0
                        BEGIN
                            SET @tokScan = CHARINDEX(N'KΩ', @scanDesc);
                            WHILE @tokScan > 0
                            BEGIN
                                IF @tokScan >= 2 AND SUBSTRING(@scanDesc, @tokScan - 1, 1) LIKE '[0-9.]'
                                    SET @dgPos = @tokScan;
                                SET @tokScan = CHARINDEX(N'KΩ', @scanDesc, @tokScan + 1);
                            END;
                            IF @dgPos > 0 SET @unit = N'KΩ';
                        END;

                        IF @dgPos = 0
                        BEGIN
                            SET @tokScan = CHARINDEX(N'MΩ', @scanDesc);
                            WHILE @tokScan > 0
                            BEGIN
                                IF @tokScan >= 2 AND SUBSTRING(@scanDesc, @tokScan - 1, 1) LIKE '[0-9.]'
                                    SET @dgPos = @tokScan;
                                SET @tokScan = CHARINDEX(N'MΩ', @scanDesc, @tokScan + 1);
                            END;
                            IF @dgPos > 0 SET @unit = N'MΩ';
                        END;

                        IF @dgPos = 0
                        BEGIN
                            SET @tokScan = CHARINDEX(N'Ω', @scanDesc);
                            WHILE @tokScan > 0
                            BEGIN
                                IF @tokScan >= 2 AND SUBSTRING(@scanDesc, @tokScan - 1, 1) LIKE '[0-9.]'
                                    SET @dgPos = @tokScan;
                                SET @tokScan = CHARINDEX(N'Ω', @scanDesc, @tokScan + 1);
                            END;
                            IF @dgPos > 0 SET @unit = N'Ω';
                        END;

                        -- ===== 2026-11-12 V3 新增：ohm 系列单位（ohm / OHM / kohm / Mohm）=====
                        -- 背景：捷豹 K7JB/K7D6「片式厚膜电阻器」描述里的阻值写作 10000ohm，
                        --       不含 Ω 字符，上面 7 个单位一个都命不中 → 公称值取不到。
                        -- 规则：库排序规则 Chinese_PRC_CI_AS 大小写不敏感，用 CHARINDEX(N'ohm') 一次扫全部写法；
                        --       ohm 前一位是数字/小数点  → 单位 Ω；
                        --       ohm 前一位是 k/K        → 单位 KΩ（公称值取 k 左侧数字）；
                        --       ohm 前一位是 m/M        → 单位 MΩ（上面已排除"空格+数字"的毫欧写法）；
                        --       其余（如前一位是空格，如「&lt; 50m ohm」）不参与公称值，避免把 50 当阻值。
                        -- 同一 ohm 多次出现时取最后一次命中，与原 Ω 系列口径一致。
                        IF @dgPos = 0
                        BEGIN
                            SET @tokScan = CHARINDEX(N'ohm', @scanDesc);
                            WHILE @tokScan > 0
                            BEGIN
                                IF @tokScan >= 2 AND SUBSTRING(@scanDesc, @tokScan - 1, 1) LIKE '[0-9.]'
                                BEGIN
                                    SET @dgPos = @tokScan;
                                    SET @ohmUnit = N'Ω';
                                END
                                ELSE IF @tokScan >= 3 AND SUBSTRING(@scanDesc, @tokScan - 1, 1) IN ( N'k', N'M' )
                                        AND SUBSTRING(@scanDesc, @tokScan - 2, 1) LIKE '[0-9.]'
                                BEGIN
                                    SET @dgPos = @tokScan - 1;
                                    SET @ohmUnit = CASE WHEN SUBSTRING(@scanDesc, @tokScan - 1, 1) = N'k' THEN N'KΩ' ELSE N'MΩ' END;
                                END;
                                SET @tokScan = CHARINDEX(N'ohm', @scanDesc, @tokScan + 1);
                            END;
                            IF @dgPos > 0 SET @unit = @ohmUnit;
                        END;
                        -- ===== V3 新增结束 =====

                        IF @dgPos > 1
                        BEGIN
							-- 从单位左侧向前截 20 字符，倒序扫描连续数字/小数点
                            SET @numSeg = SUBSTRING(@scanDesc,
                                                    CASE WHEN @dgPos - 20 < 1 THEN 1 ELSE @dgPos - 20 END,
                                                    CASE WHEN @dgPos - 20 < 1 THEN @dgPos - 1 ELSE 20 END);
                            SET @numRev = REVERSE(@numSeg);
                            SET @numStop = PATINDEX(N'%[^0-9.]%', @numRev + N'X');
                            SET @numStr = REVERSE(LEFT(@numRev, @numStop - 1));

                            IF @numStr LIKE '%[0-9]%' AND @numStr NOT LIKE '%[^0-9.]%' AND @numStr NOT LIKE '%.%.%'
                               AND CAST(@numStr AS FLOAT) >= 0   -- V3：>=0，0Ω 电阻不再被判死
                            BEGIN
                                SET @Number = @numStr;   -- V4：字母公差也用「紧贴单位左侧的数字」
                                IF @hasPct = 1
                                BEGIN
                                    SET @Error = @pctStr + '%';
                                    SET @upValue = CAST(@numStr AS FLOAT) * (1 + CAST(@pctStr AS FLOAT) / 100);
                                    SET @lowValue = CAST(@numStr AS FLOAT) * (1 - CAST(@pctStr AS FLOAT) / 100);
                                    SET @I_ReturnMessage = 'ServerMessage:核对正确！站位：[' + ISNULL(@SSlotNO,'') + '],物料规格:' + ISNULL(@ProductDescription,'') + ' ' + '规格是:' + ISNULL(@Number,'') + ISNULL(@unit,'') + ',误差是:±' + ISNULL(@Error,'') + ',上限是:' + ISNULL(CONVERT(NVARCHAR(20), @upValue),'') + ISNULL(@unit,'') + ',下限是:' + ISNULL(CONVERT(NVARCHAR(20), @lowValue),'') + ISNULL(@unit,'') + ',!请继续核对下一站位[' + ISNULL(@SlotNO,'') + ']';
                                    RETURN 0;
                                END;
                                -- 字母公差：不提前 RETURN，@Error 由下方原 W/V 字母代码逻辑计算
                            END;
                        END;
                    END;
                -- V4：原外层 IF @pctFrom>0 的 END 已移除（提取改为无条件执行）
                -- ===== V2 修正结束（未命中直写百分数 → 走下方原字母误差代码逻辑）=====

				-- 获取 W- 或 V- 后面的字符
                SELECT  @Result = CASE WHEN PATINDEX('%[0-9]W-%', @ProductDescription) > 0
                                       THEN SUBSTRING(@ProductDescription,
                                                      PATINDEX('%[0-9]W-%', @ProductDescription) + CHARINDEX('W-',
                                                                                                        SUBSTRING(@ProductDescription,
                                                                                                        PATINDEX('%[0-9]W-%',
                                                                                                        @ProductDescription),
                                                                                                        LEN(@ProductDescription))) + 1,
                                                      1)
                                       WHEN PATINDEX('%[0-9]V-%', @ProductDescription) > 0
                                       THEN SUBSTRING(@ProductDescription,
                                                      PATINDEX('%[0-9]V-%', @ProductDescription) + CHARINDEX('V-',
                                                                                                        SUBSTRING(@ProductDescription,
                                                                                                        PATINDEX('%[0-9]V-%',
                                                                                                        @ProductDescription),
                                                                                                        LEN(@ProductDescription))) + 1,
                                                      1)
                                       ELSE NULL
                                  END;

                IF ISNULL(@Result, '') NOT IN ( 'A', 'B', 'C', 'D', 'F', 'G', 'J', 'K', 'L', 'M', 'Z', 'W' )
                BEGIN
                    SELECT  @Result = CASE WHEN PATINDEX('%[0-9][WV]-%', @ProductDescription) > 0
                                           THEN CASE WHEN CHARINDEX('-', @ProductDescription,
                                                                    PATINDEX('%[0-9][WV]-%', @ProductDescription) + 3) > 0
                                                     THEN SUBSTRING(@ProductDescription,
                                                                    CHARINDEX('-', @ProductDescription,
                                                                              PATINDEX('%[0-9][WV]-%',
                                                                                       @ProductDescription) + 3) + 1, 1)
                                                     ELSE NULL
                                                END
                                           ELSE NULL
                                      END;

                END;
                



                PRINT @ProductDescription;
				-- 根据 @Result 设置误差值
                SELECT  @Error = CASE WHEN @Result = 'A' THEN '0.05'
                                      WHEN @Result = 'B' THEN '0.10'
                                      WHEN @Result = 'C' THEN '0.25'
                                      WHEN @Result = 'D' THEN '0.5'
                                      WHEN @Result = 'F' THEN '1%'
                                      WHEN @Result = 'G' THEN '2%'
                                      WHEN @Result = 'J' THEN '5%'
                                      WHEN @Result = 'K' THEN '10%'
                                      WHEN @Result = 'L' THEN '15%'
                                      WHEN @Result = 'M' THEN '20%'
                                      WHEN @Result = 'Z' THEN '-20%-+80%'
                                      WHEN @Result = 'W' THEN '0.10'
                                 END;
                PRINT @Result;
				-- 计算上限值和下限值
                IF @Result = 'Z'
                BEGIN
				-- 分别设置 @Error 和 @Temp 为下限和上限百分比
                    SET @Temp = '20';
                    SET @Temp2 = '80';

				-- 计算下限和上限
                    SET @lowValue = @Number * ( 1 - CAST(@Temp AS FLOAT) / 100 );
                    SET @upValue = @Number * ( 1 + CAST(@Temp2 AS FLOAT) / 100 );
                END;
                ELSE
                BEGIN
                    IF CHARINDEX('%', @Error) > 0
                    BEGIN
				-- 如果 @Error 包含百分号，则计算为百分比
                        SET @OriginalError = @Error;
                        SET @Error = REPLACE(@Error, '%', ''); -- 去掉百分号
                        SET @upValue = @Number * ( 1 + CAST(@Error AS FLOAT) / 100 );
                        SET @lowValue = @Number * ( 1 - CAST(@Error AS FLOAT) / 100 );
                        SET @Error = @OriginalError;
                    END;
                    ELSE
                    BEGIN
				-- 如果 @Error 不包含百分号，则按直接加减计算
                        SET @upValue = @Number + CAST(@Error AS FLOAT);
                        SET @lowValue = @Number - CAST(@Error AS FLOAT);
                    END;
                END;
                -- ===== 2026-11-12 V3 新增：解析失败兜底 =====
                -- 原逻辑：@Number 在计算段开头取的是描述里「第一个数字」，对「0.05W-10000ohm」
                --   这类描述抓到的是功率 0.05；若随后字母误差代码又映射不上（@Error 为 NULL），
                --   @upValue/@lowValue 全为 NULL，消息就拼成「误差是:,上限是:,下限是:」的空壳。
                -- 现改为：三个值任一取不到，就回退到与下方 ELSE 兜底分支完全一致的文案，
                --   只报物料规格，不再输出空壳字段。算得出来仍走原路径，输出格式不变。
                IF @Number IS NULL OR @upValue IS NULL OR @lowValue IS NULL
                BEGIN
                    PRINT '333F'; -- F = fallback，与下方 ELSE 的 '333' 区分，便于日志定位
                    SET @I_ReturnMessage = 'ServerMessage:核对正确！站位：[' + @SSlotNO + '],物料规格：' + @ProductDescription + ' ' + '!请继续核对下一站位[' + @SlotNO + ']';
                    RETURN 0;
                END;

                PRINT '5556666';
                PRINT @SSlotNO;
                PRINT @ProductDescription;
                PRINT @Number;
                PRINT @unit;--
                PRINT @Error;
                PRINT @upValue;
                SET @I_ReturnMessage = 'ServerMessage:核对正确！站位：[' + ISNULL(@SSlotNO,'') + '],物料规格:' + ISNULL(@ProductDescription,'') + ' ' + '规格是:' + ISNULL(@Number,'') + ISNULL(@unit,'') + ',误差是:' + ISNULL(@Error,'') + CASE WHEN CHARINDEX('%', ISNULL(@Error,'')) > 0 THEN N'' ELSE ISNULL(@unit,'') END + ',上限是:' + ISNULL(@upValue,'') + ISNULL(@unit,'') + ',下限是:' + ISNULL(@lowValue,'') + ISNULL(@unit,'') + ',!请继续核对下一站位[' + ISNULL(@SlotNO,'') + ']';
                RETURN 0;
            END;
        END;
        ELSE
        BEGIN
            PRINT '333';
            SET @I_ReturnMessage = 'ServerMessage:核对正确！站位：[' + @SSlotNO + '],物料规格：' + @ProductDescription + ' ' + '!请继续核对下一站位[' + @SlotNO + ']';
            RETURN 0;
        END;
    END;
    ELSE
    BEGIN 
        EXEC SysGetObjectPKId
            '' ,
            'DIPQCCheck' ,
            @DIPQCCheckId OUTPUT; --申请主键
        INSERT  INTO DIPQCCheck ( DIPQCCheckId, MOId, LotSN, ProductId, MachineNumber, SLotNO, WorkcenterId, QCCheckFlag,
                                  QCCheckUser, QCCheckDate )
        VALUES  ( @DIPQCCheckId, @MOId, @MLotSN, @MProductId, @MachineNumber, @SSlotNO, @WorkcenterId, 2, @PersonNumber,
                  GETDATE() );

        UPDATE  MOLotOnRecord
        SET     QCCheckFlag = 2, QCCheckUser = @PersonNumber, QCCheckDate = GETDATE()
        WHERE   LotSN = @ScanSN AND SLotNO = @SSlotNO;
        PRINT '444';

        SELECT  '' AS ScanSN;
        SET @I_ReturnMessage = 'ServerMessage:[' + @SSlotNO + ']核对结果错误!请重扫!' + @MProductName;
        SET @I_ExceptionFieldName = 'ScanSN';
        RETURN -1;
    END; 
END;


