-- =============================================
-- Author:<OrBit Team>
-- Create date: <2008.8.8>
-- Description: <获取_SampleProject的主视图>
-- =============================================
CREATE PROCEDURE [dbo].[DataTransferMainView] @I_PKId CHAR(12) = '' --主键>>
AS
BEGIN

    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    SELECT  MESDataTransferId, DataTransferId, TaskName, SourceUseCode, SynchronizationUseCode, DataTransferSetUpId,
            TransferTypeId, SqlWhere, LastSynchronizationTime, MaxUdate, MaxUtime, DownEndInterval, TransferInterval,
            IsTransferType, MasterSlave, Sort, IsCancel, Remarks, CreateDate, ModifyDate, SoureData, TaskId
    FROM    [172.16.9.166].MDB.DataSync.DataTransfer
    WHERE   MESDataTransferId = @I_PKId;
  
    RETURN 0;

END;


