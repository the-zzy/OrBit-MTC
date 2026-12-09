-- =============================================
-- Author:		<FZP>
-- Create date: <2025.03.10>
-- Description:	<SMT制程查询>
-- Rev:1.00 
-- =============================================
CREATE PROCEDURE [dbo].[PDA_InspectionSMTRecordQuery]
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
	@InspectionChild NVARCHAR(100)=''
AS
BEGIN

    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

	DECLARE @WorkcenterId CHAR(12) = ''
	DECLARE @Remark NVARCHAR(100)=''
	--DECLARE @InspectionRecordId CHAR(12);
 --   DECLARE @InspectionRecordItemId CHAR(12);

	--SELECT @InspectionRecordId = a.InspectionRecordId 
	--FROM dbo.InspectionRecord  a
	--WHERE InspectionName = @InspectionName;


	--SELECT @InspectionRecordItemId =a.InspectionRecordItemId 
	--FROM dbo.InspectionRecordItem a
	--WHERE a.InspectionRecordId=@InspectionRecordId 
	--AND a.InspectionChild LIKE '%温湿度%'

	IF ISNULL(@InspectionChild,'') LIKE '%车间温湿度确认（23℃±5℃）（40%-70%）%'
	BEGIN

		DECLARE 
			@SiteId CHAR(12) = '',
			@WorkcenterName NVARCHAR(50) = '',
			@temperature NVARCHAR(50) = '',
			@humidity NVARCHAR(50) = ''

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

		SELECT @Remark= '车间温度['+@temperature+']湿度['+@humidity+']'

	END
   
    IF EXISTS (
    	 SELECT 1 
		FROM dbo.InspectionRecord  a
		LEFT JOIN dbo.InspectionRecordItem b ON b.InspectionRecordId = a.InspectionRecordId
		WHERE a.InspectionName = @InspectionName 
		AND b.InspectionChild LIKE '%温湿度%'

    )
    BEGIN 
		SELECT  b.InspectionKey AS InspectionKey,@Remark AS InspectionRemark,
		CASE  WHEN (CAST(@temperature AS FLOAT) >= 18 AND CAST(@temperature AS FLOAT) <= 28) 
         AND (CAST(@humidity AS FLOAT) >= 40 AND CAST(@humidity AS FLOAT) <= 70)
		THEN 'PASS'
		ELSE 'NG' END AS InspectionResult
		FROM dbo.InspectionRecord  a
		LEFT JOIN dbo.InspectionRecordItem b ON b.InspectionRecordId = a.InspectionRecordId
		WHERE a.InspectionName = @InspectionName 
		AND b.InspectionChild LIKE '%温湿度%'

    END
    ELSE
    	SELECT '' AS InspectionResult, '' AS InspectionRemark;  
	
	RETURN 0;     
END;
