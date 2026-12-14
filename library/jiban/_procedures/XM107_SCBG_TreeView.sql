
-- =============================================
-- Author:		<1001714>
-- Create date: <08  3 2021 10:47PM>
-- Description:	为XMStockMoveDetail创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:  
-- =============================================
CREATE  PROCEDURE [dbo].[XM107_SCBG_TreeView]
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


    DECLARE @MonthBegin VARCHAR(10)= '';

    IF ISNULL(@I_ParentPKId, '') <> ''
    BEGIN 

        SELECT  @MonthBegin = LEFT(busi_date, 6) + '01'
        FROM    [172.16.9.164].MID.dbo.XMStockMoveMaster
        WHERE   XMStockMoveMasterId = @I_ParentPKId;


    END; 

    IF @I_ParentPKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
         SELECT  XMStockMoveDetailId, a.material2 AS '产出', '' AS '阶码', a.mi_proj1 AS '项目', '' AS [Type],
                p.prdname AS '工厂料号', a.material1 AS '发料',a.quantity1, CASE WHEN ISNULL(b.IsUpload, 0) = 1 THEN '已提交'
                                                               ELSE '未提交'
                                                          END AS '是否提交', b.Remarks AS '备注'
        FROM    [172.16.9.164].MID.dbo.XMStockMoveDetail a
        INNER JOIN [172.16.9.164].MID.dbo.XMStockMoveMaster b ON b.XMStockMoveMasterId = a.XMStockMoveMasterId
        LEFT JOIN dbo.VendorDeliveryItem c ON c.MVendorDeliveryName = a.midoc_num
        LEFT JOIN dbo.POItem d ON d.POItemId = c.POItemId
        LEFT JOIN dbo.Vendor v ON v.VendorId = c.VendorId
        LEFT JOIN dbo.MIPOProduct mp ON mp.Vendor_ProductKey = a.material1
        LEFT JOIN dbo.Product p ON p.ProductId = mp.ProductId
        LEFT JOIN dbo.UserCode u ON u.UserCodeName = b.busi_type
        WHERE   b.busi_date >= @MonthBegin AND b.busi_date < DATEADD(MONTH, 1, @MonthBegin) AND b.busi_type = 'SCBG'
        UNION ALL

		 SELECT DISTINCT  a.XMStockMoveMasterId, a.material2 AS '产出', '' AS '阶码', a.mi_proj1 AS '项目', '' AS [Type],
                p.prdname AS '工厂料号', a.material2 AS '发料',a.quantity2, CASE WHEN ISNULL(b.IsUpload, 0) = 1 THEN '已提交'
                                                               ELSE '未提交'
                                                          END AS '是否提交', b.Remarks AS '备注'
        FROM    [172.16.9.164].MID.dbo.XMStockMoveDetail a
        INNER JOIN [172.16.9.164].MID.dbo.XMStockMoveMaster b ON b.XMStockMoveMasterId = a.XMStockMoveMasterId
        LEFT JOIN dbo.VendorDeliveryItem c ON c.MVendorDeliveryName = a.midoc_num
        LEFT JOIN dbo.POItem d ON d.POItemId = c.POItemId
        LEFT JOIN dbo.Vendor v ON v.VendorId = c.VendorId
        LEFT JOIN dbo.MIPOProduct mp ON mp.Vendor_ProductKey = a.material2
        LEFT JOIN dbo.Product p ON p.ProductId = mp.ProductId
        LEFT JOIN dbo.UserCode u ON u.UserCodeName = b.busi_type
        WHERE   b.busi_date >= @MonthBegin AND b.busi_date < DATEADD(MONTH, 1, @MonthBegin) AND b.busi_type = 'SCBG'
      
        RETURN 0;
    END;

    RETURN 0;
END;


