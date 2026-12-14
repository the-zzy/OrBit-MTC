-- =============================================
-- Author:		<OrBit Team >
-- Create date: <2008.8.8>
-- Description:	保存_SampleProject，支持Insert以
-- 及Update以及规则检查
-- =============================================
CREATE PROCEDURE [dbo].[DataTransferSaveData]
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
    @MESDataTransferId CHAR(12) = '' ,
    @DataTransferId INT = 0 ,
    @TaskName NVARCHAR(100) = '' ,
    @SourceUseCode VARCHAR(6) = '' ,
    @SynchronizationUseCode VARCHAR(6) = '' ,
    @DataTransferSetUpId INT = 0 ,
    @TransferTypeId INT = 0 ,
    @SqlWhere VARCHAR(500) = '' ,
    @LastSynchronizationTime DATETIME = NULL ,
    @MaxUdate VARCHAR(8) = '' ,
    @MaxUtime VARCHAR(8) = '' ,
    @DownEndInterval INT = 0 ,
    @TransferInterval INT = 0 ,
    @IsTransferType INT = 0 ,
    @MasterSlave VARCHAR(5) = '' ,
    @Sort INT = 0 ,
    @IsCancel BIT = 0 ,
    @Remarks NVARCHAR(200) = '' ,
    @CreateDate DATETIME ,
    @ModifyDate DATETIME ,
    @SoureData VARCHAR(10) = '' ,
    @TaskId INT = 0 ,
    @IP NVARCHAR(50) = ''
AS
BEGIN

    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;




    IF NOT EXISTS ( SELECT  1
                    FROM    [172.16.9.166].MDB.DataSync.DataTransfer
                    WHERE   MESDataTransferId = @I_PKId )
    BEGIN
        IF ISNULL(@I_SourcePKId, '') = ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:不允许新建，请复制数据！';
            RETURN -1;
        END;

        INSERT  INTO [172.16.9.166].MDB.DataSync.DataTransfer ( DataTransferSetUpId, TransferTypeId, SourceUseCode,
                                                                SynchronizationUseCode, TaskName, SqlWhere,
                                                                LastSynchronizationTime, MaxUdate, MaxUtime,
                                                                DownEndInterval, TransferInterval, IsTransferType,
                                                                MasterSlave, Sort, IsCancel, Remarks, CreateDate,
                                                                ModifyDate, SoureData, TaskId, SDataTransferId,
                                                                MESDataTransferId )
                SELECT  DataTransferSetUpId, TransferTypeId, SourceUseCode, @SynchronizationUseCode, @TaskName,
                        @SqlWhere, GETDATE(), @MaxUdate, @MaxUtime, @DownEndInterval, @TransferInterval, IsTransferType,
                        @MasterSlave, Sort, @IsCancel, Remarks, GETDATE(), GETDATE(), SoureData, TaskId, SDataTransferId,
                        LEFT(NEWID(), 12)
                FROM    [172.16.9.166].MDB.DataSync.DataTransfer
                WHERE   MESDataTransferId = @I_SourcePKId;
    END;
    ELSE
    BEGIN
		--更新
        UPDATE  [172.16.9.166].MDB.DataSync.DataTransfer
        SET     TaskName = @TaskName, SqlWhere = @SqlWhere, IsCancel = @IsCancel, MasterSlave = @MasterSlave,
                MaxUdate = @MaxUdate, MaxUtime = @MaxUtime, SynchronizationUseCode = @SynchronizationUseCode,
                TransferInterval = @TransferInterval, DownEndInterval = @DownEndInterval
        WHERE   MESDataTransferId = @I_PKId;
    END;

    RETURN 0;
END;

