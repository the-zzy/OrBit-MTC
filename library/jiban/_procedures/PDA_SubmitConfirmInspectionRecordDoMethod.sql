-- =============================================
-- Author:		<LIZH>
-- Create date: <2023.08.01>
-- Update date: <2023.08.01>
-- Description:	<提交巡检报告>
-- Rev:1.00 
-- =============================================
CREATE PROCEDURE [dbo].[PDA_SubmitConfirmInspectionRecordDoMethod]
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
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(MAX) = '' ,  		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
    @InspectionName VARCHAR(20) = ''   
AS
BEGIN

    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
   
    DECLARE @Remark NVARCHAR(MAX);
   
    DECLARE @Result INT;
   
    IF ISNULL(@I_PKId, '') <> '' AND EXISTS (
    	SELECT 1 
		FROM dbo.InspectionRecord 
		WHERE InspectionRecordId = @I_PKId
		AND Status IN (0, 2)
    )
    BEGIN
    	SELECT @InspectionName = InspectionName FROM dbo.InspectionRecord WHERE InspectionRecordId = @I_PKId
    END
    
   
	IF NOT EXISTS (
		SELECT 1 
		FROM dbo.InspectionRecord 
		WHERE InspectionName = @InspectionName
		AND Status IN (0, 2)
	)
	BEGIN
		SET @I_ReturnMessage = '巡检单已提交或不存在，请检查！';
		RETURN -1;
	END
	
	IF EXISTS (
		SELECT 1
		FROM dbo.InspectionRecord a
		INNER JOIN dbo.InspectionRecordItem b ON a.InspectionRecordId = b.InspectionRecordId
		WHERE a.InspectionName = @InspectionName
		AND b.InspectionKey = 'SMT'
		AND ISNULL(b.InspectionResult, '') = ''
	)
	BEGIN
		SELECT @Remark = b.InspectionChild
		FROM dbo.InspectionRecord a
		INNER JOIN dbo.InspectionRecordItem b ON a.InspectionRecordId = b.InspectionRecordId
		WHERE a.InspectionName = @InspectionName
		AND b.InspectionKey = 'SMT'
		AND ISNULL(b.InspectionResult, '') = '';
		
		--SELECT @Remark AS InspectionRemark;
		SET @I_ReturnMessage = 'ReturnMessage: 【待检】'  + @Remark;
		RETURN -1;
	END
	
	
	EXEC dbo.API_SubmitInspectionRecord 
		@InspectionName = @InspectionName,
		@Result = @Result OUTPUT;
	
	IF @Result = 1
	BEGIN
		UPDATE dbo.InspectionRecord 
		SET Status = 1, SyncDate = GETDATE()
		WHERE InspectionName = @InspectionName;
		SET @I_ReturnMessage = '提交成功！';
		RETURN 0;
	END
	ELSE 
	BEGIN
		UPDATE dbo.InspectionRecord SET Status = 2 WHERE InspectionName = @InspectionName;
		SET @I_ReturnMessage = '提交失败！';
		RETURN -1;
	END
	
	RETURN 0;     
END;