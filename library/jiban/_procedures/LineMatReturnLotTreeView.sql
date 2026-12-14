
-- =============================================
-- Author:		<1001714>
-- Create date: <06 28 2020  9:38PM>
-- Description:	为LineMatReturnLot创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[LineMatReturnLotTreeView]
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
        SELECT  a.LineMatReturnLotId, c.BoxSN, c.BoxQty, RIGHT(m.MOName, 10) MOName, p.prdname ProductName,
                p.ProductDescription, a.MatSize, a.WorkcenterName, a.VendorId AS VendorCode, a.VendorName, a.LotSN,
                CASE WHEN a.NGType = 1 THEN '来料不良'
                     WHEN a.NGType = 2 THEN '来料破屏'
                     WHEN a.NGType = 3 THEN '制程不良'
                     WHEN a.NGType = 4 THEN '制程破屏'
                     WHEN a.NGType = 5 THEN '良品'
                     WHEN a.NGType = 6 THEN '其它'
                END AS NGType, a.NGLocation, NGDesc, NGRemark, a.QCChecker, a.QCCheckDate
        FROM    LineMatReturnLot a ( NOLOCK )
        LEFT JOIN LineMatReturn c ( NOLOCK ) ON c.LineMatReturnId = a.LineMatReturnId
        LEFT JOIN dbo.Product p ( NOLOCK ) ON p.ProductId = c.ProductId
        LEFT JOIN dbo.MO m ( NOLOCK ) ON m.MOId = c.MOId
       WHERE   a.LineMatReturnId = @I_ParentPKId; 
        RETURN 0;
    END;

    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        SELECT  a.LineMatReturnLotId, c.BoxSN, c.BoxQty, a.LotSN, RIGHT(m.MOName, 10) MOName, ph.POName, pd.ItemSequence,
                p.prdname ProductName, p.ProductDescription, a.MatSize, a.WorkcenterName, a.VendorId AS VendorCode,
                a.VendorName, CASE WHEN a.NGType = 1 THEN '来料不良'
                                   WHEN a.NGType = 2 THEN '来料破屏'
                                   WHEN a.NGType = 3 THEN '制程不良'
                                   WHEN a.NGType = 4 THEN '制程破屏'
                                   WHEN a.NGType = 5 THEN '良品'
                                   WHEN a.NGType = 6 THEN '其它'
                              END AS NGType, a.NGLocation, NGDesc, NGRemark, a.QCChecker, a.QCCheckDate
        FROM    LineMatReturnLot a ( NOLOCK )
        LEFT JOIN LineMatReturn c ( NOLOCK ) ON c.LineMatReturnId = a.LineMatReturnId
        LEFT JOIN dbo.Product p ( NOLOCK ) ON p.ProductId = c.ProductId
        LEFT JOIN dbo.MO m ( NOLOCK ) ON m.MOId = c.MOId
        LEFT JOIN dbo.POItem pd ( NOLOCK ) ON pd.POItemId = a.POItemId
        LEFT JOIN dbo.PO ph ( NOLOCK ) ON ph.POId = pd.POId
        WHERE   a.LineMatReturnLotId = @I_PKId; 
        RETURN 0;
    END;
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			
			
			--向前台返回所有的数据时执行
    SELECT  a.LineMatReturnLotId, c.BoxSN, c.BoxQty, a.LotSN, RIGHT(m.MOName, 10) MOName, ph.POName, pd.ItemSequence,
            p.prdname ProductName, p.ProductDescription, a.MatSize, a.WorkcenterName, a.VendorId AS VendorCode,
            a.VendorName, CASE WHEN a.NGType = 1 THEN '来料不良'
                               WHEN a.NGType = 2 THEN '来料破屏'
                               WHEN a.NGType = 3 THEN '制程不良'
                               WHEN a.NGType = 4 THEN '制程破屏'
                               WHEN a.NGType = 5 THEN '良品'
                               WHEN a.NGType = 6 THEN '其它'
                          END AS NGType, a.NGLocation, NGDesc, NGRemark, a.QCChecker, a.QCCheckDate
    FROM    LineMatReturnLot a ( NOLOCK )
    LEFT JOIN LineMatReturn c ( NOLOCK ) ON c.LineMatReturnId = a.LineMatReturnId
    LEFT JOIN dbo.Product p ( NOLOCK ) ON p.ProductId = c.ProductId
    LEFT JOIN dbo.MO m ( NOLOCK ) ON m.MOId = c.MOId
    LEFT JOIN dbo.POItem pd ( NOLOCK ) ON pd.POItemId = a.POItemId
    LEFT JOIN dbo.PO ph ( NOLOCK ) ON ph.POId = pd.POId
    ORDER BY c.BoxSN, a.CreateDate;
    RETURN 0;
END;



