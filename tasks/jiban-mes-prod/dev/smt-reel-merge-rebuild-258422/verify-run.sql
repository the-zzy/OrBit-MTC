IF OBJECT_ID(N'dbo.SMTReelMergeUndoLog', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.SMTReelMergeUndoLog (
        SMTReelMergeItemId CHAR(12) NOT NULL,
        SMTReelMergeId CHAR(12) NOT NULL,
        MergeSN NVARCHAR(50) NOT NULL,
        LotSN NVARCHAR(50) NOT NULL,
        LotQty DECIMAL(18,4) NOT NULL,
        UndoDate DATETIME NOT NULL,
        UndoUserId CHAR(12) NOT NULL,
        UndoUserName NVARCHAR(100) NOT NULL,
        UndoOperator NVARCHAR(20) NOT NULL,
        CONSTRAINT PK_SMTReelMergeUndoLog PRIMARY KEY (SMTReelMergeItemId)
    );

    CREATE INDEX IX_SMTReelMergeUndoLog_MergeSN
        ON dbo.SMTReelMergeUndoLog (MergeSN, UndoDate);
END;

IF DB_NAME() <> N'JIBAN' THROW 51000, 'This verification is only for JIBAN test', 1;
IF OBJECT_ID(N'dbo.SMTReelMerge_PK', N'SO') IS NOT NULL DROP SEQUENCE dbo.SMTReelMerge_PK;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET LOCK_TIMEOUT 5000;
IF @@TRANCOUNT = 0 THROW 51000, 'Run in the deployment runner transaction', 1;

DECLARE @MergeSN nvarchar(50) = N'RDRADC0000258422';
DECLARE @ProductId char(12) = 'PRD10000HXSX';
DECLARE @VendorId char(12) = 'VEN1000006J8';
DECLARE @MergeId char(12), @WWId char(12);
DECLARE @Total decimal(18,4) = 16000;
DECLARE @At datetime = GETDATE();
DECLARE @Source TABLE (LotSN nvarchar(50) PRIMARY KEY);
INSERT @Source VALUES (N'RADRADC0000110400'), (N'RADRADC0000110404'),
                      (N'RADRADC0000110412'), (N'RADRADC0000110416');

IF EXISTS (SELECT 1 FROM dbo.SMTReelMerge WITH (UPDLOCK,HOLDLOCK) WHERE MergeSN=@MergeSN)
   OR EXISTS (SELECT 1 FROM dbo.WW_RMInventory WITH (UPDLOCK,HOLDLOCK) WHERE LotSN=@MergeSN)
   OR EXISTS (SELECT 1 FROM dbo.SMTReelMergeItem WITH (UPDLOCK,HOLDLOCK) WHERE LotSN=@MergeSN)
   OR EXISTS (SELECT 1 FROM dbo.PickingListItemLot WITH (UPDLOCK,HOLDLOCK) WHERE LotSN=@MergeSN)
   OR EXISTS (SELECT 1 FROM dbo.StockListItemLot WITH (UPDLOCK,HOLDLOCK) WHERE LotSN=@MergeSN)

   OR EXISTS (SELECT 1 FROM dbo.SMTReelMergePrintLog WITH (UPDLOCK,HOLDLOCK) WHERE MergeSN=@MergeSN)
   OR EXISTS (SELECT 1 FROM dbo.SMTReelMergeUndoLog WITH (UPDLOCK,HOLDLOCK) WHERE MergeSN=@MergeSN)
    THROW 51000, 'Target merge number already exists or has undo history', 1;

IF EXISTS (
    SELECT s.LotSN FROM @Source s
    LEFT LOOP JOIN dbo.WW_RMInventory w WITH (UPDLOCK,HOLDLOCK,FORCESEEK) ON w.LotSN=s.LotSN
    GROUP BY s.LotSN
    HAVING COUNT(w.WWId)<>1 OR COUNT(CASE WHEN w.LotQty=4000 AND w.IsCancel=0
               AND w.ProductId=@ProductId AND w.VendorId=@VendorId AND w.LotStatus='1'
               AND w.BoxSN=N'BADRADC0000006029' AND w.ProductionLotNO=N'RM6OP7N'
               AND w.ProductionDateCode=N'2626' AND w.POId='POD10007K48W'
               AND NULLIF(w.UOMId,'') IS NULL AND NULLIF(w.DeliveryBatch,'') IS NULL
               AND ISNULL(w.IsLock,0)=0 AND ISNULL(w.IsSplitLock,0)=0
               AND ISNULL(w.isissued,0)=0 AND w.InventoryQty IS NULL AND w.ModifyDate IS NULL
               THEN 1 END)<>1
)
   OR EXISTS (SELECT 1 FROM @Source s INNER LOOP JOIN dbo.SMTReelMergeItem i WITH (UPDLOCK,HOLDLOCK) ON i.LotSN=s.LotSN)
   OR EXISTS (SELECT 1 FROM @Source s INNER LOOP JOIN dbo.PickingListItemLot i WITH (UPDLOCK,HOLDLOCK,FORCESEEK) ON i.LotSN=s.LotSN WHERE ISNULL(i.iscancel,0)=0)
   OR EXISTS (SELECT 1 FROM @Source s INNER LOOP JOIN dbo.StockListItemLot i WITH (UPDLOCK,HOLDLOCK,FORCESEEK) ON i.LotSN=s.LotSN)
   OR EXISTS (SELECT 1 FROM dbo.MaterialIssuanceItemLot WITH (UPDLOCK,HOLDLOCK,FORCESEEK) WHERE LotSN=@MergeSN)
   OR EXISTS (
       SELECT 1 FROM @Source s INNER LOOP JOIN dbo.MaterialIssuanceItemLot i WITH (UPDLOCK,HOLDLOCK,FORCESEEK)
           ON i.LotSN=s.LotSN
       WHERE ISNULL(i.IsCancel,0)=0 AND (ISNULL(i.MaterialIssuanceItemID,'')<>'MLTM0002C5BN'
          OR ISNULL(i.IsBack,0)=1 OR ISNULL(i.IsUpline,0)=1
          OR ISNULL(i.Allotqty,0)<>0 OR ISNULL(i.Moid,'')<>'')
   )
    THROW 51000, 'Source reels changed, are locked, or are already assigned', 1;

-- The production header uses the allocator's legacy counter when its sequence is absent.
-- Let the allocator handle that expected failure before restoring strict DML error behavior.
DECLARE @MergeIdResult int, @WWIdResult int;
SET XACT_ABORT OFF;
EXEC @MergeIdResult = dbo.SysGetObjectPKId '', 'SMTReelMerge', @MergeId OUTPUT;
EXEC @WWIdResult = dbo.SysGetObjectPKId '', 'WW_RMInventory', @WWId OUTPUT;
SET XACT_ABORT ON;
IF @MergeIdResult<>0 OR @WWIdResult<>0
   OR NULLIF(@MergeId,'') IS NULL OR NULLIF(@WWId,'') IS NULL OR XACT_STATE()<>1
    THROW 51000, 'Could not allocate merge and inventory identifiers', 1;

-- Record this as a new merge at execution time. No historical operator is inferred.
INSERT dbo.SMTReelMerge
    (SMTReelMergeId, MergeSN, ProductId, VendorId, TotalQty, ReelCount, IsCancel, CreateDate)
VALUES (@MergeId,@MergeSN,@ProductId,@VendorId,@Total,4,0,@At);

INSERT dbo.SMTReelMergeItem
    (SMTReelMergeItemId, SMTReelMergeId, LotSN, LotQty, IsCancel, CreateDate)
SELECT dbo.Fn_GetObjectPKId(12,'SMTReelMergeItem',NEXT VALUE FOR dbo._Ls_PK),
       @MergeId,w.LotSN,w.LotQty,0,@At
FROM @Source s INNER LOOP JOIN dbo.WW_RMInventory w ON w.LotSN=s.LotSN;
IF @@ROWCOUNT<>4 THROW 51000, 'Expected four merge details', 1;

INSERT dbo.WW_RMInventory
    (WWId,LotSN,LotStatus,LotQty,OriginalQty,OriginalLotSN,ProductId,VendorId,
     ProductionDateCode,ProductionLotNO,POId,UOMId,BoxSN,DeliveryBatch,
     IsCancel,InventoryQty,Remark,CreateDate)
SELECT @WWId,@MergeSN,'1',@Total,@Total,@MergeSN,w.ProductId,w.VendorId,
       ISNULL(w.ProductionDateCode,''),ISNULL(w.ProductionLotNO,''),
       NULLIF(w.POId,''),NULLIF(w.UOMId,''),NULLIF(w.BoxSN,''),NULLIF(w.DeliveryBatch,''),
       0,NULL,N'SMT合盘',@At
FROM dbo.WW_RMInventory w WHERE w.LotSN=N'RADRADC0000110400';
IF @@ROWCOUNT<>1 THROW 51000, 'Expected one merged inventory row', 1;

UPDATE w SET InventoryQty=LotQty,LotQty=0,IsCancel=1,ModifyDate=@At
FROM @Source s INNER LOOP JOIN dbo.WW_RMInventory w ON w.LotSN=s.LotSN
WHERE w.IsCancel=0 AND w.LotQty=4000;
IF @@ROWCOUNT<>4 THROW 51000, 'Expected four source inventory updates', 1;

IF EXISTS (
    SELECT 1 FROM @Source s
    WHERE (SELECT COUNT(*) FROM dbo.SMTReelMergeItem i
           WHERE i.SMTReelMergeId=@MergeId AND i.LotSN=s.LotSN AND i.IsCancel=0 AND i.LotQty=4000)<>1
       OR (SELECT COUNT(*) FROM dbo.WW_RMInventory w
           WHERE w.LotSN=s.LotSN AND w.LotQty=0 AND w.InventoryQty=4000 AND w.IsCancel=1)<>1
)
   OR NOT EXISTS (SELECT 1 FROM dbo.SMTReelMerge WHERE SMTReelMergeId=@MergeId AND MergeSN=@MergeSN
                  AND ProductId=@ProductId AND VendorId=@VendorId AND IsCancel=0 AND TotalQty=@Total AND ReelCount=4)
   OR NOT EXISTS (SELECT 1 FROM dbo.WW_RMInventory WHERE WWId=@WWId AND LotSN=@MergeSN AND IsCancel=0
                  AND LotQty=@Total AND ProductId=@ProductId AND VendorId=@VendorId
                  AND IsIssueToPickingList=0 AND ISNULL(isissued,0)=0
                  AND BoxSN=N'BADRADC0000006029' AND ProductionLotNO=N'RM6OP7N'
                  AND ProductionDateCode=N'2626' AND POId='POD10007K48W'
                  AND UOMId IS NULL AND DeliveryBatch IS NULL)
    THROW 51000, 'Rebuild verification failed', 1;
GO

IF (SELECT COUNT(*) FROM dbo.SMTReelMergeItem i JOIN dbo.SMTReelMerge m ON m.SMTReelMergeId=i.SMTReelMergeId
    JOIN dbo.WW_RMInventory w ON w.LotSN=i.LotSN
    WHERE m.MergeSN=N'RDRADC0000258422' AND m.TotalQty=16000 AND m.ReelCount=4 AND m.IsCancel=0
      AND i.LotQty=4000 AND i.IsCancel=0 AND w.LotQty=0 AND w.InventoryQty=4000 AND w.IsCancel=1)<>4
   OR (SELECT COUNT(*) FROM dbo.WW_RMInventory WHERE LotSN=N'RDRADC0000258422' AND LotQty=16000 AND IsCancel=0)<>1
    THROW 51000, 'Rebuild verification failed', 1;

GO

SET NOCOUNT ON;
SET XACT_ABORT ON;
SET LOCK_TIMEOUT 5000;
IF @@TRANCOUNT = 0 THROW 51000, 'Run in the deployment runner transaction', 1;

DECLARE @MergeSN nvarchar(50)=N'RDRADC0000258422';
DECLARE @MergeId char(12), @At datetime;
DECLARE @Source TABLE (LotSN nvarchar(50) PRIMARY KEY);
INSERT @Source VALUES (N'RADRADC0000110400'),(N'RADRADC0000110404'),
                      (N'RADRADC0000110412'),(N'RADRADC0000110416');

SELECT @MergeId=SMTReelMergeId,@At=CreateDate
FROM dbo.SMTReelMerge WITH (UPDLOCK,HOLDLOCK)
WHERE MergeSN=@MergeSN AND IsCancel=0 AND ProductId='PRD10000HXSX'
  AND VendorId='VEN1000006J8' AND CreateUser IS NULL AND Operator IS NULL AND ModifyDate IS NULL
  AND TotalQty=16000 AND ReelCount=4;

IF @MergeId IS NULL
   OR (SELECT COUNT(*) FROM dbo.SMTReelMerge WITH (UPDLOCK,HOLDLOCK) WHERE MergeSN=@MergeSN)<>1
   OR (SELECT COUNT(*) FROM dbo.SMTReelMergeItem WITH (UPDLOCK,HOLDLOCK) WHERE SMTReelMergeId=@MergeId)<>4
   OR EXISTS (SELECT 1 FROM @Source s WHERE
       (SELECT COUNT(*) FROM dbo.SMTReelMergeItem i WHERE i.LotSN=s.LotSN AND i.SMTReelMergeId=@MergeId
        AND i.CreateDate=@At AND i.IsCancel=0 AND i.LotQty=4000)<>1)
   OR EXISTS (SELECT 1 FROM dbo.SMTReelMergeItem i WITH (UPDLOCK,HOLDLOCK) JOIN @Source s ON s.LotSN=i.LotSN
              WHERE i.SMTReelMergeId<>@MergeId AND i.IsCancel=0)
   OR EXISTS (SELECT 1 FROM dbo.PickingListItemLot WITH (UPDLOCK,HOLDLOCK,FORCESEEK) WHERE LotSN=@MergeSN AND ISNULL(iscancel,0)=0)
   OR EXISTS (SELECT 1 FROM @Source s INNER LOOP JOIN dbo.PickingListItemLot i WITH (UPDLOCK,HOLDLOCK,FORCESEEK)
              ON i.LotSN=s.LotSN WHERE ISNULL(i.iscancel,0)=0)
   OR EXISTS (SELECT 1 FROM dbo.StockListItemLot WITH (UPDLOCK,HOLDLOCK,FORCESEEK) WHERE LotSN=@MergeSN)
   OR EXISTS (SELECT 1 FROM @Source s INNER LOOP JOIN dbo.StockListItemLot i WITH (UPDLOCK,HOLDLOCK,FORCESEEK) ON i.LotSN=s.LotSN)
   OR EXISTS (SELECT 1 FROM dbo.MaterialIssuanceItemLot WITH (UPDLOCK,HOLDLOCK,FORCESEEK) WHERE LotSN=@MergeSN)
   OR EXISTS (
       SELECT 1 FROM @Source s INNER LOOP JOIN dbo.MaterialIssuanceItemLot i WITH (UPDLOCK,HOLDLOCK,FORCESEEK)
           ON i.LotSN=s.LotSN
       WHERE ISNULL(i.IsCancel,0)=0 AND (ISNULL(i.MaterialIssuanceItemID,'')<>'MLTM0002C5BN'
          OR ISNULL(i.IsBack,0)=1 OR ISNULL(i.IsUpline,0)=1
          OR ISNULL(i.Allotqty,0)<>0 OR ISNULL(i.Moid,'')<>'')
   )
   OR EXISTS (SELECT 1 FROM dbo.SMTReelMergeItem WITH (UPDLOCK,HOLDLOCK) WHERE LotSN=@MergeSN)

    THROW 51000, 'Merge no longer matches the rebuild or is assigned', 1;

DELETE FROM dbo.WW_RMInventory
WHERE LotSN=@MergeSN AND LotQty=16000 AND IsCancel=0 AND Remark=N'SMT合盘'
  AND CreateDate=@At AND ModifyDate IS NULL AND ISNULL(IsLock,0)=0
  AND ISNULL(IsSplitLock,0)=0 AND ISNULL(isissued,0)=0 AND ISNULL(IsIssueToPickingList,0)=0;
IF @@ROWCOUNT<>1 THROW 51000, 'Merged inventory has changed', 1;

UPDATE w SET LotQty=4000,InventoryQty=NULL,IsCancel=0,ModifyDate=NULL
FROM @Source s INNER LOOP JOIN dbo.WW_RMInventory w ON w.LotSN=s.LotSN
WHERE w.IsCancel=1 AND w.LotQty=0 AND w.InventoryQty=4000 AND w.ModifyDate=@At;
IF @@ROWCOUNT<>4 THROW 51000, 'Source inventory has changed', 1;

DELETE FROM dbo.SMTReelMergeItem WHERE SMTReelMergeId=@MergeId;
IF @@ROWCOUNT<>4 THROW 51000, 'Merge details have changed', 1;
DELETE FROM dbo.SMTReelMerge WHERE SMTReelMergeId=@MergeId;
IF @@ROWCOUNT<>1 THROW 51000, 'Merge header has changed', 1;

GO

IF EXISTS (SELECT 1 FROM dbo.SMTReelMerge WHERE MergeSN=N'RDRADC0000258422')
   OR EXISTS (SELECT 1 FROM dbo.WW_RMInventory WHERE LotSN=N'RDRADC0000258422')
   OR (SELECT COUNT(*) FROM dbo.WW_RMInventory WHERE LotSN IN
       (N'RADRADC0000110400',N'RADRADC0000110404',N'RADRADC0000110412',N'RADRADC0000110416')
       AND LotQty=4000 AND IsCancel=0 AND InventoryQty IS NULL AND ModifyDate IS NULL)<>4
    THROW 51000, 'Rollback verification failed', 1;