
-- =============================================
-- Author:		<1001942>
-- Create date: <04  1 2022  4:46PM>
-- Description:	为dbo.MaintenancePlan创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MaintenancePlanSaveData]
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
    @MaintenancePlanName NVARCHAR(50) = '' ,
    @MaintenancePlanNO VARCHAR(4) = '' ,
    @MaintenancePlanDescription NVARCHAR(200) = '' ,
    @PlanType NVARCHAR(20) = '' ,
    @IsEnable BIT = 0 ,
    @OneTimeTimes DATETIME = NULL ,
    @StartDate DATE = NULL ,
    @EndDate DATE = NULL ,
    @RoleDesc VARCHAR(12) = '' ,
    @UseDataBase VARCHAR(50) = '' ,
    @O_SQL_SQLString VARCHAR(MAX) = '' ,
    @ExecutionInterval INT = 0 ,
    @IntervalType NVARCHAR(2) = '' ,
    @StartTime VARCHAR(8) = '' ,
    @EndTime VARCHAR(8) = '' ,
    @DaysOneTimeTimes VARCHAR(8) = '' ,
    @LastExecTime DATETIME = NULL ,
	@LastExecResult BIT = 0,
    @ExecSystem NVARCHAR(10) = '' ,
    @ExceptionSendPersonnel VARCHAR(200) = ''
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

    SET @I_ReturnMessage = '';
    SET @I_IsNewRow = 0;
    SET @I_ExceptionFieldName = '';
    SET @ModifyObject = 'dbo.MaintenancePlan';   --这里必须要是当前操作的表名
    SET @ModifyType = '';
	
	--没有申请到主键就退出
    IF LTRIM(@I_PKId) = ''
    BEGIN
        SET @I_ReturnMessage = 'No PKId applied';
        RETURN -1;
    END;

    IF @PlanType = '一次执行'
    BEGIN
        IF ISNULL(@OneTimeTimes, '') = ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:一次执行时间不能为空！';
            RETURN - 1;
        END;

        IF @OneTimeTimes < GETDATE()
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:一次执行时间不能早于当前时间！';
            RETURN - 1;
        END;

        SELECT  @StartDate = NULL, @EndDate = NULL, @ExecutionInterval = 0, @IntervalType = '', @StartTime = '',
                @EndTime = '', @DaysOneTimeTimes = '';
    END;
    ELSE
        IF @PlanType = '重复执行'
        BEGIN
		
            IF ISNULL(@StartDate, '') = ''
            BEGIN
                SET @I_ReturnMessage = 'ServerMessage:开始时间不能为空！';
                RETURN -1;
            END;

            IF ISNULL(@DaysOneTimeTimes, '') = ''
            BEGIN
                IF ISNULL(@ExecutionInterval, 0) = 0
                BEGIN
                    SET @I_ReturnMessage = 'ServerMessage:执行间隔不能为0！';
                    RETURN -1;
                END;

                IF ISNULL(@IntervalType, '') = ''
                BEGIN
                    SET @I_ReturnMessage = 'ServerMessage:间隔类型不能为空！';
                    RETURN -1;
                END;

                IF ISNULL(@StartTime, '') = ''
                BEGIN
                    SET @I_ReturnMessage = 'ServerMessage:开始时间不能为空！';
                    RETURN -1;
                END;

                IF ISNULL(@EndTime, '') = ''
                BEGIN
                    SET @I_ReturnMessage = 'ServerMessage:结束时间不能为空！';
                    RETURN -1;
                END;

                SELECT  @OneTimeTimes = NULL, @DaysOneTimeTimes = '';
            END;
            ELSE
                SELECT  @ExecutionInterval = 0, @IntervalType = '', @StartTime = '', @EndTime = '';

        END;

    IF NOT EXISTS ( SELECT  MaintenancePlanId
                    FROM    dbo.MaintenancePlan
                    WHERE   MaintenancePlanId = @I_PKId )
    BEGIN
		
        SELECT  @MaintenancePlanNO = RIGHT('000' + CAST(MAX(MaintenancePlanNO) + 1 AS VARCHAR(4)), 4)
        FROM    dbo.MaintenancePlan;

        IF ISNULL(@MaintenancePlanNO, '') = ''
            SET @MaintenancePlanNO = '0001';

        INSERT  INTO dbo.MaintenancePlan ( MaintenancePlanId, MaintenancePlanName, MaintenancePlanNO,
                                           MaintenancePlanDescription, UseDatabase, PlanType, RoleDesc, ExecSystem,
                                           IsEnable, StartDate, EndDate, OneTimeTimes, ExceptionSendPersonnel,
                                           ExecutionInterval, IntervalType, StartTime, EndTime, DaysOneTimeTimes,
                                           SQLString, CreateUserId, LastExecTime, LastExecResult )
        VALUES  ( @I_PKId, @MaintenancePlanName, @MaintenancePlanNO, @MaintenancePlanDescription, @UseDataBase,
                  @PlanType, @RoleDesc, @ExecSystem, @IsEnable, @StartDate, @EndDate, @OneTimeTimes,
                  @ExceptionSendPersonnel, @ExecutionInterval, @IntervalType, @StartTime, @EndTime, @DaysOneTimeTimes,
                  @O_SQL_SQLString, @I_OrBitUserId, GETDATE(), 1 );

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

        UPDATE  dbo.MaintenancePlan
        SET     MaintenancePlanName = @MaintenancePlanName, MaintenancePlanNO = @MaintenancePlanNO,
                MaintenancePlanDescription = @MaintenancePlanDescription, UseDatabase = @UseDataBase,
                PlanType = @PlanType, RoleDesc = @RoleDesc, ExecSystem = @ExecSystem, IsEnable = @IsEnable,
                StartDate = @StartDate, EndDate = @EndDate, OneTimeTimes = @OneTimeTimes,
                ExceptionSendPersonnel = @ExceptionSendPersonnel, ExecutionInterval = @ExecutionInterval,
                IntervalType = @IntervalType, StartTime = @StartTime, EndTime = @EndTime,
                DaysOneTimeTimes = @DaysOneTimeTimes, SQLString = @O_SQL_SQLString, ModifyUserId = @I_OrBitUserId,
                ModifyDate = GETDATE()
        WHERE   MaintenancePlanId = @I_PKId;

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














