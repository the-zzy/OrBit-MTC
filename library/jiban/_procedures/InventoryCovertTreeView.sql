--**==================================================------
--****************************************************------
--**注意:元对象 Old存储过程将被覆盖，存储过程更新包括 ViewList过程的更新
--****************************************************------
--**==================================================------
-- =============================================
-- Author:            <yf1002>
-- Create date:       <04 29 2019 10:06AM>
-- Description:       为InventoryCovert创建导航树视图
-- Revision:          2.00
-- Update comment:    列表新增两列：调拨数量(主表QtyCovert)、已扫描数(RMIvendoryRepLace.LotQty 汇总，
--                    与 PDA_PrdStockAdjustScanExtend V3/V4 校验口径一致，按 InventoryCovertid 关联，
--                    走 IX_RMIvendoryRepLaceconvertid 索引，无扫码记录显示 0)
-- Update date:       2026.11.05
-- Update author:     <1003153>
-- =============================================
CREATE PROCEDURE [dbo].[InventoryCovertTreeView]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_LanguageId CHAR(1) = '1' ,					--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_FiltCondition NVARCHAR(MAX) = '' ,	--过滤条件表达式
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,			--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKId CHAR(12) = '' ,					--主键
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(100) = ''			--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView

    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        SELECT  a.InventoryCovertID, CASE ISCovert
                                       WHEN 0 THEN '已提交'
                                       WHEN 1 THEN '调拨成功'
                                       WHEN 2 THEN '提交失败'
                                       WHEN 3 THEN '提交调拨'
                                       WHEN 4 THEN '仓管承认'
                                       WHEN 5 THEN 'MC确认'
                                       WHEN 6 THEN '品质判定'
                                       WHEN 7 THEN '待扫码'
                                       WHEN 8 THEN 'RMA品号调整'
                                     END '提交状态', a.OANumber, a.ConvertNumber, a.AdjustType, a.ProductName, a.ReplaceProductName,
                a.FromLgort, a.ToLgort,
                a.QtyCovert AS '调拨数量',
                ISNULL(( SELECT SUM(b.LotQty)
                         FROM   dbo.RMIvendoryRepLace b WITH ( NOLOCK )
                         WHERE  b.InventoryCovertid = a.InventoryCovertID ), 0) AS '已扫描数',
                CASE a.ISCovert
                  WHEN 0 THEN '[RowColor:YAA]'
                  WHEN 1 THEN '[RowColor:YGF]'
                  WHEN 2 THEN '[RowColor:Y4A]'
                  WHEN 3 THEN '[RowColor:Y31]'
                  WHEN 4 THEN '[RowColor:Y42]'
                  WHEN 5 THEN '[RowColor:YAF]'
                  ELSE '[RowColor:YAE]'
                END AS ColorControlId
        FROM    InventoryCovert a
        WHERE   InventoryCovertID = @I_PKId
        ORDER BY ConvertNumber DESC;
        RETURN 0;
    END;

	--向前台返回所有的数据时执行
    SELECT  a.InventoryCovertID, CASE ISCovert
                                   WHEN 0 THEN '已提交'
                                   WHEN 1 THEN '调拨成功'
                                   WHEN 2 THEN '提交失败'
                                   WHEN 3 THEN '提交调拨'
                                   WHEN 4 THEN '仓管承认'
                                   WHEN 5 THEN 'MC确认'
                                   WHEN 6 THEN '品质判定'
                                   WHEN 7 THEN '待扫码'
                                   WHEN 8 THEN 'RMA品号调整'
                                 END '提交状态', a.OANumber, a.ConvertNumber, a.AdjustType, a.ProductName, a.ReplaceProductName,
            a.FromLgort, a.ToLgort,
            a.QtyCovert AS '调拨数量',
            ISNULL(( SELECT SUM(b.LotQty)
                     FROM   dbo.RMIvendoryRepLace b WITH ( NOLOCK )
                     WHERE  b.InventoryCovertid = a.InventoryCovertID ), 0) AS '已扫描数',
            CASE a.ISCovert
              WHEN 0 THEN '[RowColor:YAA]'
              WHEN 1 THEN '[RowColor:YGF]'
              WHEN 2 THEN '[RowColor:Y4A]'
              WHEN 3 THEN '[RowColor:Y31]'
              WHEN 4 THEN '[RowColor:Y42]'
              WHEN 5 THEN '[RowColor:YAF]'
              ELSE '[RowColor:YAE]'
            END AS ColorControlId
    FROM    InventoryCovert a
    WHERE   CreateDate >= GETDATE() - 300
    ORDER BY ConvertNumber DESC;
    RETURN 0;
END;
