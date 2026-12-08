DECLARE @MergeId CHAR(12) = 'SRMG000000SN';
DECLARE @MergeSN NVARCHAR(50) = N'RDTC010000131854';
DECLARE @Password NVARCHAR(50);
DECLARE @RC INT;
DECLARE @Message NVARCHAR(MAX);
DECLARE @Expected TABLE (ItemId CHAR(12), LotSN NVARCHAR(50), LotQty DECIMAL(18,4));

SELECT @Password = LTRIM(RTRIM(ParameterValue))
FROM dbo.SysParameter
WHERE ParameterName = N'SMTReelMergeReprintPwd';

INSERT INTO @Expected
SELECT SMTReelMergeItemId, LotSN, LotQty
FROM dbo.SMTReelMergeItem
WHERE SMTReelMergeId = @MergeId;

IF (SELECT COUNT(*) FROM @Expected) <> 2 OR ISNULL(@Password, N'') = N''
    THROW 51000, 'Undo fixture missing or changed', 1;

EXEC @RC = dbo.Txn_SMTReelMergeReprintTxn
    @I_Sender='Undo', @MergeSN=@MergeSN, @Password=N'', @I_ReturnMessage=@Message OUTPUT;
IF @RC <> -1 OR EXISTS (SELECT 1 FROM dbo.SMTReelMergeUndoLog WHERE MergeSN=@MergeSN)
    THROW 51000, 'Wrong password should leave no undo log', 1;

EXEC @RC = dbo.Txn_SMTReelMergeReprintTxn
    @I_Sender='Undo', @MergeSN=@MergeSN, @Password=@Password, @I_ReturnMessage=@Message OUTPUT,
    @I_OrBitUserId='TESTUNDO0001', @I_OrBitUserName=N'Undo test', @Operator=N'TEST';
IF @RC <> 0
    THROW 51000, @Message, 1;

IF (SELECT COUNT(*) FROM dbo.SMTReelMergeUndoLog WHERE MergeSN=@MergeSN) <> 2
   OR EXISTS (
       SELECT ItemId, LotSN, LotQty FROM @Expected
       EXCEPT
       SELECT SMTReelMergeItemId, LotSN, LotQty FROM dbo.SMTReelMergeUndoLog
       WHERE MergeSN=@MergeSN AND SMTReelMergeId=@MergeId
         AND UndoUserId='TESTUNDO0001' AND UndoUserName=N'Undo test' AND UndoOperator=N'TEST'
   )
   OR EXISTS (SELECT 1 FROM dbo.SMTReelMerge WHERE SMTReelMergeId=@MergeId)
   OR EXISTS (SELECT 1 FROM dbo.SMTReelMergeItem WHERE SMTReelMergeId=@MergeId)
   OR EXISTS (SELECT 1 FROM dbo.WW_RMInventory WHERE LotSN=@MergeSN)
   OR EXISTS (
       SELECT 1 FROM @Expected e WHERE NOT EXISTS (
           SELECT 1 FROM dbo.WW_RMInventory w WHERE w.LotSN=e.LotSN AND w.IsCancel=0 AND w.LotQty=e.LotQty
       )
   )
    THROW 51000, 'Undo log, deletion or stock restoration mismatch', 1;

EXEC @RC = dbo.Txn_SMTReelMergeReprintTxn
    @I_Sender='Undo', @MergeSN=@MergeSN, @Password=@Password, @I_ReturnMessage=@Message OUTPUT;
IF @RC <> -1 OR (SELECT COUNT(*) FROM dbo.SMTReelMergeUndoLog WHERE MergeSN=@MergeSN) <> 2
    THROW 51000, 'Repeated undo must not add audit rows', 1;
