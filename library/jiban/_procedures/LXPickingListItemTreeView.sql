
-- =============================================
-- Author:		<HUALEI01>
-- Create date: <06  2 2020  5:35PM>
-- Description:	为LXPickingListItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[LXPickingListItemTreeView]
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
	DECLARE @Status NVARCHAR(50)=''
	DECLARE @SapNum NVARCHAR(50)=''
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView

    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        SELECT  LXPickingListItemId, LXPickingListId, PD.WHPerson, ProductName, LX.LineSequence, ProductDescription,
                UOMName, PickQty, QtyIssued, w.WorkcenterName + ' ' + ISNULL(WorkcenterDescription, '') AS PickWareHouse, LX.IsOK,
                LX.ProveNumber, LX.ProveYear, LX.UpLoadDate, LX.CreateDate
        FROM    LXPickingListItem LX
        INNER JOIN ProductRoot PR ON LX.ProductId = PR.DefaultProductId
        INNER JOIN Product PD ON LX.ProductId = PD.ProductId
        INNER JOIN UOM U ON LX.UOMId = U.UOMId
        INNER JOIN Workcenter w ON LX.PickWareHouseId = w.WorkcenterId
        WHERE   LXPickingListItemId = @I_PKId;
        RETURN 0;
    END;

	--SELECT *FROM  dbo.LXPickingList ORDER BY CreateDate DESC 
    IF @I_ParentPKId <> ''
    BEGIN
	   IF @I_PlugInCommand ='MTISA'
	      SELECT @I_ParentPKId = LxPickinglistid FROM dbo.MaterialIssuance WHERE MaterialIssuanceID = @I_ParentPKId
		SELECT @Status = SapMessage,@SapNum = SapNumber FROM dbo.LXPickingList WHERE LXPickingListId = @I_ParentPKId

		IF @I_PlugInCommand ='lxpk'
		BEGIN
        
			SELECT  LXPickingListItemId, LXPickingListId, LX.LineSequence, ProductName, PD.WHPerson, ProductDescription,
					UOMName, PickQty, QtyIssued,Lx.SAPMesge AS 'SAP同步信息',LX.SapStockQty AS 'SAP库存' 
					,
					CASE  WHEN ISNULL(LX.QtyIssued,'')= 0 AND ISNULL(LX.IsOK,0) =0  THEN '待发料'
					   WHEN ISNULL(LX.SAPTYPE,'')<> 'OK' AND ISNULL(LX.IsOK,0) =0 THEN '待回传'
					    WHEN  ISNULL(LX.ProveNumber,'') <>'' AND LX.IsOK = 1 THEN '回传成功'
						ELSE '回传失败'
					END AS '状态',m.MOName,

					--IIF(ISNULL(LX.SAPTYPE,'')<> 'OK' AND ISNULL(LX.IsOK,0) =0,'待回传',
					--IIF( ISNULL(LX.ProveNumber,'') <>'' AND LX.IsOK = 1,'回传成功','回传失败' )) AS '状态',


					 w.WorkcenterName + ' ' + ISNULL(WorkcenterDescription, '') AS PickWareHouse, LX.IsOK,
					LX.ProveNumber, LX.ProveYear, LX.UpLoadDate, LX.CreateDate
			FROM    LXPickingListItem LX
			LEFT JOIN mo m ON m.MOId = LX.MOId
			INNER JOIN ProductRoot PR ON LX.ProductId = PR.DefaultProductId
			INNER JOIN Product PD ON LX.ProductId = PD.ProductId
			INNER JOIN UOM U ON LX.UOMId = U.UOMId
			INNER JOIN Workcenter w ON LX.PickWareHouseId = w.WorkcenterId
			WHERE   LXPickingListId = @I_ParentPKId;
		END
		ELSE
		BEGIN
			SELECT  LXPickingListItemId, LXPickingListId, LX.LineSequence, ProductName, PD.WHPerson, ProductDescription,
					UOMName, PickQty, QtyIssued,Lx.SAPMesge AS 'SAP同步信息',LX.SapStockQty AS 'SAP库存' 
					,IIF(ISNULL(LX.SAPTYPE,'')<> 'OK' AND ISNULL(LX.IsOK,0) =0,'待入库',
					IIF( ISNULL(LX.ProveNumber,'') <>'' AND LX.IsOK = 1,'入库成功','待提交入库' )) AS '入库状态',
					 w.WorkcenterName + ' ' + ISNULL(WorkcenterDescription, '') AS PickWareHouse, LX.IsOK,
					LX.ProveNumber, LX.ProveYear, LX.UpLoadDate, LX.CreateDate
			FROM    LXPickingListItem LX
			INNER JOIN ProductRoot PR ON LX.ProductId = PR.DefaultProductId
			INNER JOIN Product PD ON LX.ProductId = PD.ProductId
			INNER JOIN UOM U ON LX.UOMId = U.UOMId
			INNER JOIN Workcenter w ON LX.PickWareHouseId = w.WorkcenterId
			WHERE   LXPickingListId = @I_ParentPKId;
		END
        
        
        RETURN 0;
    END;
			
			
			--向前台返回所有的数据时执行
    SELECT  LXPickingListItemId, LXPickingListId, ProductName, PD.WHPerson, LX.LineSequence, ProductDescription, UOMName,
            PickQty, QtyIssued,LX.SapStockQty AS 'SAP库存', w.WorkcenterName + ' ' + ISNULL(WorkcenterDescription, '') AS PickWareHouse, LX.IsOK, LX.ProveNumber,
            LX.ProveYear, LX.UpLoadDate, LX.CreateDate
    FROM    LXPickingListItem LX
    INNER JOIN ProductRoot PR ON LX.ProductId = PR.DefaultProductId
    INNER JOIN Product PD ON LX.ProductId = PD.ProductId
    INNER JOIN UOM U ON LX.UOMId = U.UOMId
    INNER JOIN Workcenter w ON LX.PickWareHouseId = w.WorkcenterId;

    RETURN 0;
END;


