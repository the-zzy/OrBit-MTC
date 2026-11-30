
/* ============================================================================
   第 1 步：改造过程定义（ALTER）
   ============================================================================ */

-- =============================================
-- Author:		<Li jia liang >
-- Create date: <2020.03.05>
-- Description:	OQA品质抽检
-- =============================================
CREATE PROCEDURE [dbo].[PDA_OQACheckDefectDoMethod]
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
    @I_Parameter NVARCHAR(100) = '' ,      --插件参数
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
    @PersonNumber NVARCHAR(50) = '' ,
    @PersonName NVARCHAR(50) = '' ,
    @MOName NVARCHAR(50) = '' ,
    @WorkcenterId NVARCHAR(50) = '' ,
    @InputNumber NVARCHAR(50) = '' ,
    @CheckResult NVARCHAR(2) = '' ,
    @CheckObj NVARCHAR(50) = '' ,
    @CheckDefect NVARCHAR(50) = '' ,
    @DIPFGLotSN NVARCHAR(50) = '' ,
    @CheckQty INT = 0 ,
    @LotQty INT = 0 ,
    @WorkcenterName NVARCHAR(50) = '' ,
    @WorkShop VARCHAR(10) = '',
	@PositionNumber NVARCHAR(50)='',
	@BurnNo NVARCHAR(12)='' ,
	@IsRelease NVARCHAR(2)='',
	@Panles FLOAT=1,
	@PCNChange NVARCHAR(50)='' ,
	@DefectType NVARCHAR(20) = ''           --add 2026.11.16 不良类型：首件不良/抽检不良/清尾不良

AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

	--SELECT @Panles 
	--RETURN 0
	   --SET @I_ReturnMessage = 'ServerMessage:	生产车间必须是SMT或者DIP' + CAST(@Panles AS NVARCHAR(50));
    --   RETURN -1;
	
	DECLARE @TempMOName NVARCHAR(50)

	SELECT  @TempMOName=@MOName

    SET @MOName = RIGHT(@MOName, 10);

    DECLARE @FirstComfirm BIT = 0;
    DECLARE @Enter NVARCHAR(50)= '';
    DECLARE @OQACheckDefectId CHAR(12)= '';
    DECLARE @TConSMTVisual INT = 0;
    DECLARE @TConSMTAppear INT = 0;
    DECLARE @TConDIPFunc   INT = 0;
    DECLARE @TConDIPAppear INT = 0;
    DECLARE @SOName NVARCHAR(50)= '';
    DECLARE @MMName NVARCHAR(50)= '';
    DECLARE @ProductName NVARCHAR(50) = '';
    DECLARE @OQACheckDefectName VARCHAR(20);
    DECLARE @LotId VARCHAR(12)= '';
    DECLARE @Specificationid VARCHAR(12)= '';
    DECLARE @MOId VARCHAR(12)= '';
    DECLARE @ProductId VARCHAR(12)= '';
    DECLARE @Specificationname NVARCHAR(50)= '';
    DECLARE @SaleCountry NVARCHAR(20)= '';
    DECLARE @SaleCountryDesc NVARCHAR(200)= '';

	--add by FZP 2025.02.26 增加显示老化比例
	DECLARE @MOQtyDone FLOAT= '';
    DECLARE @MoQTY FLOAT= '';
    DECLARE @QtyCompleted FLOAT= '';

	DECLARE @PassQuantity FLOAT= '';
    DECLARE @CheckQuantity FLOAT= '';
	DECLARE @PanelNumber FLOAT

	--add by 2026.09.29 基板需求3：PCN变更首件锁定（正式库版）
	DECLARE @PCNFirstArticleId CHAR(12)= '';

	--add 2026.11.16 基板需求：OQA 抽检不良类型归一化变量（仅 NG 分支赋值使用，OK 流程不经过）
	DECLARE @DefectTypeDesc NVARCHAR(20) = NULL;

    IF ISNULL(@WorkShop, '') NOT IN ( 'SMT', 'DIP' )
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:	生产车间必须是SMT或者DIP' + @Enter;
        SET @I_ExceptionFieldName = 'InputNumber';
        SELECT  @SaleCountryDesc AS RemarkDesc;
        RETURN -1;
    END;

    IF ISNULL(@InputNumber, '') = ''
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:请输入扫描条码!' + @Enter;
        SET @I_ExceptionFieldName = 'InputNumber';
        SELECT  @SaleCountryDesc AS RemarkDesc;
        RETURN -1;
    END; 

    IF NOT EXISTS ( SELECT  1
                    FROM    PersonInfo
                    WHERE   @PersonNumber = PersonNumber )
    BEGIN
        SELECT  '' AS PersonNumber;
        SET @I_ReturnMessage = 'ServerMessage:员工号输入错误，请先输入正确的员工号！';
        SET @I_ExceptionFieldName = 'PersonNumber';
        SELECT  @SaleCountryDesc AS RemarkDesc;
        RETURN -1;
    END; 

    IF NOT EXISTS ( SELECT  1
                    FROM    dbo.Lot(NOLOCK)
                    WHERE   @InputNumber = LotSN )
    BEGIN
        SELECT  '' AS InputNumber;
        SET @I_ReturnMessage = 'ServerMessage:批号输入错误，请检查！';
        SET @I_ExceptionFieldName = 'InputNumber';
        SELECT  @SaleCountryDesc AS RemarkDesc;
        RETURN -1;
    END; 



    IF ISNULL(@WorkShop, '') = 'DIP'
    BEGIN
        SELECT TOP 1
                @LotId = a.LotId, @WorkcenterId = a.WorkcenterId, @MOId = a.MOId
        FROM    dbo.DCUpLineScan a
        WHERE   LotSN = @InputNumber
        ORDER BY a.DCUpLineScanId DESC; 

        IF ISNULL(@MOId, '') = ''
            SELECT  @LotId = LotId, @MOId = MOId
            FROM    Lot
            WHERE   LotSN = @InputNumber;

        SELECT  @MOName = a.MOName, @SOName = a.SOName, @ProductId = a.ProductId, @SaleCountry = b.XSGJ
        FROM    MO a WITH ( NOLOCK )
        LEFT JOIN dbo.SO b ON b.SOName = a.SOName
        WHERE   a.MOId = @MOId; 

        IF CHARINDEX('泰国', @SaleCountry) > 0
        BEGIN
            SET @SaleCountryDesc = '此订单出泰国，需涂感叹号！';			
        END;
		
        SELECT  @WorkcenterName = WorkcenterName
        FROM    dbo.Workcenter
        WHERE   WorkcenterId = @WorkcenterId;

        SELECT  @ProductName = ProductName
        FROM    dbo.ProductRoot
        WHERE   DefaultProductId = @ProductId;
    END; 
    ELSE--SMT
    BEGIN
        SELECT TOP 1
                @LotId = a.LotId, @WorkcenterId = a.WorkcenterId, @MOId = MOId
        FROM    dbo.DCStoveStationScan a
        WHERE   LotSN = @InputNumber
        ORDER BY a.DCStoveStationScanId DESC; 

        SELECT  @MOName = a.MOName, @SOName = a.SOName, @ProductId = a.ProductId, @SaleCountry = b.XSGJ
        FROM    MO a WITH ( NOLOCK )
        LEFT JOIN dbo.SO b ON b.SOName = a.SOName
        WHERE   a.MOId = @MOId; 

        IF CHARINDEX('泰国', @SaleCountry) > 0
        BEGIN
            SET @SaleCountryDesc = '此订单出泰国，需涂感叹号！';			
        END;

        SELECT @WorkcenterName = WorkcenterName
        FROM    dbo.Workcenter
        WHERE   WorkcenterId = @WorkcenterId;

        SELECT  @ProductName = ProductName
        FROM    dbo.ProductRoot
        WHERE   DefaultProductId = @ProductId;

        IF ISNULL(@LotId, '') = ''
        BEGIN
            SELECT TOP 1
                    @LotId = b.LotId, @WorkcenterId = a.WorkcenterId, @MOId = a.MOId
            FROM    dbo.DCBotMinScan a WITH ( NOLOCK )
            INNER JOIN Lot b WITH (NOLOCK) ON a.LotSN = b.LotSN
            WHERE   a.LotSN = @InputNumber
            ORDER BY a.DCBotMinScanId DESC;

            SELECT  @MOName = MOName, @ProductId = ProductId
            FROM    MO
            WHERE   MOId = @MOId;

            SELECT  @WorkcenterName = WorkcenterName
            FROM    dbo.Workcenter
            WHERE   WorkcenterId = @WorkcenterId;

            SELECT  @ProductName = ProductName
            FROM    dbo.ProductRoot
            WHERE   DefaultProductId = @ProductId;
        END;

        SELECT  @MOName = b.MOName, @ProductName = c.prdname
        FROM    dbo.Lot a
        INNER JOIN dbo.MO b ON b.MOId = a.MOId
        INNER JOIN dbo.Product c ON c.ProductId = b.ProductId
        WHERE   LotSN = @InputNumber;
    END;

				--若该工单存在PCN变更，提示不需要送检首件
	DECLARE @msg NVARCHAR(MAX)=''
	IF EXISTS(
		SELECT 1 FROM dbo.TypeCodeitem a
		INNER JOIN so b ON b.SOName=a.TypeCodeItemeType
		INNER JOIN mo c ON c.SOName=b.SOName
		WHERE TypeCodeId='TPCX0000001P' AND RIGHT(c.MOName,10) = RIGHT(@MOName,10) AND  a.IsStart=1
		)
	BEGIN
		PRINT   'PCN'

		SELECT @msg=TypeCodeIteme001 FROM  dbo.TypeCodeitem a
		INNER JOIN so b ON b.SOName=a.TypeCodeItemeType
		INNER JOIN mo c ON c.SOName=b.SOName
		WHERE TypeCodeId='TPCX0000001P' AND RIGHT(c.MOName,10) = RIGHT(@MOName,10)
		

	END

	PRINT @MOName


    IF NOT EXISTS ( SELECT TOP 1
                            1
                    FROM    dbo.FirstToConfirm
                    WHERE   MoId = @MOId )
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:该工单号没有做首件，请检查';
        SET @FirstComfirm = 1;
        SELECT  @SaleCountryDesc AS RemarkDesc;
    END;

	 SET @FirstComfirm = 0; --raoym 20240614 取消

    IF ISNULL(@LotId, '') = ''
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:条码[' + @InputNumber + ']不存在扫描记录！';
        SET @I_ExceptionFieldName = 'InputNumber';
        SELECT  @SaleCountryDesc AS RemarkDesc;
        RETURN -1;
    END;

    IF ISNULL(@MOName, '') = ''
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:工单号不能为空，请检查！';
        SET @I_ExceptionFieldName = 'InputNumber';
        SELECT  @SaleCountryDesc AS RemarkDesc;
        RETURN -1;
    END;


	-------------------------------------------------------------------------------
	----检查是否有老化记录并绑定车号
	--DECLARE @BurnNo_Old NVARCHAR(12)='' 
	--SELECT @BurnNo_Old=ISNULL(BurnNo,'') FROM dbo.Burnlot WITH(NOLOCK ) WHERE Lotsn=@InputNumber 
	 

	  
	--IF (ISNULL(@BurnNo_Old,'')<>'' AND LEN(@BurnNo_Old)=5 AND @BurnNo_Old BETWEEN '00001' AND '99999') 
	--BEGIN  
	--	IF (ISNULL(@BurnNo,'')='')
	--	BEGIN  
	--		SET @I_ReturnMessage = 'ServerMessage:请输入车号!' + @Enter;
	--		SET @I_ExceptionFieldName = 'BurnNo';
	--		SELECT  @SaleCountryDesc AS RemarkDesc;
	--		RETURN -1;
	--	END 
	--	--校验绑定车号是否正确
	--	IF (ISNULL(@BurnNo,'')<>@BurnNo_Old)
	--	BEGIN  
	--		SET @I_ReturnMessage = 'ServerMessage:此条码绑定在【'+@BurnNo_Old+'】车号内，请检查!' + @Enter;
	--		SET @I_ExceptionFieldName = 'BurnNo';
	--		SELECT  @SaleCountryDesc AS RemarkDesc;
	--		RETURN -1;
	--	END  
	--END  
	-------------------------------------------------------------------------------



    SELECT  @SOName = SOName, @LotQty = MOQtyRequired
    FROM    dbo.MO
    WHERE   MOName = @MOName;

    SELECT  @CheckQty = COUNT(LotSN)
    FROM    dbo.OQACheckDefect
    WHERE   MOName = @MOName AND Iscancel = 0;

    SELECT  @Specificationid = SpecificationId
    FROM    Lot WITH ( NOLOCK )
    WHERE   LotSN = @InputNumber; 

    SELECT  @Specificationname = SpecificationName
    FROM    dbo.SpecificationRoot
    WHERE   DefaultSpecificationId = @Specificationid;

	IF @Specificationname='单板维修'
	BEGIN
    
		  SET @I_ReturnMessage = 'ServerMessage:批号检验不合格，节点为：单板维修节点不正确 ！';
            SET @I_ExceptionFieldName = 'InputNumber';
            SELECT  @SaleCountryDesc AS RemarkDesc;
            RETURN -1;

	END






			-- 如果是中兴的客户 ，没有进行首件检验  就直接OQA检验 ，那么 就要拦截 并给出报错提示信息   2000052
		IF EXISTS(SELECT 1 FROM mo a INNER JOIN so b ON b.SOName = a.SOName 
		          WHERE @MOName=a.MOName AND b.CustomerId IN
					(
					'CUS1000002LM',
					'CUS1000002MI'
					)
				  )

	    BEGIN
        
			--中兴客户 的才进来

			

			IF  NOT EXISTS(SELECT 1 FROM dbo.OQACheckDefect WHERE @MOName=MOName AND Operator='2000052') AND @PersonNumber<>'2000052' --没做首件检验
			AND  NOT EXISTS(SELECT 1 FROM mo a INNER JOIN product b ON b.ProductId = a.ProductId WHERE @MOName=a.MOName AND  CHARINDEX('S',RIGHT(b.prdname,4))>0)
			-- 并且不是smt工单
			BEGIN
            
				      SELECT  '' AS CheckDefect;
					SET @I_ReturnMessage = 'ServerMessage:此工单未做首件检验，不允许进行抽检，请检查！';
					SET @I_ExceptionFieldName = 'CheckDefect';
					SELECT  @SaleCountryDesc AS RemarkDesc;
					RETURN -1;



			END


		END
    

    IF ISNULL(@CheckResult, '') = 'OK'
    BEGIN
        IF ISNULL(@CheckDefect, '') <> ''
        BEGIN
            SELECT  '' AS CheckDefect;
            SET @I_ReturnMessage = 'ServerMessage:检验结果OK不能输入不良现象，请检查！';
            SET @I_ExceptionFieldName = 'CheckDefect';
            SELECT  @SaleCountryDesc AS RemarkDesc;
            RETURN -1;
        END;










		
    EXEC SysGetObjectPKId
            '' ,
            'OQACheckDefect' ,
            @OQACheckDefectId OUTPUT;

        IF EXISTS ( SELECT  OQACheckDefectId
                    FROM    OQACheckDefect(NOLOCK)
                    WHERE   SOName = @SOName AND MOName = @MOName AND CreateDate >= CONVERT(VARCHAR(10), GETDATE(), 120) )
        BEGIN 
            SELECT TOP 1
                    @OQACheckDefectName = OQACheckDefectName
            FROM    OQACheckDefect(NOLOCK)
            WHERE   SOName = @SOName AND MOName = @MOName AND CreateDate >= CONVERT(VARCHAR(10), GETDATE(), 120);
        END;
        ELSE
            SET @OQACheckDefectName = @OQACheckDefectId;

        INSERT  INTO OQACheckDefect ( OQACheckDefectId, OQACheckDefectName, SOName, MOName, WorkShop, LotId, LotSN,
                                      CheckObj, CheckResult, LotQty, Operator, WorkcenterId, PCNChange )
        VALUES  ( @OQACheckDefectId, @OQACheckDefectName, @SOName, @MOName, @WorkShop, @LotId, @InputNumber, @CheckObj,
                  @CheckResult, @LotQty, @PersonNumber, @WorkcenterId, @PCNChange );
        SET @CheckQty += 1;



		--获取已检验数和未检验数
		SELECT  @PassQuantity=COUNT(c.CheckResult)
		FROM dbo.Lot a
		LEFT JOIN dbo.MO b ON b.MOId = a.MOId
		LEFT JOIN  dbo.OQACheckDefect c ON c.MOName = b.MOName
		WHERE a.LotSN=@InputNumber AND CheckResult = 'OK'

		
		SELECT TOP 1 @CheckQuantity = 
		CASE 
        WHEN LotQty BETWEEN 2 AND 8 THEN 2
        WHEN LotQty BETWEEN 9 AND 15 THEN 2
        WHEN LotQty BETWEEN 16 AND 25 THEN 3
        WHEN LotQty BETWEEN 26 AND 50 THEN 5
        WHEN LotQty BETWEEN 51 AND 90 THEN 5
        WHEN LotQty BETWEEN 91 AND 150 THEN 8
        WHEN LotQty BETWEEN 151 AND 280 THEN 13
        WHEN LotQty BETWEEN 281 AND 500 THEN 20
        WHEN LotQty BETWEEN 501 AND 1200 THEN 32
        WHEN LotQty BETWEEN 1201 AND 3200 THEN 50
        WHEN LotQty BETWEEN 3201 AND 10000 THEN 80
        WHEN LotQty BETWEEN 10001 AND 35000 THEN 125
        WHEN LotQty BETWEEN 35001 AND 150000 THEN 200
        WHEN LotQty BETWEEN 150001 AND 500000 THEN 315
        WHEN LotQty > 500000 THEN 500
		END
        FROM dbo.Lot a
		LEFT JOIN dbo.MO b ON b.MOId = a.MOId
		LEFT JOIN  dbo.OQACheckDefect c ON c.MOName = b.MOName
		WHERE a.LotSN=@InputNumber

		SELECT @PanelNumber=a.PanelNumber FROM dbo.OQACheckDefect a
		WHERE a.LotSN=@InputNumber



        SELECT  '' AS InputNumber, @MOName AS MOName, ( ISNULL(@LotQty, 0) ) AS LotQty,
                ( ISNULL(@CheckQty, 0) ) AS CheckQty, @WorkcenterName AS WorkcenterName, @WorkcenterId AS WorkcenterId,
                @ProductName AS ProductName, @SOName AS RemarkDesc
				,
		@PassQuantity AS PassQuantity,		
		CASE WHEN (@CheckQuantity - @PassQuantity) < 0 THEN 0 
        ELSE (@CheckQuantity - @PassQuantity) 
		END AS CheckQuantity,
	@PanelNumber AS PanelNumber ,@PanelNumber AS PanelNumber ;


        IF @FirstComfirm = 1
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:工单没有做首件，请注意流程优化';
            SET @I_ExceptionFieldName = 'InputNumber';
            SELECT  @SaleCountryDesc AS RemarkDesc;
            RETURN -1;
        END;
        ELSE
        BEGIN
			
			--------------------------------------------------------------------------------------
   --         IF @IsRelease = 'Y'  AND ISNULL(@BurnNo,'')<>''
   --         BEGIN 
   --             IF EXISTS ( SELECT  1
   --                         FROM    dbo.Burnlot WITH ( NOLOCK )
   --                         WHERE   burnNO = @BurnNo )
   --             BEGIN
   --                 UPDATE  dbo.Burnlot
   --                 SET     burnNO = NULL
   --                 WHERE   burnNO = @BurnNo;
   --             END;

   --             IF EXISTS ( SELECT  1
   --                         FROM    dbo.BurningVehicleInfo WITH ( NOLOCK )
   --                         WHERE   BurnNo = @BurnNo AND ReleaseDate IS NULL )
   --             BEGIN
   --                 UPDATE  BurningVehicleInfo
   --                 SET     ReleaseDate = GETDATE(), PersonNumber = @PersonNumber
   --                 WHERE   BurnNo = @BurnNo AND ReleaseDate IS NULL;
   --             END;
   --         END; 
			--------------------------------------------------------------------------------------

			------------------------------------------------------------------
            -- 需求3：首个「中兴PCN变更」批号，按 订单+工单 锁一行（四个状态位均 0）
            ------------------------------------------------------------------
            IF ISNULL(@PCNChange, '') = N'中兴PCN变更'
                AND @PersonNumber = '2000052'
                AND NOT EXISTS ( SELECT  1
                                 FROM    dbo.PCNFirstArticle WITH ( NOLOCK )
                                 WHERE   SOName = @SOName
                                         AND MOName = @MOName )
            BEGIN
                EXEC SysGetObjectPKId
                    '' ,
                    'PCNFirstArticle' ,
                    @PCNFirstArticleId OUTPUT;

                INSERT  INTO dbo.PCNFirstArticle ( PCNFirstArticleId, SOName, MOName, LotId, LotSN,
                                                   IsPCNChange, IsAssembly, IsSendFirst, IsReturnFirst, IsLocked,
                                                   LockUserId, LockPersonNumber, LockDate, CreateDate )
                VALUES  ( @PCNFirstArticleId, @SOName, @MOName, @LotId, @InputNumber,
                          0, 0, 0, 0, 1,
                          @I_OrBitUserId, @PersonNumber, GETDATE(), GETDATE() );

                ------------------------------------------------------------------
                -- 需求4：同键回写通信镜像表（master 2026-10-08 定：**内联四段式**）
                -- 正式链路双向可用，且 master 已确认「正式库可以跨库写入」⇒ 真执行。
                -- ⚠️ 必须放在 `IF ... NOT EXISTS` **之内**：重复抽检不会重插行，
                --    放外面会拿空的 @PCNFirstArticleId 去写。
                -- ⚠️ 镜像表其余列在通信库均有默认值（IsPCNChange/IsAssembly/IsSendFirst/
                --    IsReturnFirst = ((0))，CreateDate = getdate()）⇒ 只给 8 列，IsLocked 显式 1。
                ------------------------------------------------------------------
                INSERT  INTO [192.168.0.246].[OrBitXICH].[dbo].[PCNFirstArticle_Lock]
                        ( PCNFirstArticleLockId, LotId, LotSN, SOName, MOName,
                          IsLocked )
                VALUES  ( @PCNFirstArticleId, @LotId, @InputNumber, @SOName, @MOName,
                          1);
            END;


            			-- 需求 2：四通道只统计 513C 单板；EXISTS 避免 MO 一工单多行时放大计数
			SELECT  @TConSMTVisual = SUM(CASE WHEN a.WorkShop = 'SMT' AND a.CheckObj = N'目检' THEN 1 ELSE 0 END),
					@TConSMTAppear = SUM(CASE WHEN a.WorkShop = 'SMT' AND a.CheckObj = N'外观' THEN 1 ELSE 0 END),
					@TConDIPFunc   = SUM(CASE WHEN a.WorkShop = 'DIP' AND a.CheckObj = N'功能' THEN 1 ELSE 0 END),
					@TConDIPAppear = SUM(CASE WHEN a.WorkShop = 'DIP' AND a.CheckObj = N'外观' THEN 1 ELSE 0 END)
			FROM    dbo.OQACheckDefect a WITH ( NOLOCK )
			WHERE   a.MOName = @MOName
					AND ISNULL(a.Iscancel, 0) = 0
					AND EXISTS ( SELECT 1
								 FROM   dbo.MO m WITH ( NOLOCK )
								 INNER JOIN dbo.Product pr WITH ( NOLOCK ) ON pr.ProductId = m.ProductId
								 WHERE  m.MOName = a.MOName
									AND pr.prdname LIKE N'513C%' );

			SET @I_ReturnMessage = 'ServerMessage:批号检验成功!'+ISNULL(@msg,'')+'节点为：' + RTRIM(@Specificationname);

			-- 需求 2：只有 513C 产品才追加 T-CON 四通道计数；其它产品按原流程正常返回提示（master 2026-11-05 明确）
			IF EXISTS ( SELECT  1
						FROM    dbo.MO m WITH ( NOLOCK )
								INNER JOIN dbo.Product pr WITH ( NOLOCK ) ON pr.ProductId = m.ProductId
						WHERE   m.MOName = @MOName
								AND pr.prdname LIKE N'513C%' )
			BEGIN
				SET @I_ReturnMessage = @I_ReturnMessage + @Enter
					+ RIGHT(@MOName, 10) + ' T-CON抽检 SMT:' + CAST(ISNULL(@TConSMTVisual, 0) AS VARCHAR(10))
					+ '，S外观:' + CAST(ISNULL(@TConSMTAppear, 0) AS VARCHAR(10))
					+ '，D功能:' + CAST(ISNULL(@TConDIPFunc, 0) AS VARCHAR(10))
					+ '，D外观:' + CAST(ISNULL(@TConDIPAppear, 0) AS VARCHAR(10));
			END;
            SET @I_ExceptionFieldName = 'InputNumber';
            SELECT  @SaleCountryDesc AS RemarkDesc;



			IF  ISNULL(@msg,'')<>''
			RETURN -1
			else
			BEGIN
				RETURN 0;
			END;
        END; 
    END;

    IF ISNULL(@CheckResult, '') = 'NG'
    BEGIN
        ------------------------------------------------------------------
        --add 2026.11.16 不良类型：只在 NG 分支处理，OK 分支一字未动
        --  1) 归一化：空串统一转 NULL
        --  2) 入参脏值直接拦截，避免把非法值写进结果表
        --  3) 【2026-11-18 修改】未选不良类型 → 直接拦截，不再默认填值
        --     · 原逻辑：空值兜底成「首件不良（工号 2000052）/ 抽检不良」，
        --       扫描时把 @DefectTypeDesc 回带给 PDA，下拉框因此自动选中一个值。
        --     · 现网数据：11-16 17:29 上线至 11-18 共 34 条 NG，
        --       33 条落成「抽检不良」、1 条「清尾不良」、0 条「首件不良」，
        --       涉及 12 个操作员 —— 绝大多数是兜底填的，不是手选。
        --     · 现口径（现场确认）：NG 状态未选不良类型不允许扫描。
        ------------------------------------------------------------------
        SET @DefectTypeDesc = NULLIF(LTRIM(RTRIM(ISNULL(@DefectType, ''))), '');

        IF @DefectTypeDesc IS NOT NULL
            AND @DefectTypeDesc NOT IN ( N'首件不良', N'抽检不良', N'清尾不良' )
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:不良类型[' + @DefectTypeDesc
                + ']不正确，只能是首件不良/抽检不良/清尾不良！';
            SET @I_ExceptionFieldName = 'DefectType';
            SELECT  @SaleCountryDesc AS RemarkDesc;
            RETURN -1;
        END;

        /* 2026-11-18：删除原「空值兜底」分支
             原：
               IF @PersonNumber = '2000052' → N'首件不良'，否则 → N'抽检不良'
             问题：① 操作员没选也会入库成「抽检不良」，数据失真；
                   ② @DefectTypeDesc 回带给 PDA，下拉框自动选中，操作员看不到空值。
             现：未选即拦截，要求手选后再扫。
             【应急】现场若仍有未升级的 PDA（不传 @DefectType），
             把下面 RETURN -1 段临时注释掉即可放行（不影响回滚脚本）。 */
        IF @DefectTypeDesc IS NULL
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:不良类型不能为空，请选择不良类型（首件不良/抽检不良/清尾不良）后再扫描！';
            SET @I_ExceptionFieldName = 'DefectType';
            SELECT  @SaleCountryDesc AS RemarkDesc;
            RETURN -1;
        END;

        IF ISNULL(@CheckDefect, '') = ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:不良现象为空，请检查！节点为：' + RTRIM(@Specificationname);
            SET @I_ExceptionFieldName = 'CheckDefect';
            SELECT  @SaleCountryDesc AS RemarkDesc;
            RETURN -1;
        END; 
		
        EXEC SysGetObjectPKId
            '' ,
            'OQACheckDefect' ,
            @OQACheckDefectId OUTPUT;

        IF EXISTS ( SELECT  OQACheckDefectId
                    FROM    OQACheckDefect(NOLOCK)
                    WHERE   SOName = @SOName AND MOName = @MOName AND CreateDate >= CONVERT(VARCHAR(10), GETDATE(), 120) )
        BEGIN 
            SELECT TOP 1
                    @OQACheckDefectName = OQACheckDefectName
            FROM    OQACheckDefect(NOLOCK)
            WHERE   SOName = @SOName AND MOName = @MOName AND CreateDate >= CONVERT(VARCHAR(10), GETDATE(), 120);
        END;
        ELSE
            SET @OQACheckDefectName = @OQACheckDefectId;

        INSERT  INTO OQACheckDefect ( OQACheckDefectId, OQACheckDefectName, SOName, MOName, WorkShop, LotId, LotSN,
                                      CheckObj, CheckResult, CheckDefect, LotQty, Operator, WorkcenterId,PositionNumber,
									 PanelNumber, PCNChange, DefectType)
        VALUES  ( @OQACheckDefectId, @OQACheckDefectName, @SOName, @MOName, @WorkShop, @LotId, @InputNumber, @CheckObj,
                  @CheckResult, @CheckDefect, @LotQty, @PersonNumber, @WorkcenterId,@PositionNumber,
				  @PassQuantity*@Panles, @PCNChange, @DefectTypeDesc);
        SET @CheckQty += 1;
        SELECT  '' AS InputNumber, @MOName AS MOName, ( ISNULL(@LotQty, 0) ) AS LotQty,
                @WorkcenterName AS WorkcenterName, @WorkcenterId AS WorkcenterId, @ProductName AS ProductName,
                ( ISNULL(@CheckQty, 0) ) AS CheckQty, @SOName AS RemarkDesc
		,
		@PassQuantity AS PassQuantity, 
		CASE WHEN (@CheckQuantity - @PassQuantity) < 0 THEN 0 
        ELSE (@CheckQuantity - @PassQuantity) 
		END AS CheckQuantity,
	@PanelNumber AS PanelNumber ,
	'' AS DefectType   --2026-11-18：扫描成功后回带空串清空下拉框（同 InputNumber 做法），下一条必须重新选择
		;
        IF @FirstComfirm = 1
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:工单没有做首件，请注意流程优化';
            SET @I_ExceptionFieldName = 'InputNumber';
            SELECT  @SaleCountryDesc AS RemarkDesc;
       RETURN -1;
        END;
        ELSE
        BEGIN
		--------------------------------------------------------------------------------------
  --          IF @IsRelease = 'Y'  AND ISNULL(@BurnNo,'')<>''
  --          BEGIN 
  --              IF EXISTS ( SELECT  1
  --                          FROM    dbo.Burnlot WITH ( NOLOCK )
  --                          WHERE   burnNO = @BurnNo )
  --              BEGIN
  --                  UPDATE  dbo.Burnlot
  --                  SET     burnNO = NULL
  --                  WHERE   burnNO = @BurnNo;
  --              END;

  --              IF EXISTS ( SELECT  1
  --                          FROM    dbo.BurningVehicleInfo WITH ( NOLOCK )
  --                          WHERE   BurnNo = @BurnNo AND ReleaseDate IS NULL )
  --              BEGIN
  --                  UPDATE  BurningVehicleInfo
  --                  SET     ReleaseDate = GETDATE(), PersonNumber = @PersonNumber
  --                  WHERE   BurnNo = @BurnNo AND ReleaseDate IS NULL;
  --              END;
  --          END; 
		--------------------------------------------------------------------------------------

		
           			-- 需求 2：四通道只统计 513C 单板；EXISTS 避免 MO 一工单多行时放大计数
			SELECT  @TConSMTVisual = SUM(CASE WHEN a.WorkShop = 'SMT' AND a.CheckObj = N'目检' THEN 1 ELSE 0 END),
					@TConSMTAppear = SUM(CASE WHEN a.WorkShop = 'SMT' AND a.CheckObj = N'外观' THEN 1 ELSE 0 END),
					@TConDIPFunc   = SUM(CASE WHEN a.WorkShop = 'DIP' AND a.CheckObj = N'功能' THEN 1 ELSE 0 END),
					@TConDIPAppear = SUM(CASE WHEN a.WorkShop = 'DIP' AND a.CheckObj = N'外观' THEN 1 ELSE 0 END)
			FROM    dbo.OQACheckDefect a WITH ( NOLOCK )
			WHERE   a.MOName = @MOName
					AND ISNULL(a.Iscancel, 0) = 0
					AND EXISTS ( SELECT 1
								 FROM   dbo.MO m WITH ( NOLOCK )
								 INNER JOIN dbo.Product pr WITH ( NOLOCK ) ON pr.ProductId = m.ProductId
								 WHERE  m.MOName = a.MOName
									AND pr.prdname LIKE N'513C%' );

			SET @I_ReturnMessage = 'ServerMessage:批号检验成功!'+ISNULL(@msg,'')+'节点为：' + RTRIM(@Specificationname);

			-- 需求 2：只有 513C 产品才追加 T-CON 四通道计数；其它产品按原流程正常返回提示（master 2026-11-05 明确）
			IF EXISTS ( SELECT  1
						FROM    dbo.MO m WITH ( NOLOCK )
								INNER JOIN dbo.Product pr WITH ( NOLOCK ) ON pr.ProductId = m.ProductId
						WHERE   m.MOName = @MOName
								AND pr.prdname LIKE N'513C%' )
			BEGIN
				SET @I_ReturnMessage = @I_ReturnMessage + @Enter
					+ RIGHT(@MOName, 10) + ' T-CON抽检 SMT:' + CAST(ISNULL(@TConSMTVisual, 0) AS VARCHAR(10))
					+ '，S外观:' + CAST(ISNULL(@TConSMTAppear, 0) AS VARCHAR(10))
					+ '，D功能:' + CAST(ISNULL(@TConDIPFunc, 0) AS VARCHAR(10))
					+ '，D外观:' + CAST(ISNULL(@TConDIPAppear, 0) AS VARCHAR(10));
			END;
            SET @I_ExceptionFieldName = 'InputNumber';
            SELECT  @SaleCountryDesc AS RemarkDesc;

			IF ISNULL(@msg,'')<>''
			RETURN -1
			ELSE 
            RETURN 0;
        END;
    END;
        
END;

