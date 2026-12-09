-- =============================================
-- Author:		<谭旭培>
-- Create date: <2024.05.21>
-- Description:	<首件检验录入>
-- Rev:1.00 
-- =============================================
CREATE PROCEDURE dbo.PDA_ConfirmQC_FAI_InsCheckDoMethod @I_Sender NVARCHAR(200) = '',                    --客户端执行按钮
                                                       @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT,      --返回的信息,支持多语言
                                                       @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT, --向客户端报告引起冲突的字段
                                                       @I_LanguageId CHAR(1) = '1',                     --客户端传入的语言ID
                                                       @I_PlugInCommand VARCHAR(5) = '',                --插件命令
                                                       @I_OrBitUserId CHAR(12) = '',                    --用户ID
                                                       @I_OrBitUserName NVARCHAR(100) = '',             --用户名
                                                       @I_ResourceId CHAR(12) = '',                     --资源ID(如果资源不在资源清单中，那么它将是空的)
                                                       @I_ResourceName NVARCHAR(100) = '',              --资源名
                                                       @I_PKid CHAR(12) = '',                           --主键
                                                       @I_ParentPKId CHAR(12) = '',                     --父级主键
                                                       @I_Parameter NVARCHAR(MAX) = '',                 --插件参数
                                                                                                        --以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
                                                       @QC_FAI_InsName VARCHAR(50) = '',
                                                       @QC_FAI_InsId CHAR(12) = '',
                                                       @QC_FAI_InsItemId CHAR(12) = '',
                                                       @InspectionResult VARCHAR(20) = '',
                                                       @InspectionRemark NVARCHAR(MAX) = ''
AS
BEGIN

    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    DECLARE @InspectionRecordId CHAR(12);
    DECLARE @InspectionRecordItemId CHAR(12);
	DECLARE @ItemName NVARCHAR(50) = ''
	DECLARE @WorkcenterId CHAR(12) = ''
	DECLARE @WorkcenterName NVARCHAR(10) = ''
	DECLARE @LZ VARCHAR(20) = ''
	DECLARE @SH VARCHAR(20) = ''

    IF @I_Sender = 'Load'
    BEGIN

        SELECT @QC_FAI_InsId = QC_FAI_InsId FROM dbo.QC_FAI_Ins WHERE InsName = @QC_FAI_InsName

        IF ISNULL(@QC_FAI_InsId, '') = ''
        BEGIN
            SET @I_ReturnMessage = '请先创建检验单！'
            RETURN -1;
        END

        SELECT @QC_FAI_InsName AS QC_FAI_InsName, @QC_FAI_InsId AS QC_FAI_InsId
        RETURN 0;
    END

    IF ISNULL(@QC_FAI_InsId, '') = ''
    BEGIN
        SET @I_ReturnMessage = '请先创建检验单！'
        RETURN -1;
    END

    IF ISNULL(@QC_FAI_InsItemId, '') = ''
    BEGIN
        SET @I_ExceptionFieldName = 'InspectionItemName';
        SET @I_ReturnMessage = '请选择检验项！'
        RETURN -1;
    END

    IF ISNULL(@InspectionResult, '') = ''
    BEGIN
        SET @I_ExceptionFieldName = 'InspectionResult';
        SET @I_ReturnMessage = '请选择检验结果！'
        RETURN -1;
    END



    UPDATE
        dbo.QC_FAI_InsItem
    SET
        CheckResult = @InspectionResult,
        ReMark = @InspectionRemark
    WHERE QC_FAI_InsItemId = @QC_FAI_InsItemId

	SELECT
		@ItemName = InspectionItemName
	FROM dbo.QC_FAI_InsItem
	WHERE QC_FAI_InsItemId = @QC_FAI_InsItemId

	IF @ItemName = '条码检查'
	BEGIN
	    UPDATE dbo.QC_FAI_Ins
		SET LotSN = @InspectionRemark
		WHERE QC_FAI_InsId = @QC_FAI_InsId
	END


    IF EXISTS (SELECT 1 FROM dbo.QC_FAI_InsItem WHERE QC_FAI_InsId = @QC_FAI_InsId AND ISNULL(CheckResult, '') = '')
    BEGIN
		SELECT '' AS InspectionRemark
        SET @I_ReturnMessage = '检验项['+@ItemName+']记录成功请选择下一项!'

        RETURN 0;
    END
    ELSE
    BEGIN
		
		SELECT
			@WorkcenterId = QC_FAI_Ins.WorkcenterId,
			@WorkcenterName = WorkcenterName
		FROM dbo.QC_FAI_Ins
		LEFT JOIN dbo.Workcenter ON Workcenter.WorkcenterId = QC_FAI_Ins.WorkcenterId
		WHERE QC_FAI_InsId = @QC_FAI_InsId

		IF LEFT(@WorkcenterName,1) IN('S','A')
		BEGIN
			SELECT
				@LZ = PersonName
			FROM dbo.WorkcenterStaff
			LEFT JOIN dbo.PersonInfo ON EmpNo = PersonNumber
			WHERE WorkcenterStaff.WorkcenterId = @WorkcenterId
			AND WorktimeGroup =CASE
				WHEN CONVERT(VARCHAR(5), GETDATE(), 108) > '07:30' 
					AND CONVERT(VARCHAR(5), GETDATE(), 108) < '19:30' THEN 'SMTD'				
				ELSE 'SMTN' END
			AND GWName = '拉长确认'

			SELECT
				@SH = PersonName
			FROM dbo.WorkcenterStaff
			LEFT JOIN dbo.PersonInfo ON EmpNo = PersonNumber
			WHERE WorkcenterStaff.WorkcenterId = @WorkcenterId
			AND WorktimeGroup =CASE
				WHEN CONVERT(VARCHAR(5), GETDATE(), 108) > '07:30' 
					AND CONVERT(VARCHAR(5), GETDATE(), 108) < '19:30' THEN 'SMTD'				
				ELSE 'SMTN' END
			AND GWName = '审核'
			AND OperatorType = '2'
		END
		ELSE IF LEFT(@WorkcenterName,1)  = 'D'
		BEGIN
		    SELECT
				@LZ = PersonName
			FROM dbo.WorkcenterStaff
			LEFT JOIN dbo.PersonInfo ON EmpNo = PersonNumber
			WHERE WorkcenterStaff.WorkcenterId = @WorkcenterId
			--AND WorktimeGroup =CASE
			--	WHEN CONVERT(VARCHAR(5), @CreateDate, 108) > '07:30' 
			--		AND CONVERT(VARCHAR(5), @CreateDate, 108) < '19:30' THEN 'SMTD'				
			--	ELSE 'SMTN' END
			AND GWName = '拉长确认'

			SELECT
				@SH = PersonName
			FROM dbo.WorkcenterStaff
			LEFT JOIN dbo.PersonInfo ON EmpNo = PersonNumber
			WHERE WorkcenterStaff. WorkcenterId = @WorkcenterId
			--AND WorktimeGroup =CASE
			--	WHEN CONVERT(VARCHAR(5), @CreateDate, 108) > '07:30' 
			--		AND CONVERT(VARCHAR(5), @CreateDate, 108) < '19:30' THEN 'SMTD'				
			--	ELSE 'SMTN' END
			AND GWName = '审核'
			AND OperatorType = '2'
		END
		

		IF ISNULL(@LZ,'')=''
		BEGIN
        
			SET @I_ReturnMessage = '线体未维护拉长确认数据，请检查插件WKCT!'

            RETURN -1;
		END
        
		


        IF EXISTS (SELECT 1 FROM dbo.QC_FAI_InsItem WHERE QC_FAI_InsId = @QC_FAI_InsId AND CheckResult = 'NG')
        BEGIN
			
			

            UPDATE dbo.QC_FAI_Ins SET InsStates = 1, InsResult = 'NG',LaZhangConfirm = @LZ,AuditUser = @SH WHERE QC_FAI_InsId = @QC_FAI_InsId

            SET @I_ReturnMessage = '该检验单已完成,结果为NG!'

            RETURN 0;
        END
        ELSE
        BEGIN
            UPDATE dbo.QC_FAI_Ins SET InsStates = 1, InsResult = 'PASS',LaZhangConfirm = @LZ,AuditUser = @SH WHERE QC_FAI_InsId = @QC_FAI_InsId

            SET @I_ReturnMessage = '该检验单已完成,结果为PASS!'

            RETURN 0;
        END


    END




END;
