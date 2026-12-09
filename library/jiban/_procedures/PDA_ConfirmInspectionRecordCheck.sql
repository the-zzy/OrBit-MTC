-- =============================================
-- Author:		<LIZH>
-- Create date: <2023.07.28>
-- Update date: <2023.07.28>
-- Description:	<创建巡检单>
-- Rev:1.00 
-- =============================================
CREATE PROCEDURE dbo.PDA_ConfirmInspectionRecordCheck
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
    @InspectionKey NVARCHAR(50) = '',
    @InspectionKeyId CHAR(12) = '',
    @InspectionItem NVARCHAR(50) = '',
    @InspectionItemId CHAR(12) = '',
    @InspectionChild NVARCHAR(MAX) = '',
    @InspectionChildId CHAR(12) = '',
    @InspectionResult VARCHAR(20) = '',
    @InspectionRemark NVARCHAR(MAX) = '',
    @InspectionChildInfo NVARCHAR(MAX) = ''
AS
BEGIN

    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
   
    DECLARE @InspectionRecordId CHAR(12);
    DECLARE @InspectionRecordItemId CHAR(12);

	IF @I_Sender = 'Load'
	BEGIN
		SELECT @InspectionName AS InspectionName;
		RETURN 0;
	END
	
	IF ISNULL(@InspectionKey, '') = ''
	BEGIN
		SET @I_ExceptionFieldName = 'InspectionKey';
		SET @I_ReturnMessage = '关键不能为空,请检查！'
		RETURN -1;
	END
	
	IF ISNULL(@InspectionItem, '') = ''
	BEGIN
		SET @I_ExceptionFieldName = 'InspectionItem';
		SET @I_ReturnMessage = '管控点不能为空,请检查！'
		RETURN -1;
	END
	
	IF ISNULL(@InspectionChild, '') = '' OR ISNULL(@InspectionChildInfo, '') = ''
	BEGIN
		SET @I_ExceptionFieldName = 'InspectionChild';
		SET @I_ReturnMessage = '检验选项不能为空,请检查！'
		RETURN -1;
	END
	
	IF ISNULL(@InspectionResult, '') = ''
	BEGIN
		SET @I_ExceptionFieldName = 'InspectionResult';
		SET @I_ReturnMessage = '检验结果不能为空,请检查！'
		RETURN -1;
	END
	
	IF @InspectionResult = 'NG' AND @InspectionRemark = ''
	BEGIN
		SET @I_ExceptionFieldName = 'InspectionRemark';
		SET @I_ReturnMessage = '检验结果为NG时备注不能为空,请检查！'
		RETURN -1;
	END
	
	
	IF NOT EXISTS (
		SELECT 1 FROM dbo.InspectionRecord 
		WHERE InspectionName = @InspectionName
		AND Status = 0
	)
	BEGIN
		SET @I_ExceptionFieldName = 'InspectionName';
		SET @I_ReturnMessage = '巡检单不存在或已提交,请检查！'
		RETURN -1;
	END;
	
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
		
		--SET @I_ExceptionFieldName = 'InspectionName';
		SET @I_ReturnMessage = '巡检记录修改成功!'
		RETURN 0;
	END
	
	
	EXEC [dbo].[SysGetObjectPKId]
		'' ,
		'InspectionRecordItem' ,
		@InspectionRecordItemId OUTPUT;
	
	INSERT INTO dbo.InspectionRecordItem(InspectionRecordItemId, InspectionRecordId, InspectionKey,
				InspecttionItem, InspectionChild, InspectionResult, Remark, CreateUser)
	VALUES(@InspectionRecordItemId, @InspectionRecordId, @InspectionKey, @InspectionItem, 
			@InspectionChildInfo, @InspectionResult, @InspectionRemark, @I_OrBitUserName)
		
	SELECT '' AS InspectionRemark
	SET @I_ReturnMessage = '巡检记录登记成功!'
	RETURN 0;     
END;
