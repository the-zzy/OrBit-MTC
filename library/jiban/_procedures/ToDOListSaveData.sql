
-- =============================================
-- Author:		<yf1002>
-- Create date: <06 15 2020  2:11PM>
-- Description:	为ToDOList创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ToDOListSaveData]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_IsNewRow BIT = 0 OUTPUT ,				--向客户端报告是否是新行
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
    @I_Parameter NVARCHAR(100) = '' ,		--插件参数
--以上变量为服务固定接口参数，必须在每一个Save过程中实现。

--以下参与必须与该元对象数据在MetadataField表中提供的字段一一对应。

--警告:	以下变量请一定要赋以默认值，否则前台程序会报错
--提示：元数据在MetadataField表中提供的所有字段必须全部包含在Save过程中
--      否则会导致因在更新时为参数不找到出前台程序报错。>
--提示：以下是用户变量定义段，如有用户变量定义段，请将上面@I_Parameter nvarchar(100)=''后面加上,号！
    @ToUseSys VARCHAR(10) = '' ,
    @TaskType NVARCHAR(10) = '' ,
    @ApplyUser VARCHAR(10) = '' ,
    @ApplyUserName NVARCHAR(10) = '' ,
    @ProjectMgr NVARCHAR(10) = '' ,
    @OAProjectMgr NVARCHAR(10) = '' ,
    @ProjectMgrName NVARCHAR(10) = '' ,
    @TaskDesc NVARCHAR(200) = '' ,
    @IsFinished INT = 0 ,
    @TaskDays INT = 0 ,
    @TaskNum NVARCHAR(20) = '' ,
    @TaskName NVARCHAR(50) = '' ,
    @ScheduleFile NVARCHAR(50) = '' ,
    @TaskStatus NVARCHAR(30) = '' ,
    @TaskDate DATETIME = '' ,
    @TaskDeadDate DATETIME = '' ,
    @IsNextWeekToDo BIT = 0 , -- 是否下周的目标
    @JSONMessage NVARCHAR(MAX) = '' 

--用户变量结束
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行SaveData,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解SaveData过程如何编写，请参考我们提供的示例_SampleProjectSaveData

    DECLARE @ModifyObject NVARCHAR(50);
    DECLARE @ModifyType NVARCHAR(20);
    DECLARE @return_value INT;
    DECLARE @S_ReturnMessage NVARCHAR(100);

    DECLARE @FieldsValueOld NVARCHAR(MAX);
    DECLARE @FieldsValueNew NVARCHAR(MAX);
    DECLARE @FieldsChanged NVARCHAR(MAX);
    DECLARE @CurrYear VARCHAR(10)= '';
    DECLARE @CurrMonth VARCHAR(10)= '';
    DECLARE @CurrDay VARCHAR(10)= '';
    DECLARE @NewSNPre VARCHAR(10)= '';
    DECLARE @SNCounter BIGINT= 0; 
    DECLARE @NewDocSN VARCHAR(20)= '';

    SET @I_ReturnMessage = '';
    SET @I_IsNewRow = 0;
    SET @I_ExceptionFieldName = '';
    SET @ModifyObject = 'ToDOList';   --这里必须要是当前操作的表名
    SET @ModifyType = '';
	
	--没有申请到主键就退出
    IF LTRIM(@I_PKId) = ''
    BEGIN
        SET @I_ReturnMessage = 'No PKId applied';
        RETURN -1;
    END;


    IF NOT EXISTS ( SELECT  *
                    FROM    dbo.PersonInfo
                    WHERE   PersonName = ISNULL(@ApplyUserName, '') AND IsActivity = 1 )
    BEGIN 
        SET @I_ReturnMessage = '申请人在系统中不存在！';
        RETURN -1;
    END;
    ELSE
        SELECT  @ApplyUser = PersonNumber
        FROM    dbo.PersonInfo
        WHERE   PersonName = ISNULL(@ApplyUserName, '') AND IsActivity = 1;
	
	--各种规则检查段开始
    IF ISNULL(@TaskNum, '') = '' OR CHARINDEX('复制', ISNULL(@TaskNum, '')) > 1
    BEGIN 
        SELECT  @CurrDay = CONVERT(VARCHAR(10), GETDATE(), 120), @CurrYear = LEFT(@CurrDay, 4),
                @CurrMonth = SUBSTRING(@CurrDay, 6, 2), @NewSNPre = 'TDOL';

        EXEC dbo.TxnBase_GetSNCounter_New
            @SNCounterName = N'待办清单' ,
            @CounterType = @NewSNPre ,
            @OwnerId = @NewSNPre ,
            @Year = @CurrYear ,
            @Month = @CurrMonth ,
            @Week = '' ,
            @Day = '' ,
            @SNCounter = @SNCounter OUTPUT;

        SELECT  @NewDocSN = @NewSNPre + @CurrYear + @CurrMonth + RIGHT('000000' + CAST(@SNCounter AS VARCHAR(50)), 6);
        SET @TaskNum = @NewDocSN;

    END; 

    IF NOT EXISTS ( SELECT  ToDOListId
                    FROM    ToDOList
                    WHERE   ToDOListId = @I_PKId )
    BEGIN
        INSERT  INTO ToDOList ( ToUseSys, OAProjectMgr, ProjectMgr, TaskType, ApplyUser, TaskDesc, CreateUserId,
                                ToDOListId, TaskDays, TaskNum, TaskName, TaskDate, TaskDeadDate, ScheduleFile,
                                TaskStatus, IsNextWeekToDo, IsFinished, CreateDate )
        VALUES  ( @ToUseSys, @OAProjectMgr, @ProjectMgr, @TaskType, @ApplyUser, @TaskDesc, @I_OrBitUserId, @I_PKId, 0,
                  @TaskNum, @TaskName, GETDATE(), @TaskDeadDate, @ScheduleFile, @TaskStatus, @IsNextWeekToDo,
                  @IsFinished, GETDATE() );

        SET @I_IsNewRow = 1;		
        SET @ModifyType = 'Insert';
			--获取刚刚插入的记录
        EXEC SysGetTableFieldsCombine
            @ModifyObject ,
            @I_PKId ,
            @FieldsChanged OUTPUT;

    END;
    ELSE
    BEGIN
			--获更新前的记录
        EXEC SysGetTableFieldsCombine
            @ModifyObject ,
            @I_PKId ,
            @FieldsValueOld OUTPUT;

        UPDATE  ToDOList
        SET     ToUseSys = @ToUseSys, ProjectMgr = @ProjectMgr, TaskType = @TaskType, ApplyUser = @ApplyUser,
                TaskDesc = @TaskDesc, TaskDays = @TaskDays, TaskName = @TaskName, ScheduleFile = @ScheduleFile,
                IsNextWeekToDo = @IsNextWeekToDo, TaskStatus = @TaskStatus, IsFinished = @IsFinished,
                TaskDeadDate = @TaskDeadDate, TaskDate = @TaskDate, ModifyDate = GETDATE()
        WHERE   ToDOListId = @I_PKId;

        SET @ModifyType = 'Update';
			--获更新后的记录,并进行比较
        EXEC SysGetTableFieldsCombine
            @ModifyObject ,
            @I_PKId ,
            @FieldsValueNew OUTPUT;
        EXEC SysGetTableFieldsCompare
            @FieldsValueOld ,
            @FieldsValueNew ,
            @FieldsChanged OUTPUT;
    END;

    	--最后将所做的修改入修改历史中
    IF @FieldsChanged <> ''
        EXEC [dbo].[SysWriteInModifyHistory]
            @ObjectName = @ModifyObject ,
            @TablePKId = @I_PKId ,
            @ModifyType = @ModifyType ,
            @UserName = @I_OrBitUserName ,
            @ModifyHistory = @FieldsChanged;

    RETURN 0;

END;






