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