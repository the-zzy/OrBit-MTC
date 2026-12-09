-- =============================================
-- Author:		<谭旭培>
-- Create date: <2024.05.27>
-- Description:	<记录掺沙实验结果>
-- Rev:1.00 
-- =============================================
CREATE PROCEDURE dbo.PDA_SaveCanShaTestResultDoMethod @I_Sender NVARCHAR(200) = '',                    --客户端执行按钮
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
												  @Operator VARCHAR(20) = '',														
                                                  @CanShaTestId CHAR(12) = '',
												  @TestResult VARCHAR(50) = '',
												  @TestWork NVARCHAR(50)


AS
BEGIN

    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;



	DECLARE @WorkcenterId CHAR(12) = ''
	DECLARE @WorkcenterName NVARCHAR(10) = ''
	DECLARE @LZ NVARCHAR(10) = ''
	DECLARE @TestItemName NVARCHAR(10) = ''
	DECLARE @WeiHao NVARCHAR(50) = ''
	DECLARE @PersonNumber VARCHAR(200) = ''
	DECLARE @LotSN NVARCHAR(500) = ''

	 --人员校验
    IF NOT EXISTS ( SELECT 1 FROM dbo.PersonInfo WHERE PersonNumber = @Operator )
    BEGIN
    	SET @I_ReturnMessage = '工号无效，请检查！';
        SET @I_ExceptionFieldName = 'Operator';
        RETURN -1;
    END;

    IF NOT EXISTS (SELECT 1 FROM dbo.CanShaTest WHERE CanShaTestId = @CanShaTestId)
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:查询有误，请检查！';
        SET @I_ExceptionFieldName = 'WorkcenterName';
        RETURN -1;
    END;

	SELECT
		@WorkcenterId = CanShaTest.WorkcenterId,
		@WorkcenterName = WorkcenterName,
		@TestItemName = TestItemName,
		@WeiHao = WeiHao,
		@lotSN = LotSN
	FROM dbo.Workcenter
	INNER JOIN dbo.CanShaTest ON CanShaTest.WorkcenterId = Workcenter.WorkcenterId
	WHERE CanShaTestId = @CanShaTestId

	PRINT @WorkcenterName

	IF LEFT(@WorkcenterName,1) IN('S','A')
		BEGIN


			SELECT
				@LZ = PersonName,
				@PersonNumber = EmpNo
			FROM dbo.WorkcenterStaff
			LEFT JOIN dbo.PersonInfo ON EmpNo = PersonNumber
			WHERE WorkcenterStaff.WorkcenterId = @WorkcenterId
			AND WorktimeGroup =CASE
				WHEN CONVERT(VARCHAR(5), GETDATE(), 108) > '07:30' 
					AND CONVERT(VARCHAR(5), GETDATE(), 108) < '19:30' THEN 'SMTD'				
				ELSE 'SMTN' END
			AND GWName = CASE
							WHEN @TestResult = 'AOI无法拦截'
							THEN 'AOI工程师'
							WHEN @TestResult = 'FAIL'
							THEN '生产拉长'
							WHEN @TestResult = '自动化无法拦截'
							THEN '工程技术员'
							ELSE
								'生产拉长'
							end

			IF @TestResult = 'AOI无法拦截'
			BEGIN
			    SELECT
					@PersonNumber=		STUFF(
				( SELECT DISTINCT '|'+EmpNo
					FROM dbo.WorkcenterStaff
						WHERE WorkcenterId = @WorkcenterId
						AND WorktimeGroup =CASE
							WHEN CONVERT(VARCHAR(5), GETDATE(), 108) > '07:30' 
								AND CONVERT(VARCHAR(5), GETDATE(), 108) < '19:30' THEN 'SMTD'				
							ELSE 'SMTN' END
						AND GWName IN('AOI工程师','品质拉长','品质工程师','品质主管')
					FOR XML PATH('')),  1, 1, '' ) 
			END
			ELSE IF @TestResult = 'FAIL'
			BEGIN
			    SELECT
					@PersonNumber=		STUFF(
				( SELECT DISTINCT '|'+EmpNo
					FROM dbo.WorkcenterStaff
						WHERE WorkcenterId = @WorkcenterId
						AND WorktimeGroup =CASE
							WHEN CONVERT(VARCHAR(5), GETDATE(), 108) > '07:30' 
								AND CONVERT(VARCHAR(5), GETDATE(), 108) < '19:30' THEN 'SMTD'				
							ELSE 'SMTN' END
						AND GWName IN('生产拉长','品质拉长','品质工程师','生产主管','品质主管')
					FOR XML PATH('')),  1, 1, '' ) 
			END
			ELSE IF @TestResult = '自动化无法拦截'
			BEGIN
			    SELECT
					@PersonNumber=		STUFF(
				( SELECT DISTINCT '|'+EmpNo
					FROM dbo.WorkcenterStaff
						WHERE WorkcenterId = @WorkcenterId
						AND WorktimeGroup =CASE
							WHEN CONVERT(VARCHAR(5), GETDATE(), 108) > '07:30' 
								AND CONVERT(VARCHAR(5), GETDATE(), 108) < '19:30' THEN 'SMTD'				
							ELSE 'SMTN' END
						AND GWName IN('工程技术员','品质拉长','品质工程师','品质主管')
					FOR XML PATH('')),  1, 1, '' ) 
			END




		END
		ELSE IF LEFT(@WorkcenterName,1)  = 'D'
		BEGIN
		    SELECT
				@LZ = PersonName,
				@PersonNumber = EmpNo
			FROM dbo.WorkcenterStaff
			LEFT JOIN dbo.PersonInfo ON EmpNo = PersonNumber
			WHERE WorkcenterStaff.WorkcenterId = @WorkcenterId
			--AND WorktimeGroup =CASE
			--	WHEN CONVERT(VARCHAR(5), @CreateDate, 108) > '07:30' 
			--		AND CONVERT(VARCHAR(5), @CreateDate, 108) < '19:30' THEN 'SMTD'				
			--	ELSE 'SMTN' END
			AND GWName =CASE
							WHEN @TestResult = 'AOI无法拦截'
							THEN 'AOI工程师'
							WHEN @TestResult = 'FAIL'
							THEN '生产拉长'
							WHEN @TestResult = '自动化无法拦截'
							THEN '工程技术员'
							ELSE
								'生产拉长'
							END

							PRINT @PersonNumber
							PRINT @TestResult

			IF @TestResult = 'AOI无法拦截'
			BEGIN
			    SELECT
					@PersonNumber=		STUFF(
				( SELECT DISTINCT '|'+EmpNo
					FROM dbo.WorkcenterStaff
						WHERE WorkcenterId = @WorkcenterId
						--AND WorktimeGroup =CASE
						--	WHEN CONVERT(VARCHAR(5), GETDATE(), 108) > '07:30' 
						--		AND CONVERT(VARCHAR(5), GETDATE(), 108) < '19:30' THEN 'SMTD'				
						--	ELSE 'SMTN' END
						AND GWName IN('AOI工程师','品质拉长','品质工程师','品质主管','审核-TV','工程主管')
					FOR XML PATH('')),  1, 1, '' ) 
			END
			ELSE IF @TestResult = 'FAIL'
			BEGIN
			    SELECT
					@PersonNumber=		STUFF(
				( SELECT DISTINCT '|'+EmpNo
					FROM dbo.WorkcenterStaff
						WHERE WorkcenterId = @WorkcenterId
						--AND WorktimeGroup =CASE
						--	WHEN CONVERT(VARCHAR(5), GETDATE(), 108) > '07:30' 
						--		AND CONVERT(VARCHAR(5), GETDATE(), 108) < '19:30' THEN 'SMTD'				
						--	ELSE 'SMTN' END
						AND GWName IN('生产拉长','品质拉长','品质工程师','生产主管','品质主管','审核-TV','工程主管')
					FOR XML PATH('')),  1, 1, '' ) 
			END
			ELSE IF @TestResult = '自动化无法拦截'
			BEGIN
			    SELECT
					@PersonNumber=		STUFF(
				( SELECT DISTINCT '|'+EmpNo
					FROM dbo.WorkcenterStaff
						WHERE WorkcenterId = @WorkcenterId
						--AND WorktimeGroup =CASE
						--	WHEN CONVERT(VARCHAR(5), GETDATE(), 108) > '07:30' 
						--		AND CONVERT(VARCHAR(5), GETDATE(), 108) < '19:30' THEN 'SMTD'				
						--	ELSE 'SMTN' END
						AND GWName IN('工程技术员','品质拉长','品质工程师','品质主管','审核-TV','工程主管')
					FOR XML PATH('')),  1, 1, '' ) 
			END
                            
		END


	
	IF @TestResult != 'PASS'
	BEGIN
		SET @PersonNumber = @PersonNumber +'|2061399'
		PRINT @PersonNumber


		SET @I_ReturnMessage = 'MES:掺沙实验线别['+@WorkcenterName+'],实验项目'+@TestItemName+',位号['+@WeiHao+'],SN['+@LOTSN+']实验结果为'+@TestResult
	    EXEC dbo.SendMsgToOADoMethod
		    @SendMsg = @I_ReturnMessage , -- nvarchar(max)
		    @UserName = @PersonNumber -- nvarchar(max)1001942|2061399|
	END

	PRINT @LZ

	--SELECT @TestWork
	--RETURN 

    UPDATE dbo.CanShaTest
	SET TestResult = @TestResult,
	TestEndDate = GETDATE(),
	ResultUser = @Operator,
	ZeRenLaZhang = @LZ,
	TestWork=@TestWork
	
	WHERE CanShaTestId = @CanShaTestId

	SELECT '' AS WorkcenterName, '' AS MOName,'' AS LotSN,'' AS WeiHao,'' AS TestItemName,'' AS TestResult,''AS TestWork
    SET @I_ReturnMessage = 'ServerMessage:掺沙实验结果记录成功！';
    SET @I_ExceptionFieldName = 'WorkcenterName';
    RETURN 0;
END;
