ALTER   PROCEDURE [dbo].[Txn_TemplateMatchingScanDoMethod]
    @I_Sender NVARCHAR(200) = '' , --客户端执行按钮
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT , --向客户端报告引起冲突的字段
	@I_LanguageId CHAR(1) = '' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
	@I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
	@I_PKId CHAR(12) = '' ,				--主键 
    @I_ParentPKId CHAR(12) = '' ,			--父级主键 
    @I_Parameter NVARCHAR(100) = '' ,		--插件参数
	
	---------------------------自定义参数-----------------------------
	@MoName NVARCHAR(50)='',
	@TMNumber NVARCHAR(50)='',
	@ScanCount int=0, 
	@RemindQty int=0, 
	@PersonNumber NVARCHAR(50)='' ,
	@WorkcenterId CHAR(12)=''

AS
BEGIN  
	
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
	DECLARE @ProductId CHAR(12)=''
	DECLARE @Moid CHAR(12)=''
	DECLARE @MoQty int=0				--工单数量
	DECLARE @MOSequence NVARCHAR(50)=''
	DECLARE @SoName NVARCHAR(50)=''
	DECLARE @S_MoName NVARCHAR(50)=''
	DECLARE @ToolManageId CHAR(12)=''
	DECLARE @TMMaxQty int=0				--最大使用次数

	DECLARE   @WorkcenterName NVARCHAR(50)='' 
	DECLARE @UserName NVARCHAR(50)=''
	DECLARE @CreateDate DATETIME		--最新扫描时间
	DECLARE @TMUsedInfoId  CHAR(12)=''
	DECLARE @ToolModel NVARCHAR(50)=''
	
	DECLARE @ProductName NVARCHAR(50)=''
	DECLARE @FactoryId CHAR(12)=''		--M工单所属工厂，用于配对S工单
	  
	IF ISNULL(@PersonNumber,'')=''
	BEGIN 
		SELECT  '' AS PersonNumber ,'error.png' AS WarnImage  
		SET @I_ReturnMessage = 'ServerMessage:请输入工号！';
		SET @I_ExceptionFieldName='PersonNumber'
		RETURN -1; 
	END  
	ELSE	 
	BEGIN  
		IF  NOT EXISTS(SELECT 1 FROM dbo.PersonInfo WHERE PersonNumber=@PersonNumber AND IsActivity=1)
		BEGIN  
			SELECT  '' AS PersonNumber ,'error.png' AS WarnImage 
			SET @I_ExceptionFieldName='PersonNumber'
			SET @I_ReturnMessage = 'ServerMessage:工号['+@MoName+']不存在或失效，请检查！';
			RETURN -1; 
		END 
	END  


	IF ISNULL(@MoName,'')=''
	BEGIN 
		SELECT  '' AS MoName ,'error.png' AS WarnImage 
		SET @I_ExceptionFieldName='MOName'
		SET @I_ReturnMessage = 'ServerMessage:请输入工单号！';
		RETURN -1; 
	END  
	ELSE	 
	BEGIN 
		SELECT  @Moid=MOId, @MoQty=MOQtyRequired, @MOSequence=m.MOSequence,@ProductName=p.prdname,@SoName=m.SOName,@FactoryId=m.FactoryId
		FROM dbo.MO m WITH(nolock)
		INNER JOIN dbo.Product p WITH(NOLOCK) ON p.ProductId = m.ProductId
		WHERE MOName=@MoName OR MOName='00'+@MOName
		IF ISNULL(@Moid,'')=''
		BEGIN  
			SELECT  '' AS MoName ,'error.png' AS WarnImage  
			SET @I_ExceptionFieldName='MOName'
			SET @I_ReturnMessage = 'ServerMessage:工单号['+@MoName+']不存在，请检查！';
			RETURN -1; 
		END 
	END 
	

	IF ISNULL(@WorkcenterId,'')=''
	BEGIN 
		SELECT  '' AS MOName ,'error.png' AS WarnImage  
		SET @I_ReturnMessage = 'ServerMessage:请扫描条码带出工单，品号和线体等信息...！';
		SET @I_ExceptionFieldName='MOName'
		RETURN -1; 
	END 
	 
	IF ISNULL(@TMNumber,'')=''
	BEGIN 
		SELECT  '' AS TMNumber ,'error.png' AS WarnImage  
		SET @I_ReturnMessage = 'ServerMessage:请扫描套模编号！';
		SET @I_ExceptionFieldName='TMNumber'
		RETURN -1; 
	END  
	ELSE	 
	BEGIN  
		--SELECT * FROM dbo.UserCode WHERE ParentUserCodeId='URC1000000O8' 
		
		SELECT @ToolManageId=ToolManageId,@ScanCount=ISNULL(CanuseNumber,0),@TMMaxQty=WarningNumber , @ProductId=a.Productid ,@ToolModel=a.ToolModel
		FROM dbo.ToolManage a 
        LEFT JOIN dbo.Product p WITH(NOLOCK) ON p.ProductId = a.Productid
		WHERE ToolTypeId='URC1000002B8' AND ToolNumber=@TMNumber

		IF ISNULL(@ToolManageId,'')=''
		BEGIN  
			SELECT  '' AS TMNumber ,'error.png' AS WarnImage 
			SET @I_ReturnMessage = 'ServerMessage:扫描【'+@TMNumber+'】不是套模编号，请检查！';
			SET @I_ExceptionFieldName='TMNumber'
			RETURN -1; 
		END
		 

		DECLARE @Smoid  CHAR(12)=@Moid
		DECLARE @SPrdnameId  CHAR(12)='' 
		  
		SELECT @SPrdnameId=ProductId FROM dbo.Product WITH(NOLOCK) WHERE prdname=dbo.[ProdcutConvert](@ProductName,'S' ) 
		IF  RIGHT(@ProductName,4) LIKE '%M%'
		BEGIN
			SELECT  @Smoid=MOId,@S_MoName=MOName FROM  MO WITH(NOLOCK) 
			WHERE  MO.ProductId =@SPrdnameId  AND MO.MOQtyRequired = @MoQty AND MO.MOSequence =@MOSequence AND SoName=@SoName AND MO.FactoryId=@FactoryId
		 
			IF  ISNULL(@S_MoName,'')=''
			BEGIN
				SELECT TOP 1  @Smoid=MOId,@S_MoName=MOName FROM  MO WITH(NOLOCK) 
				WHERE  MO.ProductId =@SPrdnameId  AND MO.MOSequence =@MOSequence AND SoName=@SoName AND MO.FactoryId=@FactoryId AND MOERPStatus='已释放'  
			END  
		END 
		ELSE
        BEGIN
			SET @S_MoName=@MoName
		END 
		IF ISNULL(@S_MoName,'')=''
		BEGIN  
			SET @I_ReturnMessage = 'ServerMessage:say{Erorr.wav}系统中未查找到对应工单料号，无法校验套模!';    	
			SELECT  '' AS TMNumber ,'error.png' AS WarnImage 
			RETURN -1;
		END    

		SELECT a.Productid,p.prdname 
		INTO #ToolManageTemp
		FROM	(
		SELECT DISTINCT i.Productid  FROM ToolManage t WITH(nolock)
		LEFT JOIN dbo.ToolManageItem i WITH(nolock) ON i.ToolManageID = t.ToolManageId
		WHERE ToolModel=@ToolModel AND  ToolTypeId='URC1000002B8'
		UNION 
		SELECT  @ProductId ) a
		INNER JOIN dbo.Product p WITH(NOLOCK) ON p.ProductId = a.Productid 


		 
		IF NOT EXISTS(SELECT 1 FROM #ToolManageTemp)
		BEGIN 
			SET @I_ReturnMessage = 'ServerMessage:say{Erorr.wav}系统该套模【'+@TMNumber+'】未维护料号，请检查!';    
			SELECT  '' AS TMNumber ,'error.png' AS WarnImage 
			RETURN -1;
		END 
		ELSE 
		BEGIN  
			IF  NOT EXISTS(SELECT 1 FROM  dbo.MOItem m WITH(nolock)  INNER JOIN #ToolManageTemp t  ON t.ProductId = m.ProductId WHERE m.MOId=@Smoid ) 
            BEGIN  
                DECLARE @PrdNames NVARCHAR(MAX)=''
                SELECT @PrdNames = STUFF(
                    (SELECT DISTINCT ',' +   prdname 
                    FROM #ToolManageTemp
                    FOR XML PATH('')), 
                    1, 1, '')
                SET @I_ReturnMessage = 'ServerMessage:say{Erorr.wav}此套模【'+@TMNumber+'】对应S工单【'+@Smoid+'//'+@S_MoName+'】只在料号【'+@PrdNames+'】上使用，此工单Bom清单不包含【'+@PrdNames+'】，请检查!';
				SELECT  '' AS TMNumber ,'error.png' AS WarnImage 
                RETURN -1;
            END 
		END  
		 
		DROP TABLE	#ToolManageTemp 

		IF @TMMaxQty<@ScanCount
		BEGIN
			SELECT  '' AS TMNumber ,'error.png' AS WarnImage  
			SET @I_ReturnMessage = 'ServerMessage:扫描套模编号【'+@TMNumber+'】已扫描【'+CAST(@ScanCount AS VARCHAR)+'】超出最大使用次数【'+CAST(@TMMaxQty AS VARCHAR)+'】！';
			SET @I_ExceptionFieldName='TMNumber'
			RETURN -1; 
		END 
		 
		SELECT CreateDate, TMUsedInfoId, Moid,WorkcenterId
		INTO #T_TMUsedInfo
		FROM dbo.TMUsedInfo WHERE ToolManageId=@ToolManageId  
		  
		IF EXISTS(SELECT 1 FROM #T_TMUsedInfo )
		BEGIN  
			SELECT  @CreateDate=MAX(CreateDate)  FROM #T_TMUsedInfo  
			IF (DATEDIFF(MINUTE,@CreateDate,GETDATE())<5)
			BEGIN 
				SELECT  '' AS TMNumber ,'error.png' AS WarnImage  
				SET @I_ReturnMessage = 'ServerMessage:套模编号【'+@TMNumber+'】五分钟内不能重复扫描！';
				SET @I_ExceptionFieldName='TMNumber'
				RETURN -1;  
			END   
			SELECT  @TMUsedInfoId=TMUsedInfoId FROM #T_TMUsedInfo  WHERE Moid=@Moid AND WorkcenterId=@WorkcenterId
			IF ISNULL(@TMUsedInfoId,'')<>''
			BEGIN 
				UPDATE TMUsedInfo SET UsedCount=ISNULL(UsedCount,0)+1,CreateDate=GETDATE() WHERE TMUsedInfoId=@TMUsedInfoId 
				UPDATE dbo.ToolManage SET CanuseNumber=ISNULL(CanuseNumber,0)+1 WHERE ToolManageId=@ToolManageId 

				
				SELECT  '' AS TMNumber ,'ok.png' AS WarnImage , @ScanCount+1 AS ScanCount ,  @TMMaxQty-@ScanCount-1  AS RemindQty  
				SET @I_ReturnMessage = 'ServerMessage:套模编号【'+@TMNumber+'】扫描成功！';
				SET @I_ExceptionFieldName='TMNumber'
				RETURN 0; 
			END 
		END  

		INSERT INTO dbo.TMUsedInfo
		(
			TMUsedInfoId,
			ToolManageId,
			WorkcenterId,
			Moid,
			UsedCount,
			CreateDate
		)
		SELECT dbo.Fn_GetObjectPKId(12,'TMUsedInfo',NEXT VALUE FOR TMUsedInfo_PK),@ToolManageId,@WorkcenterId,@Moid,1,GETDATE() 

		UPDATE dbo.ToolManage SET CanuseNumber=ISNULL(CanuseNumber,0)+1 WHERE ToolManageId=@ToolManageId 
		SELECT  '' AS TMNumber ,'ok.png' AS WarnImage , @ScanCount+1 AS ScanCount ,   @TMMaxQty-@ScanCount-1  AS RemindQty 
		SET @I_ReturnMessage = 'ServerMessage:套模编号【'+@TMNumber+'】扫描成功！';
		SET @I_ExceptionFieldName='TMNumber'
		RETURN 0; 
	END   
END 









