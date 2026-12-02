-- =============================================
-- Description: PCN 锁定镜像表加「上次群推送时间」列（需求2 防重用）
-- Remark: 通信正式 tongxin-mes-prod / dbo.PCNFirstArticle_Lock
--        该表由基板侧跨库写入（INSERT 显式列清单），新增可空列不影响基板写入。
--        幂等：已存在则跳过。
-- =============================================
IF COL_LENGTH('dbo.PCNFirstArticle_Lock', 'LastPushDate') IS NULL
BEGIN
    ALTER TABLE dbo.PCNFirstArticle_Lock
    ADD LastPushDate DATETIME NULL;

    IF NOT EXISTS (SELECT 1 FROM sys.extended_properties
                   WHERE major_id = OBJECT_ID('dbo.PCNFirstArticle_Lock')
                     AND minor_id = COLUMNPROPERTY(OBJECT_ID('dbo.PCNFirstArticle_Lock'), 'LastPushDate', 'ColumnId')
                     AND name = 'MS_Description')
        EXEC sp_addextendedproperty @name = N'MS_Description',
                                     @value = N'上次企业微信群推送时间（需求2：PCN锁定批号上线扫描群推送，防重复推送）',
                                     @level0type = N'SCHEMA', @level0name = N'dbo',
                                     @level1type = N'TABLE', @level1name = N'PCNFirstArticle_Lock',
                                     @level2type = N'COLUMN', @level2name = N'LastPushDate';
END
GO

-- =============================================
-- Description: 需求2 —— PCN 锁定批号群推送的参数配置
-- Remark: 通信正式 tongxin-mes-prod / dbo.SysParameter
--        幂等：按 ParameterName 判重，已存在则跳过。
-- =============================================

IF NOT EXISTS (SELECT 1 FROM dbo.SysParameter WHERE ParameterName = 'PCNLockPushEnabled')
    INSERT INTO dbo.SysParameter (ParameterName, ParameterDescription, ParameterValue, Protected, CreateDate)
    VALUES ('PCNLockPushEnabled', N'PCN锁定批号上线扫描群推送开关（1=启用）', '1', 0, GETDATE());

IF NOT EXISTS (SELECT 1 FROM dbo.SysParameter WHERE ParameterName = 'PCNLockPushWXKey')
    INSERT INTO dbo.SysParameter (ParameterName, ParameterDescription, ParameterValue, Protected, CreateDate)
    VALUES ('PCNLockPushWXKey', N'PCN锁定批号群推送的企业微信群机器人Key', '95f428fd-9be0-44ef-89be-738fa1888221', 0, GETDATE());

IF NOT EXISTS (SELECT 1 FROM dbo.SysParameter WHERE ParameterName = 'PCNLockPushWorkCodes')
    INSERT INTO dbo.SysParameter (ParameterName, ParameterDescription, ParameterValue, Protected, CreateDate)
    VALUES ('PCNLockPushWorkCodes', N'PCN锁定批号群推送的固定@工号列表（逗号分隔）；锁定人工号由基板 PCNFirstArticle.LockPersonNumber 自动带出', '1003214', 0, GETDATE());

IF NOT EXISTS (SELECT 1 FROM dbo.SysParameter WHERE ParameterName = 'PCNLockPushIntervalMin')
    INSERT INTO dbo.SysParameter (ParameterName, ParameterDescription, ParameterValue, Protected, CreateDate)
    VALUES ('PCNLockPushIntervalMin', N'PCN锁定批号群推送防重窗口（分钟）', '30', 0, GETDATE());
GO

-- =============================================
-- Description: PCN 锁定批号 —— 企业微信群推送（群消息 + @ 对应人员）
-- Remark: 2026-12-01 上线，配合「PCN 变更首件锁定批号在总装上线扫描时群推送」需求。
--        调用方：dbo.Txn_AssyUpLineScanX（AUPS / AUPS2 / Assy UpLineScanX 静态事务的扫描方法 02）
--        触发点：扫描命中 dbo.PCNFirstArticle_Lock 且 IsLocked = 1 的批号时。
--
--        推送内容按需求模板：
--            中兴PCN变更首件总装上线锁定通知
--            事件类型：批号锁定禁止总装上线扫描
--            批号 / 订单号 / 工单号 / 锁定原因 / 总装扫描时间
--            请尽快处理！@工号
--
--        @人员来源（两路合并去重）：
--            ① 锁定人工号：跨库取基板 [172.16.9.111].[OrBitXIZC].[dbo].[PCNFirstArticle].LockPersonNumber
--            ② 固定责任人工号：SysParameter 'PCNLockPushWorkCodes'（逗号分隔，可空）
--
--        参数（SysParameter，通信库）：
--            PCNLockPushEnabled    '1'=启用（缺省 0，不配则完全不推）
--            PCNLockPushWXKey      群机器人 Key
--            PCNLockPushWorkCodes  固定 @ 工号列表（逗号分隔）
--            PCNLockPushIntervalMin 防重窗口（分钟），同批号窗口内不重复推；缺省 30
--
--        防重：推送成功后写 dbo.PCNFirstArticle_Lock.LastPushDate。
--        本过程只做提醒，失败不阻断产线扫描 —— 异常一律吞掉并写 SqlProcedureIssueLog。
-- =============================================

IF OBJECT_ID(N'dbo.PCN_Lock_SendWXPush', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.PCN_Lock_SendWXPush AS BEGIN SET NOCOUNT ON; SELECT N'''' AS value; END');
GO

ALTER PROCEDURE [dbo].[PCN_Lock_SendWXPush]
    @LotSN    NVARCHAR(100) = '',   --被锁批号（镜像表 LotSN）
    @SOName   NVARCHAR(50)  = '',   --基板订单号
    @MOName   NVARCHAR(200) = '',   --基板工单号
    @ScanTime DATETIME      = NULL  --总装扫描时间
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

        DECLARE @Enabled VARCHAR(10) = '';
        DECLARE @WXKey VARCHAR(100) = '';
        DECLARE @FixedCodes VARCHAR(500) = '';
        DECLARE @IntervalMin INT = 30;
        DECLARE @LockPerson VARCHAR(50) = '';
        DECLARE @AllCodes VARCHAR(500) = '';
        DECLARE @WXMsg NVARCHAR(MAX) = '';
        DECLARE @WXReturn NVARCHAR(100) = '';
        DECLARE @WXResult INT = 0;
        DECLARE @Codes NVARCHAR(MAX) = '';

        -- ① 开关与参数
        SELECT @Enabled = ISNULL(MAX(ParameterValue), '')
        FROM   dbo.SysParameter WITH ( NOLOCK )
        WHERE  ParameterName = 'PCNLockPushEnabled';

        IF ISNULL(@Enabled, '') <> '1'
            RETURN 0;

        SELECT @WXKey = ISNULL(MAX(ParameterValue), '')
        FROM   dbo.SysParameter WITH ( NOLOCK )
        WHERE  ParameterName = 'PCNLockPushWXKey';

        IF ISNULL(@WXKey, '') = ''
            RETURN 0;

        SELECT @FixedCodes = ISNULL(MAX(ParameterValue), '')
        FROM   dbo.SysParameter WITH ( NOLOCK )
        WHERE  ParameterName = 'PCNLockPushWorkCodes';

        SELECT @IntervalMin = ISNULL(TRY_CONVERT(INT, MAX(ParameterValue)), 30)
        FROM   dbo.SysParameter WITH ( NOLOCK )
        WHERE  ParameterName = 'PCNLockPushIntervalMin';

        IF ISNULL(@IntervalMin, 0) <= 0
            SET @IntervalMin = 30;

        IF ISNULL(@LotSN, '') = ''
            RETURN 0;

        -- ② 防重：窗口内已推过则跳过
        IF EXISTS ( SELECT 1
                    FROM   dbo.PCNFirstArticle_Lock WITH ( NOLOCK )
                    WHERE  LotSN = @LotSN
                           AND ISNULL(IsLocked, 0) = 1
                           AND LastPushDate IS NOT NULL
                           AND LastPushDate > DATEADD(MINUTE, -@IntervalMin, GETDATE()) )
            RETURN 0;

        -- ③ @人员：锁定人工号（跨库）+ 固定责任人工号
        BEGIN TRY
            SELECT @LockPerson = ISNULL(MAX(ISNULL(LTRIM(RTRIM(p.LockPersonNumber)), '')), '')
            FROM   [172.16.9.111].[OrBitXIZC].[dbo].[PCNFirstArticle] p
            WHERE  p.LotSN = @LotSN
                   AND ISNULL(p.Iscancel, 0) = 0
                   AND ISNULL(p.IsLocked, 0) = 1;
        END TRY
        BEGIN CATCH
            -- 跨库不通：只 @ 固定名单，不阻断
            SET @LockPerson = '';
        END CATCH;

        SET @AllCodes = '';
        IF ISNULL(@LockPerson, '') <> ''
            SET @AllCodes = @LockPerson;

        IF ISNULL(@FixedCodes, '') <> ''
        BEGIN
            IF ISNULL(@AllCodes, '') = ''
                SET @AllCodes = @FixedCodes;
            ELSE
                SET @AllCodes = @AllCodes + ',' + @FixedCodes;
        END;

        -- ④ 消息正文
        SET @ScanTime = ISNULL(@ScanTime, GETDATE());

        SET @WXMsg =
            N'中兴PCN变更首件总装上线锁定通知' + CHAR(10) + CHAR(10) +
            N'事件类型：批号锁定禁止总装上线扫描' + CHAR(10) +
            N'批号：' + ISNULL(@LotSN, '') + CHAR(10) +
            N'订单号：' + ISNULL(@SOName, '') + CHAR(10) +
            N'工单号：' + ISNULL(@MOName, '') + CHAR(10) +
            N'锁定原因：中兴PCN首件未送客户检验' + CHAR(10) +
            N'总装扫描时间：' + CONVERT(NVARCHAR(19), @ScanTime, 120) + CHAR(10) +
            N'请尽快处理！';

        -- 正文带上 @工号 文本（便于群里直接看到要通知谁），去重后按逗号拼接
        IF ISNULL(@AllCodes, '') <> ''
        BEGIN
            DECLARE @CodeList TABLE (Code VARCHAR(50) NOT NULL PRIMARY KEY);

            INSERT INTO @CodeList (Code)
            SELECT DISTINCT LTRIM(RTRIM(s.Value))
            FROM   STRING_SPLIT(@AllCodes, ',') s
            WHERE  LTRIM(RTRIM(s.Value)) <> '';

            SELECT @Codes = STUFF((
                SELECT N'@' + t.Code
                FROM   @CodeList t
                ORDER  BY t.Code
                FOR XML PATH(N''), TYPE
            ).value(N'.', N'NVARCHAR(MAX)'), 1, 1, N'');

            SET @WXMsg = @WXMsg + @Codes;
        END;

        -- ⑤ 推送（@Workcode 由 OA 中转服务转成企微 @人）
        EXEC @WXResult = dbo.API_SendWXGroupMsg
                @Key = @WXKey,
                @Msg = @WXMsg,
                @Workcode = @AllCodes,
                @Type = 'text',
                @ReturnMessage = @WXReturn OUTPUT;

        -- ⑥ 记推送时间（防重）
        IF @WXResult = 0
        BEGIN
            UPDATE dbo.PCNFirstArticle_Lock
            SET    LastPushDate = GETDATE()
            WHERE  LotSN = @LotSN
                   AND ISNULL(IsLocked, 0) = 1;
        END;

        RETURN 0;
    END TRY
    BEGIN CATCH
        DECLARE @ErrNum INT = ERROR_NUMBER();
        DECLARE @ErrLine INT = ERROR_LINE();
        DECLARE @ErrMsg NVARCHAR(4000) = ERROR_MESSAGE();

        INSERT INTO dbo.SqlProcedureIssueLog
        (
            ProcName,
            IssueType,
            StepCode,
            Message,
            ErrNumber,
            ErrLine,
            ErrMessage,
            OrBitUserId
        )
        VALUES
        (
            N'PCN_Lock_SendWXPush',
            N'SQL_EXCEPTION',
            N'CATCH',
            N'PCN锁定批号群推送异常',
            @ErrNum,
            @ErrLine,
            @ErrMsg,
            NULL
        );

        -- 只提醒不阻断：吞掉异常，产线扫描照常
        RETURN 0;
    END CATCH
END;
GO


-- =============================================
-- Author:		<MrTan>
-- Create date: <2024-05-31>
-- Description:	<整机段组装上线扫描>
-- =============================================
ALTER PROCEDURE [dbo].[Txn_AssyUpLineScanX]
    @I_Sender NVARCHAR(200) = '' , --客户端执行按钮
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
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
    @I_Parameter NVARCHAR(100) = '' , 		--插件参数	
    @MOName NVARCHAR(50) = '' ,            --工单号
    @WorkUnit NVARCHAR(20) = '' ,          --制造单位
    @CollectGroup VARCHAR(10) = '' ,       --采集组
    @Operator NVARCHAR(50) = '' ,          --操作员
    @LotSN NVARCHAR(50) = '' ,             --产品条码
    @ItemValue NVARCHAR(50) = '' ,         --采集项内容       
    @WorkflowDefectId VARCHAR(12) = '' ,
    @WaitTime INT = 0 ,
    @StartTime DATETIME = NULL
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    DECLARE @return_value INT;
    DECLARE @TxnCode VARCHAR(10);
    DECLARE @Date DATETIME;
    DECLARE @DataChainId CHAR(12);
    DECLARE @MESTxnObjectName NVARCHAR(50);  --事务对象名称
    DECLARE @MESTxnObjectId CHAR(12);       --事务对象ID
    DECLARE @MESTxnObjectDesc NVARCHAR(100);
    DECLARE @MOId CHAR(12);
    DECLARE @ProductId CHAR(12);
    DECLARE @ProductName NVARCHAR(50);
    DECLARE @WorkcenterName NVARCHAR(50);
    DECLARE @MOQtyRequired FLOAT;
    DECLARE @LotSpecificationName NVARCHAR(50);
    DECLARE @LotId CHAR(12);
    DECLARE @LotStatus CHAR(1);
    DECLARE @LotVersion INT;
    DECLARE @LotQty FLOAT;
    DECLARE @LotProductId CHAR(12);
    DECLARE @WorkcenterId CHAR(12);
    DECLARE @WorkflowId CHAR(12);
    DECLARE @WorkflowStepId CHAR(12);
    DECLARE @LotSpecificationId CHAR(12);
    DECLARE @ItemName NVARCHAR(50);
    DECLARE @CollectScanTempId CHAR(12);
    DECLARE @CollectSettingId CHAR(12);
    DECLARE @DataChainAssemblyId CHAR(12);
    DECLARE @CollectSN NVARCHAR(50);
    DECLARE @ScanTempCount INT;
    DECLARE @CollectCount INT;
    DECLARE @CollectGroupCount INT;
    DECLARE @SpecificationId CHAR(12);
    DECLARE @Sequence INT;                   --采集项的顺序
    DECLARE @AssemblyTime DATETIME;
    DECLARE @FinishQty INT;
    DECLARE @IssueAss BIT;
    DECLARE @NextItemName NVARCHAR(50);
    DECLARE @NextCollectGroup NVARCHAR(50);
    DECLARE @CollectProductId CHAR(12);
    DECLARE @DCGroup VARCHAR(10);           --数据采集组
    DECLARE @WarningQty INT;
    DECLARE @IsCheckMaterial BIT;           --是否检查物料 0 否 1 是
    DECLARE @ScanQty INT;                   --资源扫描数
    DECLARE @IsFlag BIT;					   --标识
    DECLARE @bosasn VARCHAR(50);
    DECLARE @headsn CHAR(3);
    DECLARE @startstr INT; 
    DECLARE @strlen INT;
    DECLARE @wifisn CHAR(50);
    DECLARE @wificheck BIT;
    DECLARE @ObjectSpecificationid VARCHAR(12)= '';
	DECLARE @ProductioninfoId CHAR(12)='';
    DECLARE @PCN_SOName NVARCHAR(50);           --基板订单号（PCN 首件锁定镜像表）
    DECLARE @PCN_MOName NVARCHAR(200);          --基板工单号（PCN 首件锁定镜像表）

	--定义赋初始值一般写的循环外面  add li xian 
    DECLARE @ProductidMa NVARCHAR(200);--产品归属表里面的产品id
    DECLARE @Ma_no NVARCHAR(50); --BOSASN对应的bosa料号
    DECLARE @IsZX NVARCHAR(50); --获取到MO里面是不是中兴的工单的判断值

    SET @return_value = -1;
    SET @I_ExceptionFieldName = 'ItemValue';
    SET @TxnCode = 'DC';
    SET @MESTxnObjectName = 'Assy UpLineScan';
    SET @Date = GETDATE();
    SET @WorkUnit = '包装';
    SET @IsCheckMaterial = 0;
    SET @SpecificationId = '';
    SET @MESTxnObjectId = '';
    SET @MESTxnObjectDesc = '';
    SET @SpecificationId = '';
    SET @LotId = '';
    SET @LotStatus = '';
    SET @LotVersion = '';
    SET @LotQty = 0;
    SET @LotProductId = '';
    SET @WorkflowId = '';
    SET @WorkflowStepId = '';
    SET @LotSpecificationId = '';
    SET @LotSpecificationName = '';
    SET @ScanTempCount = 0;
    SET @CollectCount = 0;
    SET @CollectGroupCount = 0;
    SET @CollectSN = '';
    SET @DataChainAssemblyId = '';
    SET @CollectSettingId = '';
    SET @CollectScanTempId = '';
    SET @MOId = '';
    SET @ProductId = '';
    SET @ProductName = '';
    SET @WorkcenterId = '';
    SET @WorkcenterName = '';
    SET @ItemName = '';
    SET @MOQtyRequired = 0;
    SET @FinishQty = 0;
    SET @IssueAss = 0;
    SET @NextItemName = '';
    SET @NextCollectGroup = '';
    SET @CollectProductId = '';
    SET @DCGroup = '';
    SET @WarningQty = 0;
    SET @ScanQty = 0;
    SET @IsFlag = 0;
    SET @wificheck = '';

    SET @LotSN = UPPER(LTRIM(RTRIM(@LotSN)));
    SET @ItemValue = UPPER(LTRIM(RTRIM(@ItemValue)));

	--拦截管控
	--IF EXISTS(SELECT TOP  1 1 FROM dbo.ImportExcelCommon WHERE SyncGUID='5622ed5f-f59a-4889-87b8-ed8ca0ed5571' AND Col_1=@ItemValue)
	--BEGIN
	--	select '' as LotSN,'' as ItemValue,'error.png' as WarnImage
	--	set @I_ReturnMessage='ServerMessage:品质要求异常PCB板拦截：'+ISNULL(@ItemValue,'')	
	--	return -1
	--END

	PRINT @ItemName

				  

	IF EXISTS ( SELECT 1 FROM dbo.PCBExceptionLock WHERE LotSN = @ItemValue AND LockStatus=1 )
	BEGIN
		SET @I_ReturnMessage = 'ServerMessage:采集项条码存在问题，请与工程确认'
		RETURN -1;
	END

	IF EXISTS(SELECT 1 FROM dbo.DataChainAssembly WHERE CollectSN = @ItemValue AND IsCancel =0 AND SpecificationId='SPE100000183' ) --组装上线 不允许重复采集
	BEGIN
			SET @I_ReturnMessage = 'ServerMessage:采集条码['+@ItemValue+']已被采集，请勿重复采集'
		RETURN -1;

	END

	IF EXISTS(SELECT 1 FROM dbo.QMSLineStop WHERE MOName=@MOName AND AlarmType='21')
	BEGIN

		
			SELECT   @I_ReturnMessage = 'ServerMessage:QMS系统发起停线，单号：'+LineStopNo
			FROM dbo.QMSLineStop WHERE MOName=@MOName AND AlarmType='21'
		RETURN -1;

	END


		--维修过的产品必须都维修出库 
	IF  EXISTS(SELECT 1 FROM dbo.RepairList WHERE lotsn = @ItemValue)
	AND  EXISTS(SELECT 1 FROM dbo.DCRepairRecord WHERE LotSN=@ItemValue)
	BEGIN
		IF  NOT EXISTS(SELECT 1 FROM dbo.RepairList WHERE LotSN=@ItemValue AND IsOK=1)
		BEGIN
        
			  SELECT  '' AS LotSN, '' AS ItemValue, 'error.png' AS WarnImage;

			SET @I_ReturnMessage = 'ServerMessage:Say{FAIL.wav}条码 [' + @ItemValue + '] 维修后未进行出库扫描!';
			RETURN -1;

		END

	END

		IF  EXISTS(SELECT 1 FROM dbo.RepairListAPP WHERE lotsn = @ItemValue)
	AND  EXISTS(SELECT 1 FROM dbo.DCRepairRecord WHERE LotSN=@ItemValue)
	BEGIN
		IF  NOT EXISTS(SELECT 1 FROM dbo.RepairListapp WHERE LotSN=@ItemValue AND IsOK=1)
		BEGIN
        
			  SELECT  '' AS LotSN, '' AS ItemValue, 'error.png' AS WarnImage;

			SET @I_ReturnMessage = 'ServerMessage:Say{FAIL.wav}条码 [' + @ItemValue + '] 外观维修后未进行出库扫描!';
			RETURN -1;

		END

	END





	-----------BOSA条码为风险品，请先隔离并通知品质-------------
	--IF EXISTS(SELECT 1 FROM dbo.[NGBosa$] WHERE BOSA= @ItemValue)
	--BEGIN
    
	--	SET @I_ReturnMessage = 'ServerMessage:采集条码['+@ItemValue+']为BOSA风险品，请先隔离并通知品质'
	--	RETURN -1;
	

	--END
    
    

    SET @startstr = 0;
    SET @headsn = '';
    SET @strlen = 0;
		--IF @I_Sender ='CheckLotsnScan' 
		--BEGIN
				
		--		SET @I_ExceptionFieldName='ItemValue'
		--        SET @I_ReturnMessage = 'ServerMessage:附件扫描超时!';
		--		SELECT '' AS LotSN,'' AS ItemValue,'0' AS StartTime				

		--   RETURN -1;
	 --   END

	 --SELECT * FROM lot WHERE lotsn ='782E56348B57'

    SELECT  @MOId = MOId,@ProductId=ProductId
    FROM    MO WITH ( NOLOCK )
    WHERE   MOName = @MOName;


    IF ISNULL(@MOId, '') = ''
    BEGIN
        SET @I_ExceptionFieldName = 'ItemValue';
        SET @I_ReturnMessage = 'ServerMessage:没有找到有效的工单号A!';
        SELECT  '' AS Seq, '' AS CollectItemName, '' AS CollectSN; 
        SELECT  '' AS ItemValue, '' AS ItemValue;	
				
        RETURN -1;	
    END;





    SET @LotId = '';
    SELECT TOP 1
            @LotId = LotId, @SpecificationId = SpecificationId
    FROM    Lot WITH ( NOLOCK )
    WHERE   LotSN = @ItemValue AND isnull(ProductId,'')<>'';
	--WHERE   LotSN = @ItemValue AND LEFT(@ItemValue, 3) NOT IN ( '515', '514', '511' );

 --   IF ISNULL(@LotId, '') <> '' --先拿主批号
 --   BEGIN
 --       SET @LotSN = @ItemValue;
 --       SELECT  @MESTxnObjectId = MESTxnObjectId, @MESTxnObjectDesc = MESTxnObjectDesc
 --       FROM    dbo.MESTxnObject
 --       WHERE   MESTxnObjectName = @MESTxnObjectName;

	----检查是否已维护事务规程
 ----                IF NOT EXISTS ( SELECT TOP 1 MESTxnObjectSpecificationId
 ----                                   FROM dbo.MESTxnObjectSpecification
 ----                                   WHERE MESTxnObjectId=@MESTxnObjectId ) OR ( SELECT COUNT(MESTxnObjectSpecificationId)
 ----                                                                                   FROM dbo.MESTxnObjectSpecification
 ----                                                                                   WHERE MESTxnObjectId=@MESTxnObjectId )>1
 ----                   BEGIN
	----				     SELECT  '' AS Seq, '' AS CollectItemName, '' AS CollectSN 
 ----                         SELECT '' AS LotSN, '' AS ItemValue, 'error.png' AS WarnImage;

 ----                         SET @I_ReturnMessage='ServerMessage:Say{FAIL.wav}事务 ['+@MESTxnObjectDesc+'] 规程没有维护，请检查!';
 ----                         RETURN -1;
 ----                   END;
	----				select top 1 @ObjectSpecificationid=SpecificationId from MESTxnObjectSpecification where MESTxnObjectId=@MESTxnObjectId

	------检查事务对象规程是否为空
	----			if ISNULL(@SpecificationId,'')=''
	----			begin		
	----			    SELECT  '' AS Seq, '' AS CollectItemName, '' AS CollectSN 
	----				select '' as LotSN,'' as ItemValue,'error.png' as WarnImage
	----				set @I_ReturnMessage='ServerMessage:Say{FAIL.wav}MES事务对象 ['+@MESTxnObjectName+'] 规程为空,请维护!'
	----				set @I_ExceptionFieldName='MOName'	
	----				return -1
	----			END
	----			if ISNULL(@ObjectSpecificationid,'')=''
	----			begin		
	----			    SELECT  '' AS Seq, '' AS CollectItemName, '' AS CollectSN 
	----				select '' as LotSN,'' as ItemValue,'error.png' as WarnImage
	----				set @I_ReturnMessage='ServerMessage:Say{FAIL.wav}MES事务对象 ['+@MESTxnObjectName+']没有维护!'
	----				set @I_ExceptionFieldName='MOName'	
	----				return -1
	----			END
 ----               IF @SpecificationId <> @ObjectSpecificationid 
	----			BEGIN
	----			   SELECT  '' AS Seq, '' AS CollectItemName, '' AS CollectSN 
 ----                  select '' as LotSN,'' as ItemValue,'error.png' as WarnImage
	----				set @I_ReturnMessage='ServerMessage:Say{FAIL.wav}批号不在['+@MESTxnObjectName+'] 规程节点上请检查!'
	----				set @I_ExceptionFieldName='ItemValue'	
	----				return -1
	----			end
	
	--			--检查资源或者用户是否允许操作此规程
				


                
 --       SELECT  MO_CollectSetting.Sequence, CollectItem.CollectItemName, CollectScanTemp.CollectSN
 --       FROM    MO_CollectSetting(NOLOCK)
 --       INNER JOIN CollectItem(NOLOCK) ON CollectItem.CollectItemId = MO_CollectSetting.CollectItemId
 --       LEFT JOIN CollectScanTemp(NOLOCK) ON CollectScanTemp.CollectSettingId = MO_CollectSetting.MO_CollectSettingId AND CollectScanTemp.MOId = @MOId AND WorkcenterId = @WorkcenterId AND CollectScanTemp.LotSN = @LotSN
 --       WHERE   MO_CollectSetting.MOId = @MOId AND MO_CollectSetting.SpecificationId = @SpecificationId AND MO_CollectSetting.CollectGroup = @CollectGroup
 --       ORDER BY MO_CollectSetting.Sequence;
 --       SELECT  @ItemValue AS Lotsn, '' AS ItemValue;
 --       SET @I_ReturnMessage = 'ServerMessage:请开始附件扫描!';
 --       RETURN 0;
 --   END;

    IF ISNULL(@LotSN, '') = ''
    BEGIN
        SET @I_ExceptionFieldName = 'LotSN';
        SET @I_ReturnMessage = 'ServerMessage:请重新扫描主批号!';
        SELECT  '' AS Seq, '' AS CollectItemName, '' AS CollectSN; 
        SELECT  '' AS ItemValue, '' AS lotsn;					
        RETURN -1;	
    END;

	--获取预警数
    SELECT  @WarningQty = ISNULL(ParameterValue, 0)
    FROM    SysParameter(NOLOCK)
    WHERE   ParameterName = '[Put Material Warning Qty]';

	--是否需要上料检查
    SELECT  @IsCheckMaterial = ISNULL(ParameterValueEx, 0)
    FROM    SysParameter(NOLOCK)
    WHERE   ParameterName = '[Material Check]' AND ParameterValue = @WorkUnit;

	--检查资源是否已维护
     --   SELECT  'okface.png' AS WarnImage;
	--if ISNULL(@I_ResourceId,'')=''
	--begin
	--	select '' as LotSN,'' as ItemValue ,'error.png' as WarnImage
	----	set @I_ReturnMessage='ServerMessage:Say{FAIL.wav}资源 ['+@I_ResourceName+'] 未在 MES 维护，请检查!'
	--	return -1
	--end
    SET @headsn = LEFT(@ItemValue, 3);
	-- 检查是不组装上线的pcb板是否有维修记录。
    IF @headsn IN ( '515', '514', '512', '513' )
    BEGIN
        IF EXISTS ( SELECT TOP 1
                            1
                    FROM    dbo.WorkflowDefect
                    WHERE   PCB_SN = @ItemValue AND IsExe = 0 )
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:Say{FAIL.wav}PCB 板 [' + @ItemValue + '] 有不良记录，但没有维修记录，请检查!';
        END; 
    END;
	

	--获取资源、线别信息
    SELECT  @WorkcenterId = a.WorkcenterId, @WorkcenterName = b.WorkcenterName
    FROM    dbo.SysUser a (NOLOCK)
    INNER JOIN Workcenter b (NOLOCK) ON b.WorkcenterId = a.WorkcenterId
    WHERE   a.UserId = @I_OrBitUserId;

    IF ISNULL(@WorkcenterId, '') = ''
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:Say{FAIL.wav}资源 [' + @I_ResourceName + '] 未维护线别!';
        RETURN -1;
    END;
	
	--检查是否为空
    IF ISNULL(@MOName, '') = ''
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:Say{FAIL.wav}请输入工单号!';
        SET @I_ExceptionFieldName = 'MOName';
        SELECT  '' AS Operator, '' AS LotSN, 'error.png' AS WarnImage;
        RETURN -1;
    END;

	---判断操作员是否为空
    IF ISNULL(@ItemValue, '') = ''
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:Say{FAIL.wav}请输入采集项!';
        SELECT  '' AS ItemValue, 'error.png' AS WarnImage;
        RETURN -1;
    END;

	--检查工号是否存在
    IF NOT EXISTS ( SELECT TOP 1
                            PersonInfoId
                    FROM    PersonInfo(NOLOCK)
                    WHERE   PersonNumber = @Operator AND IsActivity = 1 )
    BEGIN
        SELECT  '' AS Operator, '' AS LotSN, '' AS ItemValue, 'error.png' AS WarnImage;

        SET @I_ReturnMessage = 'ServerMessage:Say{FAIL.wav}操作员工号 [' + @Operator + '] 无效，请检查!';
        SET @I_ExceptionFieldName = 'Operator';
        RETURN -1;
    END;
	
	--获取工单信息
    SELECT  @MOId = MOId, @ProductId = ProductId, @MOQtyRequired = MOQtyRequired
    FROM    MO(NOLOCK)
    WHERE   MO.MOName = @MOName;
	
	--获取工单采集项设置标识 smf 2016-07-18 update
    IF EXISTS ( SELECT  MO_CollectSettingId
                FROM    dbo.MO_CollectSetting(NOLOCK)
                WHERE   MOId = @MOId )
    BEGIN
        SET @IsFlag = 1;
    END;
    
	--获取产品信息
    SELECT  @ProductName = b.ProductName, @wificheck = a.IsWIFICHECK
    FROM    Product a WITH ( NOLOCK )
    INNER JOIN ProductRoot b ON b.ProductRootId = a.ProductRootId
    WHERE   a.ProductId = @ProductId;

	-- 检查 WIFI 校准
    IF ISNULL(@wificheck, 0) = 1
    BEGIN
		SELECT  @startstr = CHARINDEX('/', @ItemValue), @strlen = LEN(@ItemValue);

		IF (@headsn = '515' OR @headsn = '514') AND @startstr >= 5 AND @strlen >= 13
		BEGIN
			SET @wifisn = RIGHT(@ItemValue, @strlen - @startstr);
	
			if not exists( select top 1 DCTestResultid from orbitxizcch.dbo.DCTestResult where barcode = @wifisn and TotalResult = 0)
			begin
				select '' as ItemValue,'error.png' as WarnImage
				set @I_ReturnMessage='ServerMessage:Say{FAIL.wav}WIFI 没有进行校准！不能进行组装 ['+@Operator+'] ，请退回!' + @wifisn + @ItemValue
				set @I_ExceptionFieldName='ItemValue'
				return -1
			end
	     
			UPDATE  Lot
			SET     CustomerLotSN = RTRIM(@wifisn)
			WHERE   LotSN = @LotSN;
		END;
    END;

	DECLARE @FindLotSN VARCHAR(80)= '';

	---------------------------------------------------------------多码识别-jxl20210915
	--如果扫描的非主批号，则根据对照信息或者根据唯一性字段查找对应的主批号
    IF NOT EXISTS ( SELECT  1
                    FROM    Lot WITH ( NOLOCK )
                    WHERE   LotSN = @LotSN )
    BEGIN
		--根据扫描的字段，去查找对应的主批号，如果存在，则返回主批号，否则，则返回扫描的条码
        --EXEC @return_value = [dbo].[LotContrastDoMethod]
        EXEC @return_value = [dbo].[OtherSNFindLotSN]
            @ScanLotSN = @LotSN ,     --扫描的条码
            @MainLotSN = @FindLotSN OUTPUT;  --返回的主批号

        IF ISNULL(@FindLotSN, '') <> ''
            SET @LotSN = @FindLotSN;
    END;


	
	--获取 Lot 信息
    SELECT  @LotId = LotId, @LotVersion = LotVersion, @LotQty = Qty, @LotStatus = LotStatus, @LotProductId = ProductId,
            @WorkflowId = WorkflowId, @WorkflowStepId = WorkflowStepId, @LotSpecificationId = SpecificationId,
            @IssueAss = IssueAss
    FROM    Lot WITH ( NOLOCK )
    WHERE   LotSN = @LotSN;

    IF ISNULL(@LotId, '') = ''
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:Say{FAIL.wav}产品条码 [' + @LotSN + '] 不存在，请检查!';
        SET @I_ExceptionFieldName = 'LotSN';
        SELECT  '' AS LotSN, '' AS ItemValue, 'error.png' AS WarnImage;
        RETURN -1;
    END;

    IF EXISTS ( SELECT TOP 1
                        1
                FROM    dbo.LockSN WITH ( NOLOCK )
                WHERE   assylotid = @LotId )
    BEGIN
        UPDATE  dbo.LockSN
        SET     assylotid = ''
        WHERE   assylotid = @LotId;
    END;

	--检查LotSN是否被锁定 1代表可用，0代表锁定
    IF ISNULL(@LotStatus, 1) <> '1'
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:Say{FAIL.wav}产品条码 [ ' + @LotSN + ' ] 状态不可用，无法对其操作!';	
		
        SELECT  '' AS LotSN, '' AS ItemValue, 'error.png' AS WarnImage;
        RETURN -1;
    END;

	--检查本产品条码是否被【中兴PCN变更首件】锁定（通信侧镜像表）
    IF EXISTS ( SELECT  1
                FROM    dbo.PCNFirstArticle_Lock WITH ( NOLOCK )
                WHERE   IsLocked = 1
                        AND LotSN = @ItemValue)
    BEGIN
        -- 取锁定记录里的基板订单号 / 基板工单号（2026-11-30 实测 10 条锁定行两列均有值）
        SET @PCN_SOName = '';
        SET @PCN_MOName = '';
        BEGIN TRY
            SELECT  @PCN_SOName = ISNULL(MAX(ISNULL(LTRIM(RTRIM(SOName)), '')), ''),
                    @PCN_MOName = ISNULL(MAX(ISNULL(LTRIM(RTRIM(MOName)), '')), '')
            FROM    dbo.PCNFirstArticle_Lock WITH ( NOLOCK )
            WHERE   IsLocked = 1
                    AND LotSN = @ItemValue;
        END TRY
        BEGIN CATCH
            SET @PCN_SOName = '';
            SET @PCN_MOName = '';
        END CATCH;

        SET @I_ReturnMessage = 'ServerMessage:Say{FAIL.wav}产品条码[' + @LotSN + ']已被【中兴PCN变更首件】锁定，首件尚未还回，暂不可上线!基板订单【' + @PCN_SOName + '】基板工单【' + @PCN_MOName + '】';

        -- 需求2：PCN 锁定批号在总装上线扫描时群推送（企业微信群机器人 + @对应人员）
        --   · 推送过程内部已吞掉全部异常，这里再包一层：推送失败也绝不阻断拦截
        --   · 消息模板 / @人员来源 / 防重 见 dbo.PCN_Lock_SendWXPush
        BEGIN TRY
            EXEC dbo.PCN_Lock_SendWXPush
                    @LotSN = @ItemValue,
                    @SOName = @PCN_SOName,
                    @MOName = @PCN_MOName,
                    @ScanTime = GETDATE();
        END TRY
        BEGIN CATCH
            -- 静默：推送异常不影响拦截提示
        END CATCH;
        SELECT  '' AS LotSN, '' AS ItemValue, 'error.png' AS WarnImage;
        RETURN -1;
    END;


	--获取 Lot 规程名称
    SELECT  @LotSpecificationName = a.SpecificationName
    FROM    SpecificationRoot a(NOLOCK)
    INNER JOIN Specification b ON a.DefaultSpecificationId = b.SpecificationId
    WHERE   b.SpecificationId = @LotSpecificationId;

	--根据事物对象规程，判断检查采集项中是否有维护
    SELECT  @MESTxnObjectId = MESTxnObjectId, @MESTxnObjectDesc = MESTxnObjectDesc
    FROM    MESTxnObject(NOLOCK)
    WHERE   MESTxnObjectName = @MESTxnObjectName;

    SELECT  @SpecificationId = SpecificationId
    FROM    MESTxnObjectSpecification(NOLOCK)
    WHERE   MESTxnObjectId = @MESTxnObjectId;

    IF ISNULL(@SpecificationId, '') <> ISNULL(@LotSpecificationId, '')
    BEGIN	
		--删除中间表数据
		
        DELETE  FROM CollectScanTemp
        WHERE   LotSN = @LotSN AND ResourceId = @I_ResourceId;
	

        SELECT  '' AS LotSN, '' AS ItemValue, @WorkflowDefectId AS WorkflowDefectId, 'error.png' AS WarnImage;
		
        SET @I_ReturnMessage = 'ServerMessage:Say{FAIL.wav}事务 [ ' + @MESTxnObjectDesc + ' ] 不允许操作此规程 [ ' + @LotSpecificationName + ' ]!';	
        SET @I_ExceptionFieldName = 'LotSN';
        RETURN -1;	
    END;

		--查询出采集项中1条数据
        SELECT TOP 1
                @CollectSettingId = a.Product_CollectSettingId, @ItemName = b.CollectItemName,
                @SpecificationId = a.SpecificationId, @Sequence = Sequence,
                @CollectProductId = a.ItemProductId
        FROM    Product_CollectSetting a (NOLOCK)
        INNER JOIN CollectItem b (NOLOCK) ON b.CollectItemId = a.CollectItemId
        WHERE   ProductId = @ProductId 
		AND a.SpecificationId = @SpecificationId 
		AND a.CollectGroup = @CollectGroup 
		AND a.Product_CollectSettingId NOT IN (
												SELECT  CollectSettingId
												FROM    CollectScanTemp
												WHERE   LotSN = @LotSN AND WorkcenterId = @WorkcenterId AND SpecificationId = @SpecificationId 
											  )
        ORDER BY a.Sequence;


		IF  ISNULL(@ItemName,'')=''
		--查询出采集项中1条数据
		 SELECT TOP 1
                @CollectSettingId = a.MO_CollectSettingId, @ItemName = b.CollectItemName,
                @SpecificationId = a.SpecificationId, @Sequence = Sequence,
                @CollectProductId = a.ItemProductId
        FROM    MO_CollectSetting a (NOLOCK)
        INNER JOIN CollectItem b(NOLOCK) ON b.CollectItemId = a.CollectItemId
        WHERE   MOId = @MOId AND a.SpecificationId = @SpecificationId AND a.CollectGroup = @CollectGroup 
		AND a.MO_CollectSettingId NOT IN (
											SELECT  CollectSettingId
											FROM    CollectScanTemp
											WHERE   LotSN = @LotSN 
											AND WorkcenterId = @WorkcenterId 
											AND MOId = @MOId 
											AND SpecificationId = @SpecificationId 
				)
        ORDER BY a.Sequence;


		--如果是光机板
	IF EXISTS(SELECT  1 FROM lot a INNER JOIN mo b WITH(NOLOCK) ON b.MOId = a.MOId 
	             INNER JOIN dbo.TypeCodeitem c WITH(NOLOCK) ON c.TypeCodeItemeType=b.MOName
				 WHERE a.LotSN=@ItemValue AND c.TypeCodeId='TPCX0000002R') AND  @ItemName  ='光机SN'
	BEGIN
		
		--检查光机是否装箱
		IF NOT EXISTS(SELECT 1 FROM dbo.ShipBoxStatic WITH(NOLOCK) WHERE lotsn = @ItemValue)
		BEGIN
			SET @I_ReturnMessage = 'ServerMessage:光机条码未过装箱节点，请确认'
			RETURN -1;
		END



	END


	-- 如果是是按品号维护的 那么就进行如下检查  
		IF EXISTS(SELECT  1 FROM lot a INNER JOIN mo b WITH(NOLOCK) ON b.MOId = a.MOId 
		         INNER JOIN product cc (NOLOCK) ON cc.ProductId=b.ProductId
	             INNER JOIN dbo.TypeCodeitem c WITH(NOLOCK) ON c.TypeCodeItemeType=cc.productname_
				 WHERE a.LotSN=@ItemValue AND c.TypeCodeId='TPCX0000002R') AND  @ItemName  ='光机SN'
	BEGIN
		
		--检查光机是否装箱
		IF NOT EXISTS(SELECT 1 FROM dbo.ShipBoxStatic WITH(NOLOCK) WHERE lotsn = @ItemValue)
		BEGIN
			SET @I_ReturnMessage = 'ServerMessage:光机条码未过装箱节点，请确认'
			RETURN -1;
		END



	END



	--默认是按产品采集项组装 smf update 2016-07-18
    IF ISNULL(@IsFlag, 0) = 0
    BEGIN

		--检查中间表是否有扫入采集项
        IF EXISTS ( SELECT TOP 1
                            CollectScanTempId
                    FROM    CollectScanTemp(NOLOCK)
                    WHERE   LotSN = @LotSN AND ResourceId = @I_ResourceId AND CollectSN = @ItemValue AND SpecificationId = @SpecificationId )
        BEGIN
			--返回网格数据
            SELECT  a.Sequence, b.CollectItemName, c.CollectSN
            FROM    Product_CollectSetting a(NOLOCK)
            INNER JOIN CollectItem b(NOLOCK) ON b.CollectItemId = a.CollectItemId
            LEFT JOIN CollectScanTemp c(NOLOCK) ON c.CollectSettingId = a.Product_CollectSettingId AND c.MOId = @MOId AND c.LotSN = @LotSN AND WorkcenterId = @WorkcenterId
            WHERE   a.ProductId = @ProductId AND a.SpecificationId = @SpecificationId AND a.CollectGroup = @CollectGroup
            ORDER BY a.Sequence;
		
            SELECT  '' AS ItemValue, 'error.png' AS WarnImage;

            SET @I_ReturnMessage = 'ServerMessage:Say{FAIL.wav}该采集项 [' + @ItemValue + '] 已扫描,请继续扫描其他采集项!';
            RETURN -1;
        END;

		--查询出采集项中1条数据
        SELECT TOP 1
                @CollectSettingId = a.Product_CollectSettingId, @ItemName = b.CollectItemName,
                @SpecificationId = a.SpecificationId, @Sequence = Sequence,
                @CollectProductId = a.ItemProductId
        FROM    Product_CollectSetting a (NOLOCK)
        INNER JOIN CollectItem b (NOLOCK) ON b.CollectItemId = a.CollectItemId
        WHERE   ProductId = @ProductId 
		AND a.SpecificationId = @SpecificationId 
		AND a.CollectGroup = @CollectGroup 
		AND a.Product_CollectSettingId NOT IN (
												SELECT  CollectSettingId
												FROM    CollectScanTemp
												WHERE   LotSN = @LotSN AND WorkcenterId = @WorkcenterId AND SpecificationId = @SpecificationId 
											  )
        ORDER BY a.Sequence;




		PRINT @ItemName

		
	----如果是光机板
	--IF EXISTS(SELECT  1 FROM lot a INNER JOIN mo b WITH(NOLOCK) ON b.MOId = a.MOId 
	--             INNER JOIN dbo.TypeCodeitem c WITH(NOLOCK) ON c.TypeCodeItemeType=b.MOName
	--			 WHERE a.LotSN=@ItemValue AND c.TypeCodeId='TPCX0000002R')
	--BEGIN
		
	--	--检查光机是否装箱
	--	IF NOT EXISTS(SELECT 1 FROM dbo.ShipBoxStatic WITH(NOLOCK) WHERE lotsn = @ItemValue)
	--	BEGIN
	--		SET @I_ReturnMessage = 'ServerMessage:光机条码未过装箱节点，请确认'
	--		RETURN -1;
	--	END



	--END


		--检查是否已扫描完
        IF ISNULL(@CollectSettingId, '') = ''
        BEGIN
			--返回网格数据
            SELECT  a.Sequence, b.CollectItemName, c.CollectSN
            FROM    Product_CollectSetting a (NOLOCK)
            INNER JOIN CollectItem b (NOLOCK) ON b.CollectItemId = a.CollectItemId
            LEFT JOIN CollectScanTemp c(NOLOCK) ON	c.CollectSettingId = a.Product_CollectSettingId 
													AND c.MOId = @MOId 
													AND WorkcenterId = @WorkcenterId 
													AND c.LotSN = @LotSN
            WHERE   a.ProductId = @ProductId AND a.SpecificationId = @SpecificationId AND a.CollectGroup = @CollectGroup
            ORDER BY a.Sequence;
				
            SET @I_ReturnMessage = 'ServerMessage:Say{FAIL.wav}采集项已扫描完成，不允许再次扫描!';
            SELECT  '' AS ItemValue, 'error.png' AS WarnImage;
            RETURN -1;
        END;

		EXEC @return_value= dbo.[Txn_MOCollectSettingSNCheckX]
			@I_ReturnMessage = @I_ReturnMessage OUTPUT ,
			@CollectSettingId = @CollectSettingId ,
			@MOId = @MOId ,
			@LotId = @LotId ,
			@ItemName = @ItemName ,
			@ItemValue = @ItemValue,
			@ProductionInfoId=@ProductionInfoId OUTPUT
		
        IF @return_value = -1
        BEGIN
			--返回网格数据
            SELECT  a.Sequence, b.CollectItemName, c.CollectSN
            FROM    Product_CollectSetting a WITH ( NOLOCK )
            INNER JOIN CollectItem b(NOLOCK) ON b.CollectItemId = a.CollectItemId
            LEFT JOIN CollectScanTemp c(NOLOCK) ON c.CollectSettingId = a.Product_CollectSettingId AND c.MOId = @MOId AND WorkcenterId = @WorkcenterId AND c.LotSN = @LotSN
            WHERE   a.ProductId = @ProductId AND a.SpecificationId = @SpecificationId AND a.CollectGroup = @CollectGroup
            ORDER BY a.Sequence;
		
            SELECT  '' AS ItemValue, 'error.png' AS WarnImage;

            SET @I_ReturnMessage = @I_ReturnMessage;
            RETURN -1;
        END;

		--获取主键ID，并插入临时表
        EXEC SysGetObjectPKId
            '' ,
            'CollectScanTemp' ,
            @CollectScanTempId OUTPUT;
        INSERT  INTO CollectScanTemp ( CollectScanTempId, LotId, LotSN, CollectSettingId, CollectSN, CollectProductId,
                                       DCGroup, MOId, SpecificationId, WorkcenterId, ResourceId, UserId )
        VALUES  ( @CollectScanTempId, @LotId, @LotSN, @CollectSettingId, @ItemValue, @CollectProductId, @CollectGroup,
                  @MOId, @SpecificationId, @WorkcenterId, @I_ResourceId, @I_OrBitUserId );

		--检查是否已经扫描完成
		--查询中间表采集总数
        SELECT  @ScanTempCount = ISNULL(COUNT(CollectSettingId), 0)
        FROM    CollectScanTemp(NOLOCK)
        WHERE   LotSN = @LotSN AND WorkcenterId = @WorkcenterId AND SpecificationId = @SpecificationId;  

		--查询采集设置表维护采集项总数
        SELECT  @CollectCount = ISNULL(COUNT(Product_CollectSettingId), 0)
        FROM    Product_CollectSetting(NOLOCK)
        WHERE   ProductId = @ProductId AND SpecificationId = @SpecificationId; 

		--如果扫描的采集项已等于设置项数
        IF @ScanTempCount = @CollectCount
        BEGIN
			--检查物料上料，倒冲扣数
            IF @IssueAss = 1 AND @IsCheckMaterial = 1
            BEGIN
                EXEC @return_value= [dbo].[OtherBackflushDoMethod]
                    @I_ReturnMessage = @I_ReturnMessage OUTPUT ,
                    @I_ResourceId = @I_ResourceId ,
                    @I_OrBitUserId = @I_OrBitUserId ,
                    @MOId = @MOId ,
                    @ProductId = @ProductId ,
                    @WorkcenterId = @WorkcenterId ,
                    @LotSN = @LotSN ,
                    @SpecificationId = @SpecificationId ,
                    @WorkflowStepId = @WorkflowStepId ,
                    @MakeupNumber = 1;
		
				--倒冲扣数不成功，返回
                IF @return_value = -1
                BEGIN
					--如果扣数不成功，则删除最后一个采集项
					--begin tran
                    DELETE  CollectScanTemp
                    WHERE   LotSN = @LotSN AND WorkcenterId = @WorkcenterId;
					--commit tran

                    SET @I_ReturnMessage = @I_ReturnMessage;	

                    SELECT  '' AS LotSN, 'error.png' AS WarnImage;
                    SET @I_ExceptionFieldName = 'LotSN';
                    RETURN -1;
                END;	

				--更新Lot组装上料状态
                UPDATE  dbo.Lot SET IssueAss = 1 WHERE   LotId = @LotId;
            END;

            UPDATE  DataChainAssembly
            SET     IsCancel = 1
            WHERE   LotId = @LotId AND SpecificationId = @LotSpecificationId AND IsCancel = 0;

			----定义赋初始值一般写的循环外面  add li xian   也不确定是不是应该是走的这个判断，因为在循环后面加的判断的时候，没有把这个定义变量也放到第二个if后面，但是还执行成功了，没报错？
   --         DECLARE @ProductidMa NVARCHAR(200);--产品归属表里面的产品id
   --         DECLARE @Ma_no NVARCHAR(50); --BOSASN对应的bosa料号
   --         DECLARE @IsZX NVARCHAR(50); --获取到MO里面是不是中兴的工单的判断值
   ----             SET @IsZX = 0;
			----	SET @ProductidMa=''

			--游标循环写入采集项数据
            DECLARE mycursor CURSOR
            FOR
            SELECT  CollectItem.CollectItemName AS ItemName, CollectSN, AssemblyTime, CollectProductId, DCGroup
            FROM    CollectScanTemp WITH ( NOLOCK )
            INNER JOIN Product_CollectSetting(NOLOCK) ON Product_CollectSetting.Product_CollectSettingId = CollectScanTemp.CollectSettingId AND Product_CollectSetting.SpecificationId = @SpecificationId
            LEFT JOIN CollectItem(NOLOCK) ON CollectItem.CollectItemId = Product_CollectSetting.CollectItemId
            WHERE   LotSN = @LotSN AND WorkcenterId = @WorkcenterId
            ORDER BY CollectScanTemp.CreateDate;
            OPEN mycursor;
            FETCH NEXT FROM mycursor 
			INTO @ItemName, @CollectSN, @AssemblyTime, @CollectProductId, @DCGroup;
            WHILE @@fetch_status = 0
            BEGIN

                IF ISNULL(@DataChainId, '') = ''
                BEGIN
					--产生DataChain返回数据链Id
                    EXEC [dbo].[TxnBase_DataChainMainLine]
                        @DataChainId = @DataChainId OUTPUT ,
                        @TxnCode = @TxnCode ,
                        @I_PlugInCommand = @I_PlugInCommand ,
                        @I_OrBitUserId = @I_OrBitUserId ,
                        @I_ResourceId = @I_ResourceId ,
                        @LotId = @LotId ,
                        @MOId = @MOId ,
                        @ProductId = @ProductId ,
                        @WorkcenterId = @WorkcenterId ,
                        @SpecificationId = @LotSpecificationId ,
                        @WorkflowStepId = @WorkflowStepId;
                END;

				--获取表主键Id
                EXEC SysGetObjectPKId
                    '' ,
                    'DataChainAssembly' ,
                    @DataChainAssemblyId OUTPUT;
	
				--插入DataChainAssembly 表中
                INSERT  INTO DataChainAssembly ( DataChainAssemblyId, DataChainId, LotId, LotSN, ProductId, MOId,
                                                 ItemName, CollectSN, CollectProductId, Operator, AssemblyTime, DCGroup,
                                                 WorkflowId, SpecificationId, WorkflowStepId, WorkcenterId, ResourceId,
                                                 UserId )
                VALUES  ( @DataChainAssemblyId, @DataChainId, @LotId, @LotSN, @LotProductId, @MOId, @ItemName,
                          @CollectSN, @CollectProductId, @Operator, @AssemblyTime, @DCGroup, @WorkflowId,
                          @SpecificationId, @WorkflowStepId, @WorkcenterId, @I_ResourceId, @I_OrBitUserId );

				---------add  li xian  4.10
				--大致的逻辑应该是通过扫描的BOSA条码 在BOSA表中找到对应的MANO，然后通过MANO在产品表中查询对应的产品料号，
				--跟工单对应的料号是不是一致， 如果查不到或者不对应，那就说明这个BOSA不应该用在这个工单上
                SET @IsZX = 0;
                SET @ProductidMa = '';
                SET @Ma_no = '';
				--获取到BOSASN对应的bosa料号
                SELECT  @IsZX = IsZX
                FROM    dbo.MO WITH ( NOLOCK )
                WHERE   MOId = @MOId;
				       
                IF @ItemName = 'BOSA_SN' AND @IsZX = 1      --@IsZX等于1表示这个工单是中兴的，要进行BOSAL的料号校验
                BEGIN

					 --通过工单找到产品归属里维护的BOSA料号，  最后还是根据产品id来找mano ，一个产品有多个mano
                    SELECT  p.Mano
                    INTO    #TempManoone
                    FROM    dbo.ProductRes p WITH ( NOLOCK )
                    WHERE   p.Productid = @ProductId;

					--然后通过BOSASN找到对应的BOSA料号，
                    SELECT  @Ma_no = b.Ma_no
                    FROM    BobParam b WITH ( NOLOCK )
                    WHERE   b.BOSA_SN = @CollectSN;

					--后者有没有存在于前者里，有就是对的，没有就报错。
                    IF NOT EXISTS ( SELECT  *
                                    FROM    #TempManoone
                                    WHERE   Mano = @Ma_no )
                    BEGIN
                        SET @I_ExceptionFieldName = 'ItemValue';--这句话不懂啥意思 
                        SET @I_ReturnMessage = 'ServerMessage:产品归属表里面没有对应的bosa的料号!';
                        SELECT  '' AS Seq, '' AS CollectItemName, '' AS CollectSN; 
                        SELECT  '' AS ItemValue, '' AS lotsn;					
                        RETURN -1;	

                    END;
                    IF OBJECT_ID('tempdb..#TempManoone') IS NOT NULL
                        DROP TABLE #TempMano;
                END;
               

                IF @ItemName = 'BOSA_SN'
                    UPDATE  ProductionInfo SET TestSpec_10 = @CollectSN WHERE  MAC1 = @LotSN; 

				----------------raoym 20231123----
				IF @ItemName = 'BOSA_SN2'
                    UPDATE  ProductionInfo SET TestSpec_30 = @CollectSN WHERE  MAC1 = @LotSN; 
				-----------------------------------

                IF @ItemName = 'PCB_SN'
                BEGIN
                    SET @bosasn = '';
                    SELECT  @bosasn = BOSASN 
					FROM  DIPBOSA WITH ( NOLOCK ) 
					WHERE   DIPSN = @LotSN;

                    IF @bosasn <> ''
                        UPDATE  ProductionInfo
                        SET     TestSpec_10 = @bosasn
                        WHERE   MAC1 = @LotSN; 
                    ELSE
                    BEGIN

                        SELECT  @bosasn = BOSASN  
						FROM  dbo.DIPBOSA 
						WHERE DIPSN = @CollectSN;

                        UPDATE  ProductionInfo 
						SET   TestSpec_10 = @bosasn 
						WHERE   MAC1 = @LotSN; 

                    END;
                    IF ISNULL(@WorkflowDefectId, '') = ''
                    BEGIN
                        UPDATE  WorkflowDefect
                        SET     isbind = 1, Rebindsn = @LotSN
                        WHERE   WorkflowDefectId = @WorkflowDefectId AND ISNULL(isbind, 0) = 0;
                    END;
                END;


                IF EXISTS ( SELECT  1 FROM    LockSN WHERE   LotSN = @CollectSN AND IsCancel = 0 )
                BEGIN
                    UPDATE  dbo.LockSN SET     assylotid = @LotId WHERE   LotSN = @CollectSN;
                END;

                FETCH NEXT FROM mycursor 
				INTO @ItemName, @CollectSN, @AssemblyTime, @CollectProductId, @DCGroup;
            END; 
            CLOSE mycursor;
            DEALLOCATE mycursor; 

			--更新工单节点启动数
            EXEC [dbo].[StationFinishRecordDoMethod]
                @I_ResourceId = @I_ResourceId ,
                @I_OrBitUserId = @I_OrBitUserId ,
                @MOId = @MOId ,
                @SpecificationId = @LotSpecificationId ,
                @WorkflowStepId = @WorkflowStepId ,
                @WorkcenterId = @WorkcenterId ,
                @AddQty = 1 ,
                @FinishQty = @FinishQty OUTPUT ,
                @ScanQty = @ScanQty OUTPUT;

			--传送 LotSN 到工作流下一节点
            EXEC [dbo].[TxnBase_LotMove]
                @I_ReturnMessage = @I_ReturnMessage OUTPUT ,
                @I_OrBitUserId = @I_OrBitUserId ,
                @I_ResourceId = @I_ResourceId ,
                @LotSN = @LotSN ,
                @LotInDate = @Date;

			--删除中间表数据
            --BEGIN TRAN;
            DELETE  FROM CollectScanTemp
            WHERE   LotSN = @LotSN AND WorkcenterId = @WorkcenterId;
            --COMMIT TRAN;

            IF @IsCheckMaterial = 1
            BEGIN
				--返回网格物料上料数据
                SELECT  MOItem.LineSequence, ProductRoot.ProductName AS MaterialName,
                        Product.ProductDescription AS MaterialDescription, MOItem.BOMQtyRequired AS BaseQty,
                        SUM(ISNULL(BeginQty, 0)) - SUM(ISNULL(UsedQty, 0)) AS SurplusQty,
                        MOItem.BOMQtyRequired * @WarningQty AS WarningQty
                INTO    #TempTable2
                FROM    MOItem(NOLOCK)
                INNER JOIN Product(NOLOCK) ON Product.ProductId = MOItem.ProductId
                INNER JOIN ProductRoot(NOLOCK) ON ProductRoot.ProductRootId = Product.ProductRootId
                LEFT JOIN DCMaterialCheck(NOLOCK) ON DCMaterialCheck.BOMProductId = MOItem.ProductId AND DCMaterialCheck.WorkcenterId = @WorkcenterId AND DCMaterialCheck.MOId = @MOId
                WHERE   MOItem.MOId = @MOId AND ISNULL(MOItem.ReplaceGroup, '') = '' AND MOItem.WorkUnit = @WorkUnit AND IsCancel = 0
                GROUP BY ProductRoot.ProductName, Product.ProductDescription, MOItem.LineSequence, MOItem.BOMQtyRequired;

				--检查是否存在已达到预警值的行
                IF EXISTS ( SELECT TOP 1
                                    MaterialName
                            FROM    #TempTable2
                            WHERE   WarningQty >= SurplusQty )
                BEGIN
					--返回网格数据
                    SELECT  LineSequence, MaterialName, MaterialDescription, CONVERT(DECIMAL(18, 2), BaseQty) AS BaseQty,
                            CONVERT(DECIMAL(18, 2), SurplusQty) AS SurplusQty,
                            CASE WHEN SurplusQty = 0 THEN '[RowColor:X4]'
                                 WHEN WarningQty >= SurplusQty THEN '[RowColor:X8]'
                                 ELSE ''
                            END AS ColorControlId
                    FROM    #TempTable2
                    WHERE   WarningQty >= SurplusQty
                    ORDER BY LineSequence;

                    SELECT  '' AS LotSN, '' AS ItemValue, @FinishQty AS FinishQty, 'ok.png' AS WarnImage;
			
                    SET @I_ExceptionFieldName = 'LotSN';
                    SET @I_ReturnMessage = @I_ReturnMessage;

                    RETURN 0;
                END;
            END;

			------------------------------------------------------------------
            -- **本批号** 上线成功 ⇒ 置「总装上线 ✔」（IsAssembly = 1）**&#8203;双写**
            --   被【中兴PCN变更首件】锁定的板子，还首件回来解锁后（IsLocked = 0），
            --   它自己上线成功 ⇒ 置 IsAssembly = 1
            --   判定键 = @ItemValue（原始扫码值），与 L517 卡控同口径 ⇒ 不查 MO
            --   ⭐ 外层 IF EXISTS 守门：本过程是产线热路径，不是 PCN 解锁批号就一条 UPDATE 都不发
            ------------------------------------------------------------------
            IF EXISTS ( SELECT 1
                        FROM   dbo.PCNFirstArticle_Lock WITH ( NOLOCK )
                        WHERE  LotSN = @ItemValue
                                AND ISNULL(IsLocked, 0) = 0
                                AND ISNULL(IsAssembly, 0) = 0 )
            BEGIN
                -- ① 本地镜像表置位（热路径，不跨库）
                UPDATE dbo.PCNFirstArticle_Lock
                SET    IsAssembly = 1
                WHERE  LotSN = @ItemValue
                        AND ISNULL(IsLocked, 0) = 0
                        AND ISNULL(IsAssembly, 0) = 0;

                IF @@ROWCOUNT > 0
                BEGIN
                    -- ② 基板权威表回写（跨库失败静默、不阻断上线）
                    BEGIN TRY
                        UPDATE [172.16.9.111].[OrBitXIZC].[dbo].[PCNFirstArticle]
                        SET    IsAssembly = 1
                        WHERE  LotSN = @ItemValue
                                AND ISNULL(IsAssembly, 0) = 0
                                AND ISNULL(Iscancel, 0) = 0;
                    END TRY
                    BEGIN CATCH
                        -- 静默：跨库不通/抖动不影响通信上线本身
                    END CATCH
                END
            END

			--返回网格数据
            SELECT  '' AS LotInfo;
            SELECT  '' AS LotSN, '' AS ItemValue, @FinishQty AS FinishQty, @ScanQty AS ScanQty, 'ok.png' AS WarnImage;
		
            SET @I_ExceptionFieldName = 'LotSN';
            SET @I_ReturnMessage = @I_ReturnMessage;

            RETURN 0;
        END;

		--获取该组维护的采集项数
        SELECT  @CollectGroupCount = ISNULL(COUNT(Product_CollectSettingId), 0)
        FROM    Product_CollectSetting(NOLOCK)
        WHERE   ProductId = @ProductId AND SpecificationId = @SpecificationId AND CollectGroup = @CollectGroup;

		--如果该组维护的采集项数量已达到
        IF @CollectGroupCount = (
                                  SELECT    ISNULL(COUNT(CollectScanTemp.CollectSettingId), 0)
                                  FROM      CollectScanTemp(NOLOCK)
                                  WHERE     LotSN = @LotSN AND ResourceId = @I_ResourceId AND SpecificationId = @SpecificationId
                                )
        BEGIN
			--获取下一个站点
            SELECT TOP 1
                    @NextCollectGroup = CollectGroup
            FROM    Product_CollectSetting(NOLOCK)
            WHERE   ProductId = @ProductId AND SpecificationId = @SpecificationId AND CollectGroup > @CollectGroup
            ORDER BY CollectGroup;

            SELECT  '' AS Info;
            SELECT  '' AS LotSN, '' AS ItemValue, 'ok.png' AS WarnImage, '' AS WorkflowDefectId;
		
            SET @I_ExceptionFieldName = 'LotSN';

            IF ISNULL(@NextCollectGroup, '') <> ''
                SET @I_ReturnMessage = 'ServerMessage:采集项 [' + @CollectGroup + '] 站已完成，已传送至 [' + ISNULL(@NextCollectGroup,
                                                                                                        '') + '] 站!';
            ELSE
                SET @I_ReturnMessage = 'ServerMessage:采集项 [' + @CollectGroup + '] 站已完成，但提交失败，请检查上一站是否采集成功!';

            RETURN 0;

        END;

		--获取下一个采集项
        SELECT TOP 1
                @NextItemName = b.CollectItemName
        FROM    Product_CollectSetting a(NOLOCK)
        INNER JOIN CollectItem b (NOLOCK) ON b.CollectItemId = a.CollectItemId
        WHERE   ProductId = @ProductId 
		AND SpecificationId = @SpecificationId 
		AND CollectGroup = @CollectGroup 
		AND Sequence > @Sequence
        ORDER BY a.Sequence;

		--返回网格数据
        SELECT  a.Sequence, b.CollectItemName, c.CollectSN
        FROM    Product_CollectSetting a (NOLOCK)
        INNER JOIN CollectItem b(NOLOCK) ON b.CollectItemId = a.CollectItemId
        LEFT JOIN CollectScanTemp c(NOLOCK) ON	c.CollectSettingId = a.Product_CollectSettingId 
												AND c.MOId = @MOId 
												AND WorkcenterId = @WorkcenterId 
												AND c.LotSN = @LotSN
        WHERE   a.ProductId = @ProductId AND a.SpecificationId = @SpecificationId AND a.CollectGroup = @CollectGroup
        ORDER BY a.Sequence;

        SELECT  @NextItemName AS NextItemName, '' AS ItemValue, 'ok.png' AS WarnImage,
                @WorkflowDefectId AS WorkflowDefectId;

        SET @I_ReturnMessage = 'ServerMessage:采集项 [' + @ItemValue + '] 采集成功，请继续扫描!';
        RETURN 0;
    END;
    
	--按工单采集项扫描 smf update 2016-07-18
    IF ISNULL(@IsFlag, 0) = 1
    BEGIN

		--检查中间表是否有扫入采集项
        IF EXISTS ( SELECT TOP 1
                            CollectScanTempId
                    FROM    CollectScanTemp(NOLOCK)
                    WHERE   LotSN = @LotSN AND ResourceId = @I_ResourceId AND CollectSN = @ItemValue AND SpecificationId = @SpecificationId )
        BEGIN
			--返回网格数据
            SELECT  a.Sequence, b.CollectItemName, c.CollectSN
            FROM    MO_CollectSetting a (NOLOCK)
            INNER JOIN CollectItem b (NOLOCK) ON b.CollectItemId = a.CollectItemId
            LEFT JOIN CollectScanTemp c (NOLOCK) ON c.CollectSettingId = a.MO_CollectSettingId 
													AND c.MOId = @MOId 
													AND c.LotSN = @LotSN 
													AND WorkcenterId = @WorkcenterId
            WHERE   a.MOId = @MOId AND a.SpecificationId = @SpecificationId AND a.CollectGroup = @CollectGroup
            ORDER BY a.Sequence;
		
            SELECT  '' AS ItemValue, 'error.png' AS WarnImage;

            SET @I_ReturnMessage = 'ServerMessage:Say{FAIL.wav}该工单[' + @MOName + ']采集项 [' + @ItemValue + '] 已扫描,请继续扫描其他采集项!';
            RETURN -1;
        END;

		--查询出采集项中1条数据
		 SELECT TOP 1
                @CollectSettingId = a.MO_CollectSettingId, @ItemName = b.CollectItemName,
                @SpecificationId = a.SpecificationId, @Sequence = Sequence,
                @CollectProductId = a.ItemProductId
        FROM    MO_CollectSetting a (NOLOCK)
        INNER JOIN CollectItem b(NOLOCK) ON b.CollectItemId = a.CollectItemId
        WHERE   MOId = @MOId AND a.SpecificationId = @SpecificationId AND a.CollectGroup = @CollectGroup 
		AND a.MO_CollectSettingId NOT IN (
											SELECT  CollectSettingId
											FROM    CollectScanTemp
											WHERE   LotSN = @LotSN 
											AND WorkcenterId = @WorkcenterId 
											AND MOId = @MOId 
											AND SpecificationId = @SpecificationId 
				)
        ORDER BY a.Sequence;


	
		--检查是否已扫描完
        IF ISNULL(@CollectSettingId, '') = ''
        BEGIN
			--返回网格数据
            SELECT  a.Sequence, b.CollectItemName, c.CollectSN
            FROM    MO_CollectSetting a (NOLOCK)
            INNER JOIN CollectItem b(NOLOCK) ON b.CollectItemId = a.CollectItemId
            LEFT JOIN CollectScanTemp c ON	c.CollectSettingId = a.MO_CollectSettingId 
											AND c.MOId = @MOId 
											AND WorkcenterId = @WorkcenterId 
											AND c.LotSN = @LotSN
            WHERE   a.MOId = @MOId AND a.SpecificationId = @SpecificationId AND a.CollectGroup = @CollectGroup
            ORDER BY a.Sequence;
				
            SET @I_ReturnMessage = 'ServerMessage:Say{FAIL.wav}工单采集项已扫描完成，不允许再次扫描!';
            SELECT  '' AS ItemValue, 'error.png' AS WarnImage;
            RETURN -1;
        END;

		EXEC @return_value= dbo.[Txn_MOCollectSettingSNCheckX]
			@I_ReturnMessage = @I_ReturnMessage OUTPUT ,
			@CollectSettingId = @CollectSettingId ,
			@MOId = @MOId ,
			@LotId = @LotId ,
			@ItemName = @ItemName ,
			@ItemValue = @ItemValue,
			@ProductionInfoId=@ProductionInfoId OUTPUT
			
        IF @return_value = -1
        BEGIN
			--返回网格数据
            SELECT  a.Sequence, b.CollectItemName, c.CollectSN
            FROM    MO_CollectSetting a WITH ( NOLOCK )
            INNER JOIN CollectItem b(NOLOCK) ON b.CollectItemId = a.CollectItemId
            LEFT JOIN CollectScanTemp c(NOLOCK) ON c.CollectSettingId = a.MO_CollectSettingId AND c.MOId = @MOId AND WorkcenterId = @WorkcenterId AND c.LotSN = @LotSN
            WHERE   a.MOId = @MOId AND a.SpecificationId = @SpecificationId AND a.CollectGroup = @CollectGroup
            ORDER BY a.Sequence;
		
            SELECT  '' AS ItemValue, 'error.png' AS WarnImage;

            SET @I_ReturnMessage = @I_ReturnMessage;
            RETURN -1;
        END;

		--获取主键ID，并插入临时表
        EXEC SysGetObjectPKId
            '' ,
            'CollectScanTemp' ,
            @CollectScanTempId OUTPUT;
        INSERT  INTO CollectScanTemp ( CollectScanTempId, LotId, LotSN, CollectSettingId, CollectSN, CollectProductId,
                                       DCGroup, MOId, SpecificationId, WorkcenterId, ResourceId, UserId )
        VALUES  ( @CollectScanTempId, @LotId, @LotSN, @CollectSettingId, @ItemValue, @CollectProductId, @CollectGroup,
                  @MOId, @SpecificationId, @WorkcenterId, @I_ResourceId, @I_OrBitUserId );

		--检查是否已经扫描完成
		--查询中间表采集总数
        SELECT  @ScanTempCount = ISNULL(COUNT(CollectSettingId), 0)
        FROM    CollectScanTemp(NOLOCK)
        WHERE   LotSN = @LotSN AND WorkcenterId = @WorkcenterId AND SpecificationId = @SpecificationId;  

		--查询采集设置表维护采集项总数
        SELECT  @CollectCount = ISNULL(COUNT(MO_CollectSettingId), 0)
        FROM    MO_CollectSetting(NOLOCK)
        WHERE   MOId = @MOId AND SpecificationId = @SpecificationId; 
	
	
		--如果扫描的采集项已等于设置项数
        IF @ScanTempCount = @CollectCount
        BEGIN
			--检查物料上料，倒冲扣数
            IF @IssueAss = 1 AND @IsCheckMaterial = 1
            BEGIN
                EXEC @return_value= [dbo].[OtherBackflushDoMethod]
                    @I_ReturnMessage = @I_ReturnMessage OUTPUT ,
                    @I_ResourceId = @I_ResourceId ,
                    @I_OrBitUserId = @I_OrBitUserId ,
                    @MOId = @MOId ,
                    @ProductId = @LotProductId ,
                    @WorkcenterId = @WorkcenterId ,
                    @LotSN = @LotSN ,
                    @SpecificationId = @SpecificationId ,
                    @WorkflowStepId = @WorkflowStepId ,
                    @MakeupNumber = 1;
		
				--倒冲扣数不成功，返回
                IF @return_value = -1
                BEGIN
					--如果扣数不成功，则删除最后一个采集项
                    --BEGIN TRAN;
                    DELETE  CollectScanTemp
                    WHERE   LotSN = @LotSN AND WorkcenterId = @WorkcenterId;
                    --COMMIT TRAN;

                    SET @I_ReturnMessage = @I_ReturnMessage;	

                    SELECT  '' AS LotSN, 'error.png' AS WarnImage;
                    SET @I_ExceptionFieldName = 'LotSN';
                    RETURN -1;
                END;	

				--更新Lot组装上料状态
                UPDATE  Lot
                SET     IssueAss = 1
                WHERE   LotId = @LotId;
            END;

            UPDATE  DataChainAssembly
            SET     IsCancel = 1
            WHERE   LotId = @LotId AND SpecificationId = @LotSpecificationId AND IsCancel = 0;

			DECLARE @IsField BIT = 0
			DECLARE  @sql NVARCHAR(MAX)=''
			DECLARE @PairField NVARCHAR(50)=''
			DECLARE @Mode NVARCHAR(10)=''
			DECLARE @DefaultSpecificationId CHAR(12)=''
			SELECT @DefaultSpecificationId=DefaultSpecificationId  FROM dbo.SpecificationRoot WHERE SpecificationName='功能测试'


			--游标循环写入采集项数据
            DECLARE mycursor CURSOR
            FOR
            SELECT  c.CollectItemName AS ItemName, CollectSN, AssemblyTime, CollectProductId, DCGroup,c.IsField
            FROM    CollectScanTemp a (NOLOCK)
            INNER JOIN MO_CollectSetting b(NOLOCK) ON b.MO_CollectSettingId = a.CollectSettingId AND b.SpecificationId = @SpecificationId
            LEFT JOIN CollectItem c(NOLOCK) ON c.CollectItemId = b.CollectItemId
            WHERE   LotSN = @LotSN AND WorkcenterId = @WorkcenterId
            ORDER BY a.CreateDate;
            OPEN mycursor;
            FETCH NEXT FROM mycursor 
			INTO @ItemName, @CollectSN, @AssemblyTime, @CollectProductId, @DCGroup,@IsField;
            WHILE @@fetch_status = 0
            BEGIN

				-----------add li xian   4.10
				--大致的逻辑应该是通过扫描的BOSA条码 在BOSA表中找到对应的MANO，然后通过MANO在产品表中查询对应的产品料号，
				--跟工单对应的料号是不是一致， 如果查不到或者不对应，那就说明这个BOSA不应该用在这个工单上
                SET @IsZX = 0;
                SET @ProductidMa = '';
                SET @Ma_no = '';
				--获取到BOSASN对应的bosa料号
                SELECT  @IsZX = IsZX
                FROM    dbo.MO WITH ( NOLOCK )
                WHERE   MOId = @MOId;
				            
                IF @ItemName = 'BOSA_SN' AND @IsZX = 1      --@IsZX等于1表示这个工单是中兴的，要进行BOSAL的料号校验
                BEGIN

					--通过工单找到产品归属里维护的BOSA料号，  最后还是根据产品id来找mano ，一个产品有多个mano
                    SELECT  p.Mano
                    INTO    #TempMano
                    FROM    dbo.ProductRes p WITH ( NOLOCK )
                    WHERE   p.Productid = @ProductId;

					--然后通过BOSASN找到对应的BOSA料号，
                    SELECT  @Ma_no = b.Ma_no
                    FROM    BobParam b WITH ( NOLOCK )
                    WHERE   b.BOSA_SN = @CollectSN;

					--后者有没有存在于前者里，有就是对的，没有就报错。
                    IF NOT EXISTS ( SELECT  1  FROM  #TempMano  WHERE Mano = @Ma_no )
                    BEGIN
                        SET @I_ExceptionFieldName = 'ItemValue';--这句话不懂啥意思 
                        SET @I_ReturnMessage = 'ServerMessage:产品归属表里面没有对应的bosa的料号!';
                        SELECT  '' AS Seq, '' AS CollectItemName, '' AS CollectSN; 
                        SELECT  '' AS ItemValue, '' AS lotsn;					                                                					   
					    RETURN -1;	
                    END;

                    IF OBJECT_ID('tempdb..#TempMano') IS NOT NULL
                        DROP TABLE #TempMano
                END;


                IF ISNULL(@DataChainId, '') = ''
                BEGIN
					--产生DataChain返回数据链Id
                    EXEC [dbo].[TxnBase_DataChainMainLine]
                        @DataChainId = @DataChainId OUTPUT ,
                        @TxnCode = @TxnCode ,
                        @I_PlugInCommand = @I_PlugInCommand ,
                        @I_OrBitUserId = @I_OrBitUserId ,
                        @I_ResourceId = @I_ResourceId ,
                        @LotId = @LotId ,
                        @MOId = @MOId ,
                        @ProductId = @LotProductId ,
                        @WorkcenterId = @WorkcenterId ,
                        @SpecificationId = @LotSpecificationId ,
                        @WorkflowStepId = @WorkflowStepId;
                END;

				--获取表主键Id
                EXEC SysGetObjectPKId
                    '' ,
                    'DataChainAssembly' ,
                    @DataChainAssemblyId OUTPUT;
	
				--插入DataChainAssembly 表中
                INSERT  INTO DataChainAssembly ( DataChainAssemblyId, DataChainId, LotId, LotSN, ProductId, MOId,
                                                 ItemName, CollectSN, CollectProductId, Operator, AssemblyTime, DCGroup,
                                                 WorkflowId, SpecificationId, WorkflowStepId, WorkcenterId, ResourceId,
                                                 UserId )
                VALUES  ( @DataChainAssemblyId, @DataChainId, @LotId, @LotSN, @LotProductId, @MOId, @ItemName,
                          @CollectSN, @CollectProductId, @Operator, @AssemblyTime, @DCGroup, @WorkflowId,
                          @SpecificationId, @WorkflowStepId, @WorkcenterId, @I_ResourceId, @I_OrBitUserId );

                IF @ItemName = 'BOSA_SN'
                    UPDATE  dbo.ProductionInfo SET TestSpec_10 = @CollectSN WHERE  MAC1 = @LotSN; 
				IF @ItemName = 'BOSA_SN2' --raoym 20231126
                    UPDATE  dbo.ProductionInfo SET TestSpec_30 = @CollectSN WHERE   MAC1 = @LotSN; 


                IF @ItemName = 'PCB_SN'
                BEGIN
                    SET @bosasn = '';
                    SELECT  @bosasn = BOSASN FROM dbo.DIPBOSA(NOLOCK)
                    WHERE   DIPSN = @LotSN;

                    IF @bosasn <> ''
                        UPDATE  dbo.ProductionInfo SET TestSpec_10 = @bosasn WHERE MAC1=@LotSN; 
                    ELSE
                    BEGIN
                        SELECT  @bosasn = BOSASN FROM dbo.DIPBOSA WHERE   DIPSN=@CollectSN;
                        UPDATE  dbo.ProductionInfo SET     TestSpec_10=@bosasn WHERE   MAC1=@LotSN; 
                    END;

                    IF ISNULL(@WorkflowDefectId, '') = ''
                    BEGIN
                        UPDATE  WorkflowDefect
                        SET     isbind = 1, Rebindsn = @LotSN
                        WHERE   WorkflowDefectId = @WorkflowDefectId AND ISNULL(isbind, 0) = 0;
                    END;

                END; 

                IF @ItemName = 'OpticalSN'
                    UPDATE  dbo.ProductionInfo SET TestSpec_23 = @CollectSN WHERE MAC1 = @LotSN; 
                IF EXISTS ( SELECT  1 FROM dbo.LockSN WHERE LotSN = @CollectSN AND IsCancel = 0 )
                    UPDATE  dbo.LockSN SET assylotid = @LotId WHERE LotSN = @CollectSN;

				SET @PairField=''
				SET @Mode=''
				SET @IsField = ''
				SET @sql = '';
				--如果当前字段设置为回写字段，则判断是否为非预制字段（Mode = ''）且当前字段在  规程组类型为功能测试的采集项中存在，则进行回写
				IF ISNULL( @IsField,'') = 1 
				BEGIN

					SELECT  @PairField=PairField,@Mode = c.Mode
					FROM    dbo.MO_CollectSetting a(NOLOCK)
					INNER JOIN dbo.CollectItem b (NOLOCK) ON b.CollectItemId = a.CollectItemId
					INNER JOIN MO_CollectSettingCheck c  (NOLOCK) ON c.MO_CollectSettingId = a.MO_CollectSettingId
					WHERE  a.MOId=@MOId AND b.CollectItemId=@ItemName AND a.SpecificationId=@DefaultSpecificationId 

					--是否预制字段
					IF ISNULL(@Mode,'') = '' AND ISNULL(@PairField,'') <> ''
					BEGIN
						--更新当前 OrderSetItem 表数据
						SET @sql = 'UPDATE ProductionInfo SET ' + @PairField + '=''' + @CollectSN + ''' WHERE ProductionInfoId=''' + @ProductionInfoId + ''' ';
						EXEC (@sql);
					END;
				END;


                FETCH NEXT FROM mycursor 
				INTO @ItemName, @CollectSN, @AssemblyTime, @CollectProductId, @DCGroup,@IsField;
            END; 
            CLOSE mycursor;
            DEALLOCATE mycursor; 

			--更新工单节点启动数
            EXEC [dbo].[StationFinishRecordDoMethod]
                @I_ResourceId = @I_ResourceId ,
                @I_OrBitUserId = @I_OrBitUserId ,
                @MOId = @MOId ,
                @SpecificationId = @LotSpecificationId ,
                @WorkflowStepId = @WorkflowStepId ,
                @WorkcenterId = @WorkcenterId ,
                @AddQty = 1 ,
                @FinishQty = @FinishQty OUTPUT ,
                @ScanQty = @ScanQty OUTPUT;

			--传送 LotSN 到工作流下一节点
            EXEC [dbo].[TxnBase_LotMove]
                @I_ReturnMessage = @I_ReturnMessage OUTPUT ,
                @I_OrBitUserId = @I_OrBitUserId ,
                @I_ResourceId = @I_ResourceId ,
                @LotSN = @LotSN ,
                @LotInDate = @Date;
		
			--删除中间表数据
            DELETE  FROM CollectScanTemp
            WHERE   LotSN = @LotSN AND WorkcenterId = @WorkcenterId;


            IF @IsCheckMaterial = 1
            BEGIN
				--返回网格物料上料数据
                SELECT  a.LineSequence, c.ProductName AS MaterialName,
                        b.ProductDescription AS MaterialDescription, a.BOMQtyRequired AS BaseQty,
                        SUM(ISNULL(BeginQty, 0)) - SUM(ISNULL(UsedQty, 0)) AS SurplusQty,
                        a.BOMQtyRequired * @WarningQty AS WarningQty
                INTO    #TempTable3
                FROM    MOItem a(NOLOCK)
                INNER JOIN Product b(NOLOCK) ON b.ProductId = a.ProductId
                INNER JOIN ProductRoot c(NOLOCK) ON c.ProductRootId = b.ProductRootId
                LEFT JOIN DCMaterialCheck d (NOLOCK) ON d.BOMProductId = a.ProductId AND d.WorkcenterId = @WorkcenterId AND d.MOId = @MOId
                WHERE   a.MOId = @MOId AND ISNULL(a.ReplaceGroup, '') = '' AND a.WorkUnit = @WorkUnit AND IsCancel = 0
                GROUP BY c.ProductName, b.ProductDescription, a.LineSequence, a.BOMQtyRequired;

				--检查是否存在已达到预警值的行
                IF EXISTS ( SELECT TOP 1
                                    MaterialName
                            FROM    #TempTable3
                            WHERE   WarningQty >= SurplusQty )
                BEGIN
					--返回网格数据
                    SELECT  LineSequence, MaterialName, MaterialDescription, CONVERT(DECIMAL(18, 2), BaseQty) AS BaseQty,
                            CONVERT(DECIMAL(18, 2), SurplusQty) AS SurplusQty,
                            CASE WHEN SurplusQty = 0 THEN '[RowColor:X4]'
                                 WHEN WarningQty >= SurplusQty THEN '[RowColor:X8]'
                                 ELSE ''
                            END AS ColorControlId
                    FROM    #TempTable3
                    WHERE   WarningQty >= SurplusQty
                    ORDER BY LineSequence;

                    SELECT  '' AS LotSN, '' AS ItemValue, @FinishQty AS FinishQty, 'ok.png' AS WarnImage;
			
                    SET @I_ExceptionFieldName = 'LotSN';
                    SET @I_ReturnMessage = @I_ReturnMessage;

                    RETURN 0;
                END;
            END;

			------------------------------------------------------------------
            -- **本批号** 上线成功 ⇒ 置「总装上线 ✔」（IsAssembly = 1）**&#8203;双写**
            --   被【中兴PCN变更首件】锁定的板子，还首件回来解锁后（IsLocked = 0），
            --   它自己上线成功 ⇒ 置 IsAssembly = 1
            --   判定键 = @ItemValue（原始扫码值），与 L517 卡控同口径 ⇒ 不查 MO
            --   ⭐ 外层 IF EXISTS 守门：本过程是产线热路径，不是 PCN 解锁批号就一条 UPDATE 都不发
            ------------------------------------------------------------------
            IF EXISTS ( SELECT 1
                        FROM   dbo.PCNFirstArticle_Lock WITH ( NOLOCK )
                        WHERE  LotSN = @ItemValue
                                AND ISNULL(IsLocked, 0) = 0
                                AND ISNULL(IsAssembly, 0) = 0 )
            BEGIN
                -- ① 本地镜像表置位（热路径，不跨库）
                UPDATE dbo.PCNFirstArticle_Lock
                SET    IsAssembly = 1
                WHERE  LotSN = @ItemValue
                        AND ISNULL(IsLocked, 0) = 0
                        AND ISNULL(IsAssembly, 0) = 0;

                IF @@ROWCOUNT > 0
                BEGIN
                    -- ② 基板权威表回写（跨库失败静默、不阻断上线）
                    BEGIN TRY
                        UPDATE [172.16.9.111].[OrBitXIZC].[dbo].[PCNFirstArticle]
                        SET    IsAssembly = 1
                        WHERE  LotSN = @ItemValue
                                AND ISNULL(IsAssembly, 0) = 0
                                AND ISNULL(Iscancel, 0) = 0;
                    END TRY
                    BEGIN CATCH
                        -- 静默：跨库不通/抖动不影响通信上线本身
                    END CATCH
                END
            END

			--返回网格数据
            SELECT  '' AS LotInfo;
            SELECT  '' AS LotSN, '' AS ItemValue, @FinishQty AS FinishQty, @ScanQty AS ScanQty, 'ok.png' AS WarnImage;
		
            SET @I_ExceptionFieldName = 'LotSN';
            SET @I_ReturnMessage = @I_ReturnMessage;

            RETURN 0;
        END;

		--获取该组维护的采集项数
        SELECT  @CollectGroupCount = ISNULL(COUNT(MO_CollectSettingId), 0)
        FROM    dbo.MO_CollectSetting(NOLOCK)
        WHERE   MOId = @MOId AND SpecificationId = @SpecificationId AND CollectGroup = @CollectGroup;

		--如果该组维护的采集项数量已达到
        IF @CollectGroupCount = (
                                  SELECT    ISNULL(COUNT(CollectSettingId), 0)
                                  FROM      CollectScanTemp
                                  WHERE     LotSN = @LotSN AND ResourceId = @I_ResourceId AND SpecificationId = @SpecificationId
                                )
        BEGIN
			--获取下一个站点
            SELECT TOP 1
                    @NextCollectGroup = CollectGroup
            FROM    Product_CollectSetting(NOLOCK)
            WHERE   ProductId = @ProductId AND SpecificationId = @SpecificationId AND CollectGroup > @CollectGroup
            ORDER BY CollectGroup;

            SELECT  '' AS Info;
            SELECT  '' AS LotSN, '' AS ItemValue, 'ok.png' AS WarnImage;
		
            SET @I_ExceptionFieldName = 'LotSN';

            IF ISNULL(@NextCollectGroup, '') <> ''
                SET @I_ReturnMessage = 'ServerMessage:采集项 [' + @CollectGroup + '] 站已完成，已传送至 [' + ISNULL(@NextCollectGroup,
                                                                                                        '') + '] 站!';
            ELSE
                SET @I_ReturnMessage = 'ServerMessage:采集项 [' + @CollectGroup + '] 站已完成，但提交失败，请检查上一站是否采集成功!';

            RETURN 0;

        END;

		--获取下一个采集项
        SELECT TOP 1
                @NextItemName = b.CollectItemName
        FROM    dbo.MO_CollectSetting a(NOLOCK)
        INNER JOIN CollectItem b(NOLOCK) ON b.CollectItemId = a.CollectItemId
        WHERE   MOId = @MOId AND SpecificationId = @SpecificationId AND CollectGroup = @CollectGroup AND Sequence > @Sequence
        ORDER BY a.Sequence;

		--返回网格数据
        SELECT  a.Sequence, b.CollectItemName, c.CollectSN
        FROM    MO_CollectSetting a (NOLOCK)
        INNER JOIN CollectItem b (NOLOCK) ON b.CollectItemId = a.CollectItemId
        LEFT JOIN CollectScanTemp c (NOLOCK) ON c.CollectSettingId = a.MO_CollectSettingId AND c.MOId = @MOId AND WorkcenterId = @WorkcenterId AND c.LotSN = @LotSN
        WHERE   a.MOId = @MOId AND a.SpecificationId = @SpecificationId AND a.CollectGroup = @CollectGroup
        ORDER BY a.Sequence;

        SELECT  @LotSN AS LotSN,@NextItemName AS NextItemName, '' AS ItemValue, 'right.png' AS WarnImage, '' AS WorkflowDefectid;
        SET @I_ReturnMessage = 'ServerMessage:工单采集项 [' + @ItemValue + '] 采集成功，请继续扫描!';

        RETURN 0;
	
    END;
    
END;












































