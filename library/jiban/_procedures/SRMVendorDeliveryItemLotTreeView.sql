-- =============================================
-- Author:		<terry>
-- Create date: <02 28 2012  9:57AM>
-- Description:	为VendorDeliveryItemLot创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SRMVendorDeliveryItemLotTreeView]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_FiltCondition NVARCHAR(MAX) = '' ,	--过滤条件表达式
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKId CHAR(12) = '' ,				--主键
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(100) = ''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView
    IF @I_ParentPKId <> ''
    BEGIN
		------------------raoym 2023-10-20---------------------------------------
		--IF NOT EXISTS(SELECT 1 FROM dbo.VendorDeliveryItemLot WHERE VendorDeliveryItemId=@I_ParentPKId)
		--BEGIN
		--	DECLARE @tQty DECIMAL(18,4) =0;
		--	DECLARE @tRequireQty DECIMAL(18,4)=0;
		--	SELECT @tQty=SUM(LotQty) FROM dbo.VendorDeliveryItemLot WHERE OrigalItemId=@I_ParentPKId
		--	SELECT @tRequireQty=ItemQtyDelivery FROM dbo.VendorDeliveryItem WHERE VendorDeliveryItemId=@I_ParentPKId
		--	IF @tQty=@tRequireQty
		--	BEGIN
		--		UPDATE dbo.VendorDeliveryItemLot SET VendorDeliveryItemId=OrigalItemId
		--		WHERE OrigalItemId=@I_ParentPKId
		--	END
            
		--END

		-------------------------------------------------------------------------

        SELECT  a.VendorDeliveryItemLotId, a.VendorDeliveryItemId, a.BoxSN, a.LotSN AS MLotSN,
                CONVERT(FLOAT, a.LotQty) AS '批次数量', a.ProductionDateCode, a.ProductionLotNO, b.VendorSn,
                a.IsReceiveScan AS 已点收, a.PrintCount, CONVERT(VARCHAR(16), a.CreateDate, 21) AS CreateDate,a.reprintmark as '补印备注'
        FROM    VendorDeliveryItemLot a
        LEFT JOIN dbo.WW_RMinventoryExt b ON b.Lotsn = a.LotSN
	    LEFT JOIN dbo.TmpDeliveryResItem c ON c.lotsn = a.lotsn 
        WHERE  a.VendorDeliveryItemId = @I_ParentPKId AND a.IsCancel = 0 AND ISNULL(a.DeleteFlag, '') = ''
        ORDER BY a.BoxSN, a.LotSN;

        RETURN 0;
    END;

    IF @I_PKId <> ''
    BEGIN
        SELECT  a.VendorDeliveryItemLotId, a.VendorDeliveryItemId, a.LotSN AS MLotSN,
                CONVERT(DECIMAL(18, 2), a.LotQty) AS '批次数量', a.BoxSN, a.ProductionDateCode, a.ProductionLotNO,
                a.IsReceiveScan AS 已点收, a.PrintCount, b.VendorSn, a.IsReceiveScan,
                CONVERT(VARCHAR(16), a.CreateDate, 21) AS CreateDate
        FROM    VendorDeliveryItemLot a
        LEFT JOIN dbo.WW_RMinventoryExt b ON b.Lotsn = a.LotSN
        WHERE   VendorDeliveryItemLotId = @I_PKId AND a.IsCancel = 0;

        RETURN 0;
    END;

    SELECT  a.VendorDeliveryItemLotId, a.VendorDeliveryItemId, a.LotSN AS MLotSN,
            CONVERT(DECIMAL(18, 2), a.LotQty) AS '批次数量', a.BoxSN, a.ProductionDateCode, a.ProductionLotNO,
            a.IsReceiveScan, a.PrintCount, b.VendorSn, a.IsReceiveScan AS 已点收,
            CONVERT(VARCHAR(16), a.CreateDate, 21) AS CreateDate
    FROM    VendorDeliveryItemLot a
    LEFT JOIN dbo.WW_RMinventoryExt b ON b.Lotsn = a.LotSN
    WHERE   a.IsCancel = 0;

	

    RETURN 0;
END;

