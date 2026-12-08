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