
-- =============================================
-- Author:		<1001714>
-- Create date: <10 25 2023 12:05PM>
-- Description:	为ExceptionRecord创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ExceptionRecordTreeView]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_FiltCondition NVARCHAR(MAX) = '' ,	--过滤条件表达式
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKId CHAR(12) = '' ,				--主键
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(100) = ''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView
    DECLARE @ftpId CHAR(12);
    CREATE TABLE #tempFtpFile
        (
          [FtpFileId] CHAR(12) ,
          [FtpFileName] NVARCHAR(240) ,
          [FtpDirectory] NVARCHAR(100) ,
          [FtpFileDescription] NVARCHAR(500) ,
          [FtpFileSize] BIGINT ,
          [PluginCommand] NVARCHAR(10) ,
          [UploadUser] NVARCHAR(50) ,
          [UploadComputer] NVARCHAR(50) ,
          [PKId] CHAR(12) ,
          [CreateDate] DATETIME
        );

	-----------同步照明TV数据-------------------
    --INSERT  INTO #tempFtpFile
    --        SELECT  a.*
    --        FROM    [172.23.9.63].OrBitXIZC.dbo.FtpFile a
    --        LEFT JOIN dbo.FtpFile b ON b.FtpFileId = a.FtpFileId
    --        WHERE   a.CreateDate > GETDATE() - 7 AND a.PluginCommand = 'expr' AND b.FtpFileId IS NULL; 

    INSERT  INTO #tempFtpFile
            SELECT  a.*
            FROM    [172.16.8.31].OrBitXIZC.dbo.FtpFile a
            LEFT JOIN dbo.FtpFile b ON b.FtpFileId = a.FtpFileId
            WHERE   a.CreateDate > GETDATE() - 7 AND a.PluginCommand = 'expr' AND b.FtpFileId IS NULL; 

    INSERT  INTO FtpFile
            SELECT  *
            FROM    #tempFtpFile;
	----------------------------------------------

    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
			--SELECT @ftpId=ProblemPicture FROM dbo.ExceptionRecord WHERE ExceptionRecordId =@I_PKId AND WorkShop='照明'
			--IF @ftpId <> ''
			--BEGIN
			--	INSERT INTO dbo.FtpFile
			--	(
			--		FtpFileId,
			--		FtpFileName,
			--		FtpDirectory,
			--		FtpFileDescription,
			--		FtpFileSize,
			--		PluginCommand,
			--		UploadUser,
			--		UploadComputer,
			--		PKId,
			--		CreateDate
			--	)
			--	SELECT * FROM [172.23.9.63].OrBitXIZC.dbo.FtpFile WHERE FtpFileId =@ftpId
			--END
		
        SELECT  ExceptionRecordId, CONVERT(VARCHAR(20), CreateDate, 120) AS '创建时间', WorkShop AS '事业部', BusiModule,ProblemType,PlugId,
                --CASE ProblemLevel
                --  WHEN 'A' THEN 'A.生产业务中断'
                --  WHEN 'B' THEN 'B.系统对接异常'
                --  WHEN 'C' THEN 'C.点收入库异常'
                --  ELSE 'D.其他异常'
                --END AS '问题等级',
				 ProblemStatus,
                CASE WHEN ProblemStatus = '未处理' THEN '[RowColor:Y4Z]'
                     WHEN ProblemStatus IN ( '处理中', '临时解决', '已提报OA' ) THEN '[RowColor:YAZ]'
                     WHEN ProblemStatus IN ( '待跟进排查' ) THEN '[RowColor:Y8Z]'
                     ELSE '[RowColor:YEZ]'
                END AS ColorControlId
        FROM    ExceptionRecord
        WHERE   ExceptionRecordId = @I_PKId AND (
                                                  CreateUserId = @I_OrBitUserId OR @I_OrBitUserName IN ( '1001714',
                                                                                                        '2061399' )
                                                );
        RETURN 0;
    END;
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			--if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			--begin
			--	set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
			--	SELECT   COUNT(*) AS CountId
			--			FROM      dbo.ExceptionRecord INNER JOIN
			--			dbo.WorkflowStep ON dbo.ExceptionRecord.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.ExceptionRecord.WorkflowStepId =@I_Parameter 
			--	return 0
			--end
			
			--if ltrim(@I_Parameter)<>''
			--begin
			--	SELECT  * 
			--			FROM         dbo.ExceptionRecord INNER JOIN
			--			  dbo.WorkflowStep ON dbo.ExceptionRecord.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			  dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.ExceptionRecord.WorkflowStepId =@I_Parameter			
			--	return 0
			--end 
			
			--向前台返回所有的数据时执行
    SELECT  ExceptionRecordId, CONVERT(VARCHAR(20), a.CreateDate, 120) AS '创建时间', WorkShop AS '事业部', BusiModule,a.ProblemType,a.PlugId AS 插件名,
   --         CASE ProblemLevel
   --           WHEN 'A' THEN 'A.生产业务中断'
   --           WHEN 'B' THEN 'B.系统对接异常'
   --           WHEN 'C' THEN 'C.点收入库异常'
   --           ELSE 'D.其他异常'
   --         END AS '问题等级', 
			--b.PersonName AS '申请人', 
			ProblemStatus,
            CASE WHEN ProblemStatus = '未处理' THEN '[RowColor:Y4Z]'
                 WHEN ProblemStatus IN ( '处理中', '临时解决', '已提报OA' ) THEN '[RowColor:YAZ]'
                 WHEN ProblemStatus IN ( '待跟进排查' ) THEN '[RowColor:Y8Z]'
                 ELSE '[RowColor:YEZ]'
            END AS ColorControlId
    FROM    ExceptionRecord a
    LEFT JOIN dbo.PersonInfo b ON b.PersonNumber = a.ApplyUser
    WHERE   a.CreateUserId = @I_OrBitUserId OR @I_OrBitUserName IN ( '1001714', '2061399', '1001942' )
    ORDER BY a.CreateDate DESC;
    RETURN 0;
END;




