-- =============================================
-- Author:		<谭旭培>
-- Create date: <2024.06.17>
-- Description:	<检验项查询对应数据>
-- Rev:1.00 
-- =============================================
CREATE PROCEDURE dbo.PDA_InspectionChildQuery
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
    @I_Parameter NVARCHAR(MAX) = '' ,  		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
    @InspectionName VARCHAR(20) = '',
    @InspectionChild NVARCHAR(MAX) = '',
	@InspectionChildInfo NVARCHAR(MAX) = '',
	@InspectionKey NVARCHAR(50), 
	@InspectionItem NVARCHAR(50)

AS
BEGIN

    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

	DECLARE @WorkcenterId CHAR(12) = ''


    --IF ISNULL(@InspectionChild,'') LIKE '%钢网四角和中心点的张力应不得小于30N /cm2(标准:30— 50N/cm2),钢网使用次数不能超过10万次。账号SC3000，密码123456，钢网张力校验查询%'
	IF ISNULL(@InspectionChild,'') LIKE '%钢网核对项目%'
	BEGIN


		DECLARE @ToolNumber NVARCHAR(50) = '',
			@LefttopTension NVARCHAR(50) = '',
			@LeftdownTension NVARCHAR(50) = '',
			@RighttopTension NVARCHAR(50) = '',
			@RightdownTension NVARCHAR(50) = '',
			@MiddleTension NVARCHAR(50) = '',
			@CanuseNumber NVARCHAR(50) = ''
		
	    SELECT
			@WorkcenterId = WorkcenterId
		FROM dbo.InspectionRecord WITH(NOLOCK) WHERE InspectionName = @InspectionName

		SELECT
			TOP 1
			@ToolNumber = ToolCollect.ToolNumber,
			@LefttopTension = LefttopTension,
			@LeftdownTension =  LeftdownTension,
			@RighttopTension =  RighttopTension,
			@RightdownTension = RightdownTension,
			@MiddleTension = MiddleTension,
			@CanuseNumber = CanuseNumber

		FROM ToolCollect WITH(NOLOCK)
		INNER JOIN dbo.ToolManage ON ToolManage.ToolNumber = ToolCollect.ToolNumber
		WHERE ToolCollect.WorkcenterId = @WorkcenterId
		AND ToolTypeId IN( 'URC1000000T8','URC1000000O9')
		ORDER BY ToolCollect.CreateDate DESC 

		SET @I_ExceptionFieldName = 'InspectionResult'
		SELECT '钢网'+@ToolNumber +':已使用次数['+@CanuseNumber+']左上['+@LefttopTension+']左下['+@LeftdownTension+']右上['+@RighttopTension+']右下['+@RightdownTension+']中间['+@MiddleTension+']' AS InspectionRemark
		set @I_ReturnMessage='ServerMessage:数据已带出!'
		return 0

	END

	IF ISNULL(@InspectionChild,'') LIKE '%锡膏/助焊膏/红胶核对事项%'
	BEGIN

		DECLARE @prdname NVARCHAR(50) = '',
			@AccessoryBarcodeScan NVARCHAR(50) = ''

	    SELECT
			@WorkcenterId = WorkcenterId
		FROM dbo.InspectionRecord WITH(NOLOCK) WHERE InspectionName = @InspectionName

		IF (SELECT TOP 1 CreateDate  FROM AccessoryFeeding WHERE WorkcenterId = @WorkcenterId AND IsCancel = 0 ORDER BY CreateDate DESC) > (SELECT TOP 1 CreateDate  FROM AccessoryUpline WHERE WorkcenterId = @WorkcenterId ORDER BY CreateDate DESC)
		BEGIN
		    SELECT 
				TOP 1
				@prdname = prdname,
				@AccessoryBarcodeScan = AccessoryBarcodeScan
			FROM dbo.AccessoryFeeding WITH(NOLOCK)
			INNER JOIN dbo.Product WITH(NOLOCK) ON Product.ProductId = AccessoryFeeding.ProductId
			WHERE AccessoryFeeding.WorkcenterId = @WorkcenterId
			AND IsCancel = 0
			ORDER BY AccessoryFeeding.CreateDate DESC
		END
		ELSE
        BEGIN
            SELECT 
				TOP 1
				@prdname = prdname,
				@AccessoryBarcodeScan = AccessoryLotSn
			FROM dbo.AccessoryUpline WITH(NOLOCK)
			INNER JOIN dbo.Product WITH(NOLOCK) ON Product.ProductId = AccessoryUpline.ProductId
			WHERE AccessoryUpline.WorkcenterId = @WorkcenterId
			ORDER BY AccessoryUpline.CreateDate DESC
        END

		

		SET @I_ExceptionFieldName = 'InspectionResult'
		SELECT '锡膏料号['+@prdname+']条码['+@AccessoryBarcodeScan+']' AS InspectionRemark
		set @I_ReturnMessage='ServerMessage:数据已带出!'
		return 0

	END

	
	DECLARE 
		@SiteId CHAR(12) = '',
		@WorkcenterName NVARCHAR(50) = '',
		@temperature NVARCHAR(50) = '',
		@humidity NVARCHAR(50) = ''

	DECLARE @InspectionResult NVARCHAR(10)
	DECLARE @InspectionRecordId NVARCHAR(50)
	DECLARE @InspectionRemark NVARCHAR(150)
	DECLARE @InspectionRecordItemId CHAR(12)
	IF ISNULL(@InspectionChild,'') LIKE '%车间温湿度确认%'
	BEGIN

	    SELECT
			@WorkcenterId = WorkcenterId
		FROM dbo.InspectionRecord WITH(NOLOCK) WHERE InspectionName = @InspectionName

		SELECT
			@SiteId =SiteId,
			@WorkcenterName = WorkcenterName
		FROM dbo.Workcenter WHERE WorkcenterId = @WorkcenterId

		IF @WorkcenterName IN('S01','S02','S03','S04','S05','S06','S07','S08','S09','S10','S11','S12','S13','S14','S15','S16','S17','S18') --SMT1车间
		BEGIN
		    SELECT  
				@temperature = temperature, 
				@humidity = humidity
            FROM    [172.16.9.151].LineDB.dbo.TV_TEMPERATURE
            WHERE  Note = 'SMT1车间'
		END
		ELSE IF @WorkcenterName IN('S19','S20','S21','S22','S23','S24','S25','S26','S27','S28','S29','S30')--SMT2车间
		BEGIN
		    SELECT 
				@temperature = temperature, 
				@humidity = humidity
            FROM    [172.16.9.151].LineDB.dbo.TV_TEMPERATURE
            WHERE  Note = 'SMT2车间'
		END
		ELSE IF @WorkcenterName IN('S35','S36','S37','S38','S39','S40','S41','S42')--SMT3车间
		BEGIN
		    SELECT  
				@temperature = temperature, 
				@humidity = humidity
            FROM    [172.16.9.151].LineDB.dbo.TV_TEMPERATURE
            WHERE  Note = 'SMT3车间'
		END
		ELSE IF @SiteId = 'SIT10000000G'--AI车间
		BEGIN
		    SELECT  
				@temperature = temperature, 
				@humidity = humidity
            FROM    [172.16.9.151].LineDB.dbo.TV_TEMPERATURE
            WHERE  Note = 'AI车间'

		END

		--add by FZP 2025-03-11 增加车间温湿度结果自动判断

		SELECT @InspectionRemark ='车间温度['+@temperature+']湿度['+@humidity+']' 

		SELECT  @InspectionResult=
		CASE  WHEN (CAST(@temperature AS FLOAT) >= 18 AND CAST(@temperature AS FLOAT) <= 28) 
         AND (CAST(@humidity AS FLOAT) >= 40 AND CAST(@humidity AS FLOAT) <= 70)
		THEN 'PASS'
		ELSE 'NG' END 

		IF @InspectionResult = 'NG' 
		BEGIN
			SET @I_ExceptionFieldName = 'InspectionRemark';
			SET @I_ReturnMessage = '检验结果为NG，请填写备注！'
			RETURN -1;
		END

		SELECT @InspectionRecordId = InspectionRecordId 
		FROM dbo.InspectionRecord 
		WHERE InspectionName = @InspectionName;

		--查询是否已经创建，如果已经创建，则修改
		IF EXISTS (
			SELECT 1 
			FROM dbo.InspectionRecordItem
			WHERE InspectionRecordId = @InspectionRecordId
			AND InspectionChild = @InspectionChildInfo
		)
		BEGIN
			UPDATE dbo.InspectionRecordItem
			SET InspectionResult = @InspectionResult,
			Remark = @InspectionRemark,
			ModifyDate = GETDATE(),
			ModifyUser = @I_OrBitUserName
			WHERE InspectionRecordId = @InspectionRecordId
			AND InspectionChild = @InspectionChildInfo
		
			SELECT '车间温度['+@temperature+']湿度['+@humidity+']' AS InspectionRemark
			--SET @I_ExceptionFieldName = 'InspectionName';
			set @I_ReturnMessage='ServerMessage:车间温湿度系统已自动判定，结果为:'+@InspectionResult+
			'  结果已自动生成，请勿点击结果进行二次判定。'
			RETURN 0;
		END
		ELSE
		BEGIN
		EXEC [dbo].[SysGetObjectPKId]
			'' ,
			'InspectionRecordItem' ,
			@InspectionRecordItemId OUTPUT;
	
		INSERT INTO dbo.InspectionRecordItem(InspectionRecordItemId, InspectionRecordId, InspectionKey,
					InspecttionItem, InspectionChild, InspectionResult, Remark, CreateUser)
		VALUES(@InspectionRecordItemId, @InspectionRecordId, @InspectionKey, @InspectionItem, 
				@InspectionChildInfo, @InspectionResult, @InspectionRemark, @I_OrBitUserName)
		
		--SELECT '' AS InspectionRemark
		--SET @I_ReturnMessage = '巡检记录登记成功!'
		--RETURN 0;     

		--SET @I_ExceptionFieldName = 'InspectionResult'
		SELECT '车间温度['+@temperature+']湿度['+@humidity+']' AS InspectionRemark
		set @I_ReturnMessage='ServerMessage:车间温湿度巡检单已生成，结果为:'+@InspectionResult+
		'  结果已自动生成，请勿点击结果进行二次判定。'
		return 0
	END
	END


	IF ISNULL(@InspectionChild,'') LIKE '%板卡摆放处需有标识%' 
	BEGIN

	

	    SELECT
			@WorkcenterId = WorkcenterId
		FROM dbo.InspectionRecord WITH(NOLOCK) WHERE InspectionName = @InspectionName

		SELECT
			@SiteId =SiteId,
			@WorkcenterName = WorkcenterName
		FROM dbo.Workcenter WHERE WorkcenterId = @WorkcenterId

		IF @WorkcenterName IN('S01','S02','S03','S04','S05','S06','S07','S08','S09','S10','S11','S12','S13','S14','S15','S16','S17','S18') --SMT1车间
		BEGIN
		    SELECT  
				@temperature = temperature, 
				@humidity = humidity
            FROM    [172.16.9.151].LineDB.dbo.TV_TEMPERATURE
            WHERE  Note = 'SMT1车间'
		END
		ELSE IF @WorkcenterName IN('S19','S20','S21','S22','S23','S24','S25','S26','S27','S28','S29','S30')--SMT2车间
		BEGIN
		    SELECT 
				@temperature = temperature, 
				@humidity = humidity
            FROM    [172.16.9.151].LineDB.dbo.TV_TEMPERATURE
            WHERE  Note = 'SMT2车间'
		END
		ELSE IF @WorkcenterName IN('S35','S36','S37','S38','S39','S40','S41','S42')--SMT3车间
		BEGIN
		    SELECT  
				@temperature = temperature, 
				@humidity = humidity
            FROM    [172.16.9.151].LineDB.dbo.TV_TEMPERATURE
            WHERE  Note = 'SMT3车间'
		END
		ELSE IF @SiteId = 'SIT10000000G'--AI车间
		BEGIN
		    SELECT  
				@temperature = temperature, 
				@humidity = humidity
            FROM    [172.16.9.151].LineDB.dbo.TV_TEMPERATURE
            WHERE  Note = 'AI车间'

		END

		--add by FZP 2025-03-11 增加车间温湿度结果自动判断

		SELECT @InspectionRemark ='车间温度['+@temperature+']湿度['+@humidity+']' 

		SELECT  @InspectionResult=
		CASE  WHEN (CAST(@temperature AS FLOAT) >= 18 AND CAST(@temperature AS FLOAT) <= 28) 
         AND (CAST(@humidity AS FLOAT) >= 40 AND CAST(@humidity AS FLOAT) <= 70)
		THEN 'PASS'
		ELSE 'NG' END 

		IF @InspectionResult = 'NG' 
		BEGIN
			SET @I_ExceptionFieldName = 'InspectionRemark';
			SET @I_ReturnMessage = '检验结果为NG，请填写备注！'
			RETURN -1;
		END

		SELECT @InspectionRecordId = InspectionRecordId 
		FROM dbo.InspectionRecord 
		WHERE InspectionName = @InspectionName;

		--查询是否已经创建，如果已经创建，则修改
		IF EXISTS (
			SELECT 1 
			FROM dbo.InspectionRecordItem
			WHERE InspectionRecordId = @InspectionRecordId
			AND InspectionChild = @InspectionChildInfo
		)
		BEGIN
			UPDATE dbo.InspectionRecordItem
			SET InspectionResult = @InspectionResult,
			Remark = @InspectionRemark,
			ModifyDate = GETDATE(),
			ModifyUser = @I_OrBitUserName
			WHERE InspectionRecordId = @InspectionRecordId
			AND InspectionChild = @InspectionChildInfo
		
			SELECT '车间温度['+@temperature+']湿度['+@humidity+']' AS InspectionRemark
			--SET @I_ExceptionFieldName = 'InspectionName';
			set @I_ReturnMessage='ServerMessage:车间温湿度系统已自动判定，结果为:'+@InspectionResult+
			'  结果已自动生成，请勿点击结果进行二次判定。'
			RETURN 0;
		END
		ELSE
		BEGIN
		EXEC [dbo].[SysGetObjectPKId]
			'' ,
			'InspectionRecordItem' ,
			@InspectionRecordItemId OUTPUT;
	
		INSERT INTO dbo.InspectionRecordItem(InspectionRecordItemId, InspectionRecordId, InspectionKey,
					InspecttionItem, InspectionChild, InspectionResult, Remark, CreateUser)
		VALUES(@InspectionRecordItemId, @InspectionRecordId, @InspectionKey, @InspectionItem, 
				@InspectionChildInfo, @InspectionResult, @InspectionRemark, @I_OrBitUserName)
		
		--SELECT '' AS InspectionRemark
		--SET @I_ReturnMessage = '巡检记录登记成功!'
		--RETURN 0;     

		--SET @I_ExceptionFieldName = 'InspectionResult'
		SELECT '车间温度['+@temperature+']湿度['+@humidity+']' AS InspectionRemark
		set @I_ReturnMessage='ServerMessage:车间温湿度巡检单已生成，结果为:'+@InspectionResult+
		'  结果已自动生成，请勿点击结果进行二次判定。'
		return 0
	END
	END

	IF ISNULL(@InspectionChild,'') LIKE '%AOI目标良率≤98%预警，OA推送给相关责任人进行改善。
不良超标连续两个小时预警未改善，QMS系统强制停线。%'
	BEGIN

		DECLARE @OKRate NVARCHAR(50) = ''

	    SELECT
			@WorkcenterId = WorkcenterId
		FROM dbo.InspectionRecord WITH(NOLOCK) WHERE InspectionName = @InspectionName

		SELECT 
			@OKRate = OKRate
		FROM dbo.LineOKRate WITH(NOLOCK)
		WHERE LineOKRate.WorkcenterId = @WorkcenterId
		AND IsCancel = 0

		SET @I_ExceptionFieldName = 'InspectionResult'
		SELECT '良率['+ISNULL(@OKRate, '0')+']' AS InspectionRemark
		set @I_ReturnMessage='ServerMessage:数据已带出!'
		return 0
		
	END


	
	 --ADD BY FZP 增加自动获取AOI直通率 2025-03-12
	IF ISNULL(@InspectionChild,'') LIKE '1_AOI检测确认事项%'
	BEGIN


	DECLARE @LotSN NVARCHAR(50)=''
	DECLARE @QCNumber NVARCHAR(20)
	DECLARE @SMTNumber NVARCHAR(20)
	DECLARE @MOId NVARCHAR(20)=''

	SELECT
	@LotSN =b.Remark
	FROM dbo.InspectionRecord a
	INNER JOIN dbo.InspectionRecordItem b ON a.InspectionRecordId = b.InspectionRecordId
	WHERE a.InspectionName = @InspectionName AND b.InspectionChild LIKE '%首件是否正确%';



	IF ISNULL(@LotSN,'')<>''
	BEGIN

	SELECT @MOId=MOId FROM dbo.Lot WHERE LotSN=SUBSTRING(@LotSN, 0, 30)


	SELECT @QCNumber = COUNT(a.LotSN)   --QC炉后目检数量
        FROM    DCStoveStationScan a WITH ( NOLOCK )
        LEFT JOIN MO b WITH ( NOLOCK ) ON a.MOId = b.MOId
        --LEFT JOIN Product g WITH ( NOLOCK ) ON a.ProductId = g.ProductId
        --LEFT JOIN Workcenter h WITH ( NOLOCK ) ON a.WorkcenterId = h.WorkcenterId
        LEFT JOIN dbo.AOIUploadData aoi WITH ( NOLOCK ) ON aoi.PCB_SN = a.LotSN
        WHERE  a.MOId = @MOId AND a.CreateDate>=DATEADD(HOUR,-2,GETDATE()) AND a.CreateDate<=GETDATE()
	
	 SELECT @SMTNumber = COUNT(a.LotSN)  --基板SMT不良记录数
             FROM    DCStoveStationScan a
			 LEFT JOIN MO b ON a.MOId = b.MOId
            WHERE   a.MOId =@MOId AND a.CreateDate>=DATEADD(HOUR,-2,GETDATE()) AND a.CreateDate<=GETDATE()
			AND ISNULL(a.DefectCode,'') <> ''


	DECLARE @AOIRate NVARCHAR(20)

	SELECT @AOIRate = CASE 
                    WHEN @QCNumber = @SMTNumber THEN '0'
                    ELSE CAST((CAST(@QCNumber AS FLOAT) - CAST(@SMTNumber AS FLOAT)) / CAST(@QCNumber AS FLOAT) AS NVARCHAR(20))
                 END

	IF ISNULL(@AOIRate,'')<>''
	BEGIN
	SET @I_ExceptionFieldName = 'InspectionResult'
	--SELECT 'AOI直通率:['+ISNULL(@AOIRate, '0')+'%]' AS InspectionRemark
	SELECT 'AOI直通率:[' + ISNULL(FORMAT(ROUND(CAST(@AOIRate AS FLOAT) * 100, 2), 'N2'), '0.00') + '%]'  AS InspectionRemark
	SET @I_ReturnMessage='ServerMessage:数据已带出!'
	return 0
	END

	END
	ELSE
	BEGIN
	set @I_ReturnMessage='ServerMessage:首件确认数据未提交，请检查！'
	return -1
	END
	END



	/*IF ISNULL(@InspectionChild,'') LIKE '%烙铁及仪器设备是否有效接地和点检,点检查询SC3000,密码123456%'
	BEGIN

		DECLARE @StrSql NVARCHAR(4000)= '';
		DECLARE @StrDay VARCHAR(10) =  'D' + RIGHT('00' + CAST(DAY(GETDATE()) AS VARCHAR(30)), 2)
		DECLARE @AAA NVARCHAR(100) = ''
	    SELECT
			@WorkcenterId = WorkcenterId
		FROM dbo.InspectionRecord WITH(NOLOCK) WHERE InspectionName = @InspectionName

		SET @StrSql = 'SELECT @AAA =c.AssetTypeObjectId

		FROM dbo.AssetCheck WITH(NOLOCK)
		INNER JOIN dbo.AssetTypeObject c ON c.AssetTypeObjectid = AssetCheck.AssetTypeObjectId AND c.AssetHeadid = AssetCheck.Assetheadid
		WHERE AssetCheck.WorkcenterId = '''+@WorkcenterId+'''
		and LEFT(c.Value, 1) = ''D''
		AND CheckYYMM = FORMAT(GetDate(), ''yyyyMM'')
		AND  '+@StrDay+' = ''/    '''

		 EXEC sp_executesql
				@StrSQL ,
				N'@AAA NVARCHAR(100) OUT' ,
				@AAA OUTPUT;

		IF ISNULL(@AAA,'') = ''
		BEGIN
			
		    SET @I_ExceptionFieldName = 'InspectionResult'
			SELECT 'PASS' AS InspectionResult
			set @I_ReturnMessage='ServerMessage:数据已带出!'
			return 0
		END
		ELSE
		BEGIN
			SELECT
				@AAA = ObjectTypeName
			FROM dbo.AssetTypeObject WHERE AssetTypeObjectid = @AAA
		    SET @I_ExceptionFieldName = 'InspectionResult'
			SELECT 'NG' AS InspectionResult,@AAA AS InspectionRemark
			set @I_ReturnMessage='ServerMessage:数据已带出!'
			return 0
		END


	END*/
	SELECT '' AS InspectionRemark
	RETURN 0;     
END;
