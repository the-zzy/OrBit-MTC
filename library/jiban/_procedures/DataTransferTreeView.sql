-- =============================================
-- Author:		<Wang RT>
-- Create date: <2024-09-13>
-- Description:	<获取_SampleProject导航树>
-- Rev: 10.00
-- =============================================
CREATE PROCEDURE [dbo].[DataTransferTreeView]
    @I_PlugInCommand VARCHAR(5) = '' ,			--插件命令
    @I_OrBitUserId CHAR(12) = '' ,				--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,		--用户名
    @I_ResourceId CHAR(12) = '' ,			--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,		--资源名
    @I_FiltCondition NVARCHAR(MAX) = '' ,	--过滤条件表达式
    @I_PKId CHAR(12) = '' ,					--主键
    @I_ParentPKId CHAR(12) = '' ,				--用于过滤的上级主键
    @I_Parameter NVARCHAR(100) = ''			--插件参数
--以上变量为服务固定参数，必须在每一个TreeView过程中进行定义。>
AS
BEGIN

    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    IF @I_PKId <> ''
    BEGIN
		
        SELECT  MESDataTransferId, DataTransferId, DataTransferSetUpId, TransferTypeId AS '任务类型', SourceUseCode,
                SynchronizationUseCode, TaskName, SqlWhere, LastSynchronizationTime, MaxUdate, MaxUtime, DownEndInterval,
                TransferInterval, IsTransferType, MasterSlave, Sort, IsCancel, Remarks, CreateDate, ModifyDate,
                SoureData, TaskId
        FROM    [172.16.9.166].MDB.DataSync.DataTransfer
        WHERE   MESDataTransferId = @I_PKId;

        RETURN 0;
    END;

    SELECT  MESDataTransferId, DataTransferId, DataTransferSetUpId, TransferTypeId AS '任务类型', SourceUseCode,
            SynchronizationUseCode, TaskName, SqlWhere, LastSynchronizationTime, MaxUdate, MaxUtime, DownEndInterval,
            TransferInterval, IsTransferType, MasterSlave, Sort, IsCancel, Remarks, CreateDate, ModifyDate, SoureData,
            TaskId
    FROM    [172.16.9.166].MDB.DataSync.DataTransfer;
	
    RETURN 0;

END;






