-- =====================================================================
-- 回滚：清空已完成订单的 CompleteTime（恢复回填前状态）
-- =====================================================================
UPDATE dbo.SKDOrderInfo
SET    CompleteTime = NULL
WHERE  MainState = '7'
  AND  CompleteTime IS NOT NULL;
