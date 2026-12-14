
-- =============================================
-- Author:		<1001714>
-- Create date: <10 25 2023 12:07PM>
-- Description:	为ExceptionRecord创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ExceptionRecordSaveData]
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
    @WorkShop NVARCHAR(20) = '' ,
    @BusiModule NVARCHAR(20) = '' ,
    @PlugId CHAR(12) = '' ,
    @RefSystem NVARCHAR(20) = '' ,
    @ProblemType NVARCHAR(20) = '' ,
    @ProblemLevel NVARCHAR(20) = '' ,
    @ProblemStatus NVARCHAR(20) = '' ,
    @ProblemPoint NVARCHAR(50) = '' ,
    @ProblemDesc NVARCHAR(500) = '' ,
    @ProblemPicture NVARCHAR(MAX) = '' ,
    @ApplyUser NVARCHAR(20) = '' ,
    @PlanFinishDate DATETIME = NULL ,
    @DoUser NVARCHAR(20) = '' ,
    @DoDate DATETIME = NULL ,
    @DoLog NVARCHAR(500) = '' ,
    @InterfaceName NVARCHAR(50) = '' ,
    @ReasonAdvise NVARCHAR(500) = '' ,
    @TempAction NVARCHAR(500) = '' ,
    @FinalAction NVARCHAR(MAX) = '' ,
    @CreateUserId CHAR(12) = '' ,
    @ModifyUserId CHAR(12) = '' ,
    @ProblemCount INT = 1 ,
    @ModifyDate DATETIME = NULL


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
    DECLARE @oldProblemStatus NVARCHAR(50)= '';

    SET @I_ReturnMessage = '';
    SET @I_IsNewRow = 0;
    SET @I_ExceptionFieldName = '';
    SET @ModifyObject = 'ExceptionRecord';   --这里必须要是当前操作的表名
    SET @ModifyType = '';
	
	--没有申请到主键就退出
    IF LTRIM(@I_PKId) = ''
    BEGIN
        SET @I_ReturnMessage = 'No PKId applied';
        RETURN -1;
    END;

    IF @WorkShop = ''
        SET @WorkShop = '基板';
    IF @BusiModule = ''
        SET @BusiModule = '其他模块';
    IF @PlugId = ''
        SET @PlugId = '无';
    IF @RefSystem = ''
        SET @RefSystem = 'MES';
    IF @ProblemType = ''
        SET @ProblemType = '其他类型';
    IF @ProblemLevel = ''
        SET @ProblemLevel = 'D';
    IF @ProblemStatus = ''
        SET @ProblemStatus = 0;
    IF @ProblemCount = ''
        SET @ProblemCount = 1;
    IF @ProblemPoint = ''
        SET @ProblemPoint = @ProblemDesc;
    IF @ApplyUser = ''
        SET @ApplyUser = '2061399';
    
    IF NOT EXISTS ( SELECT  1
                    FROM    dbo.PersonInfo
                    WHERE   PersonNumber = @ApplyUser )
    BEGIN
        SET @I_ReturnMessage = '发起人工号无效，请检查' + @ApplyUser;
        RETURN -1;
    
    END;

    DECLARE @name NVARCHAR(20)= '';
    SELECT  @name = PersonName
    FROM    dbo.PersonInfo
    WHERE   PersonNumber = @ApplyUser;
    

	--各种规则检查段开始
	--判断是否有命名冲突
	-- if exists(select XXXXId from XXXX 
	--	where XXXXName=@XXXXName and XXXId  != @I_PKId)		
	--	begin
	--		set @I_ReturnMessage='NamingConflicts'
	--		set @I_ExceptionFieldName='XXXName'
	--		return -1
	--	end

    IF NOT EXISTS ( SELECT  ExceptionRecordId
                    FROM    ExceptionRecord
                    WHERE   ExceptionRecordId = @I_PKId )
    BEGIN
        INSERT  INTO ExceptionRecord ( ExceptionRecordId, WorkShop, BusiModule, PlugId, RefSystem, ProblemType,
                                       ProblemLevel, ProblemStatus, ProblemCount, ProblemPoint, ProblemDesc,
                                       ProblemPicture, ApplyUser, PlanFinishDate, DoUser, DoDate, DoLog, InterfaceName,
                                       ReasonAdvise, TempAction, FinalAction, CreateUserId, ModifyUserId, ModifyDate,
                                       CreateDate )
        VALUES  ( @I_PKId, @WorkShop, @BusiModule, @PlugId, @RefSystem, @ProblemType, @ProblemLevel, '未处理',
                  @ProblemCount, @ProblemPoint, @ProblemDesc, @ProblemPicture, @ApplyUser, @PlanFinishDate, @DoUser,
                  @DoDate, @DoLog, @InterfaceName, @ReasonAdvise, @TempAction, @FinalAction, @I_OrBitUserId,
                  @ModifyUserId, @ModifyDate, GETDATE() );

        SET @I_IsNewRow = 1;		
        SET @ModifyType = 'Insert';
			--获取刚刚插入的记录
        EXEC SysGetTableFieldsCombine
            @ModifyObject ,
            @I_PKId ,
            @FieldsChanged OUTPUT;


            
        DECLARE @msg NVARCHAR(200) = '你好!' + @WorkShop + '系统[' + RTRIM(@PlugId) + ']新增1条[' + RTRIM(@BusiModule) + ']运维异常记录，请及时处理!发起人[' + @ApplyUser + '//' + @name + ']';
        DECLARE @userlist NVARCHAR(100) = '2061399|' + @ApplyUser;-- nvarchar(100)	

			----推送OA--------------
        EXEC dbo.SendMsgToOADoMethod
            @I_ReturnMessage = '' , -- nvarchar(max)
            @SendMsg = @msg ,
            @UserName = @userlist;


    END;
    ELSE
    BEGIN
			--获更新前的记录
        EXEC SysGetTableFieldsCombine
            @ModifyObject ,
            @I_PKId ,
            @FieldsValueOld OUTPUT;
        IF EXISTS ( SELECT  1
                    FROM    dbo.ExceptionRecord
                    WHERE   ExceptionRecordId = @I_PKId AND isOA = 1 ) AND @ProblemStatus <> '已提报OA'
        BEGIN
            SET @I_ReturnMessage = '已提报OA需求，禁止修改问题状态！';
            RETURN -1;
        END;
            

        SELECT  @oldProblemStatus = ProblemStatus
        FROM    dbo.ExceptionRecord
        WHERE   ExceptionRecordId = @I_PKId;

        UPDATE  ExceptionRecord
        SET     WorkShop = @WorkShop, ProblemCount = @ProblemCount, BusiModule = @BusiModule, PlugId = @PlugId,
                RefSystem = @RefSystem, ProblemType = @ProblemType, ProblemLevel = @ProblemLevel,
                ProblemStatus = @ProblemStatus, ProblemPoint = @ProblemPoint, ProblemDesc = @ProblemDesc,
                ProblemPicture = @ProblemPicture, ApplyUser = @ApplyUser, PlanFinishDate = @PlanFinishDate,
                DoUser = @DoUser, DoDate = @DoDate, DoLog = @DoLog, InterfaceName = @InterfaceName,
                ReasonAdvise = @ReasonAdvise, TempAction = @TempAction, FinalAction = @FinalAction,
                CreateUserId = @CreateUserId, ModifyUserId = @I_OrBitUserId, ModifyDate = GETDATE()
        WHERE   ExceptionRecordId = @I_PKId;

		IF @ReasonAdvise <> '' OR @TempAction <>'' OR @FinalAction <> ''
		BEGIN 
			UPDATE dbo.ExceptionRecord SET DoDate = GETDATE(),DoUser='2061399',ProblemStatus='已处理' WHERE ExceptionRecordId=@I_PKId

		END
        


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

        DECLARE @tmsg NVARCHAR(200) = '你好!' + @WorkShop + '系统[' + RTRIM(@PlugId) + ']业务模块[' + RTRIM(@BusiModule) + ']异常进度已更新为[' + @ProblemStatus + ']，请及时查看!发起人[' + @ApplyUser + '//' + @name + ']';
			
        DECLARE @tuserlist NVARCHAR(100) = '2061399|' + @ApplyUser;-- nvarchar(100)	
        IF EXISTS ( SELECT  1
                    FROM    dbo.PersonInfo
                    WHERE   PersonNumber = @DoUser )
        BEGIN
            SET @tuserlist = '2061399|' + @ApplyUser + '|' + @DoUser;

        END;
            

        IF @ProblemStatus <> @oldProblemStatus
        BEGIN
			----推送OA--------------
            EXEC dbo.SendMsgToOADoMethod
                @I_ReturnMessage = '' , -- nvarchar(max)
                @SendMsg = @tmsg ,
                @UserName = @tuserlist;
        END;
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



