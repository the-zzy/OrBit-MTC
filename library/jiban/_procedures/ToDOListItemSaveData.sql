
-- =============================================
-- Author:		<1001714>
-- Create date: <08 23 2021 10:24PM>
-- Description:	为ToDOListItem创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ToDOListItemSaveData]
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
    @AssignDate DATETIME = '' ,
    @TaskStep NVARCHAR(100) = '' ,
    @TaskSequence VARCHAR(6) = '' ,
    @TaskDesc NVARCHAR(300) = '' ,
    @DeadDate DATETIME = '' ,
    @DevUser VARCHAR(10) = '' ,
    @DevUserName VARCHAR(10) = '' ,
    --@CreateUserId CHAR(12) = '' ,
    --@CreateDate DATETIME = '',


	@ProcName VARCHAR(50) = '' ,
    @TableName VARCHAR(30) = '' ,
    @WorkDesc NVARCHAR(200) = '' ,
    @AMPM VARCHAR(4) = '' ,
    --@DevUser VARCHAR(10) = '' ,
    @PluginName NVARCHAR(50) = '' ,
    @DailyWorkReview NVARCHAR(200) = '' ,
    @WorkDate DATETIME = '' ,
    @DataBaseName NVARCHAR(10) = '' ,
    @KillTime NUMERIC(18,1)=0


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
	DECLARE @ToDoListItemLotId CHAR(12);

    SET @I_ReturnMessage = '';
    SET @I_IsNewRow = 0;
    SET @I_ExceptionFieldName = '';
    SET @ModifyObject = 'ToDOListItem';   --这里必须要是当前操作的表名
    SET @ModifyType = '';
	SET @ToDoListItemLotId='';
	
	--没有申请到主键就退出
    IF LTRIM(@I_PKId) = ''
    BEGIN
        SET @I_ReturnMessage = 'No PKId applied';
        RETURN -1;
    END;

	--各种规则检查段开始
	--判断是否有命名冲突
	-- if exists(select XXXXId from XXXX 
	--	where XXXXName=@XXXXName and XXXId  != @I_PKId)		
	--	begin
	--		set @I_ReturnMessage='NamingConflicts'
	--		set @I_ExceptionFieldName='XXXName'
	--		return -1
	--	end

    IF NOT EXISTS ( SELECT  ToDOListItemId
                    FROM    ToDOListItem
                    WHERE   ToDOListItemId = @I_PKId )
    BEGIN
		
        IF NOT EXISTS ( SELECT  *
                        FROM    dbo.ToDOListItem
                        WHERE   ToDOListId = @I_ParentPKId )
            SET @TaskSequence = '00010';
        ELSE
        BEGIN 
            DECLARE @WBSSeq VARCHAR(10);
            SELECT  @WBSSeq = MAX(TaskSequence)
            FROM    dbo.ToDOListItem
            WHERE   ToDOListId = @I_ParentPKId;

            SELECT  @TaskSequence = RIGHT('000000' + CAST(CAST(@WBSSeq AS INT) + 10 AS VARCHAR(10)), 5);
        END; 

        INSERT  INTO ToDOListItem ( ToDOListItemId, ToDOListId, TaskSequence, TaskStep, TaskDesc, AssignDate, DevUser,
                                    CreateUserId, CreateDate )
        VALUES  ( @I_PKId, @I_ParentPKId, @TaskSequence, @TaskStep, @TaskDesc, @AssignDate, @DevUser, @I_OrBitUserId,
                  GETDATE() );

			EXEC SysGetObjectPKId
            '' ,
            'ToDoList' ,
            @ToDoListItemLotId OUTPUT;
	    INSERT INTO dbo.ToDOListItemLot
	    (
	        ToDOListItemLotId,
	        ToDOListItemId,
	        WorkDate,
	        AMPM,
	        KillTime,
	        DevUser,
	        DataBaseName,
	        TableName,
	        PluginName,
	        ProcName,
	        WorkDesc,
	        DailyWorkReview,
	        CreateUserId,
	        CreateDate
	    )
	    VALUES
	    (   @ToDoListItemLotId,        -- ToDOListItemLotId - char(12)
	        @I_PKId,        -- ToDOListItemId - char(12)
	        GETDATE(), -- WorkDate - datetime
	        @AMPM,        -- AMPM - varchar(4)
	        @KillTime,      -- KillTime - numeric(18, 1)
	        @DevUser,        -- DevUser - varchar(10)
	        @DataBaseName,       -- DataBaseName - nvarchar(10)
	        @TableName,        -- TableName - varchar(30)
	        @PluginName,        -- PluginName - varchar(20)
	        @ProcName,        -- ProcName - varchar(50)
	        @WorkDesc,       -- WorkDesc - nvarchar(200)
	        @DailyWorkReview,       -- DailyWorkReview - nvarchar(200)
	        @I_OrBitUserId,        -- CreateUserId - char(12)
	        GETDATE()  -- CreateDate - datetime
	        )

  --      IF @I_ParentPKId = 'TDOL0000018Y'
  --      BEGIN
  --          DECLARE @TempPKId TABLE
  --              (
  --                SeqId INT ,
  --                ToDOListItemLotId CHAR(12)
  --              );
  --          INSERT  INTO @TempPKId ( SeqId, ToDOListItemLotId )
  --                  EXEC dbo.SysGetBatchObjectPKId
  --                      @ObjectId = '' ,
  --                      @ObjectName = N'ToDOListItemLot' ,
  --                      @RowCount = 8;
  --    --INSERT  INTO dbo.ToDOListItemLot
  --    --(ToDOListItemLotId,ToDOListItemId,WorkDate,AMPM,DevUser,CreateUserId,CreateDate,WorkTask,WorkType,WorkSchedule,ElapsedTime)  
  ----      VALUES  ('',  @I_PKId,  GETDATE(),  'PM',  '1001714',  @I_OrBitUserId,  GETDATE(),  @WBSDesc,'工作会议',100,@PlanWorkTime  )
  
  --          SELECT  '111122223333' AS ToDOListItemLotId, @I_PKId AS ItemId, GETDATE() AS WkDate, 'PM' AS AMPM,
  --                  UserCodeName, @I_OrBitUserId AS CrUser, GETDATE() AS CrDate, @TaskDesc AS TaskDesc, '工作会议' AS WkType,
  --                  100 AS WkSch, @PlanWorkTime AS PlanWorkTime, ROW_NUMBER() OVER ( ORDER BY a.CreateDate DESC ) AS ID
  --          INTO    #TempItemLot
  --          FROM    dbo.UserCode a --LEFT JOIN @TempPKId b ON b.SeqId=ROW_NUMBER() OVER(ORDER BY a.CreateDate DESC)
  --          WHERE   ParentUserCodeId = 'URC1000002G1';
  --          UPDATE  a
  --          SET     a.ToDOListItemLotId = b.ToDOListItemLotId
  --          FROM    #TempItemLot a
  --          LEFT JOIN @TempPKId b ON b.SeqId = a.ID;

  --          INSERT  INTO dbo.ToDOListItemLot ( ToDOListItemLotId, ToDOListItemId, WorkDate, AMPM, DevUser, CreateUserId,
  --                                             CreateDate, WorkTask, WorkType, WorkSchedule, ElapsedTime )
  --                  SELECT  a.ToDOListItemLotId, a.ItemId, a.WkDate, a.AMPM, a.UserCodeName, a.CrUser, a.CrDate,
  --                          a.WBSDesc, a.WkType, a.WkSch, a.PlanWorkTime
  --                  FROM    #TempItemLot a;
  --      END;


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

        UPDATE  ToDOListItem
        SET     TaskStep = @TaskStep, TaskDesc = @TaskDesc, DevUser = @DevUser, DeadDate = @DeadDate,
                AssignDate = @AssignDate
        WHERE   ToDOListItemId = @I_PKId;
		UPDATE dbo.ToDOListItemLot
		SET AMPM=@AMPM,        -- AMPM - varchar(4)
	        KillTime=@KillTime,      -- KillTime - numeric(18, 1)
	        DevUser=@DevUser,        -- DevUser - varchar(10)
	        DataBaseName=@DataBaseName,       -- DataBaseName - nvarchar(10)
	        TableName=@TableName,        -- TableName - varchar(30)
	        PluginName=@PluginName,        -- PluginName - varchar(20)
	        ProcName=@ProcName,        -- ProcName - varchar(50)
	        WorkDesc=@WorkDesc,       -- WorkDesc - nvarchar(200)
	        DailyWorkReview=@DailyWorkReview      -- DailyWorkReview - nvarchar(200)
		WHERE ToDOListItemId=@I_PKId AND CreateDate=(SELECT MAX(CreateDate) FROM dbo.ToDOListItemLot WHERE ToDoListItemId=@I_PKId)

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

