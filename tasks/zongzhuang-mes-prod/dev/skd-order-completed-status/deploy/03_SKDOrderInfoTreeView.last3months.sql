-- =====================================================================
-- 总装 SKD11（散件订单管理）：SKDOrderInfoTreeView 加最近 3 个月时间范围
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
-- 对象：dbo.SKDOrderInfoTreeView
--
-- 改动：
--   1) 全量查询分支增加 WHERE a.CreateTime >= DATEADD(month, -3, GETDATE())
--   2) 按用户要求去掉 TRY/CATCH（保持原过程直接返回风格）
--   3) 保留上一版新增的 MainState='7' -> 已完成 两处映射
-- 回滚：rollback/03_SKDOrderInfoTreeView.last3months.rollback.sql
-- =====================================================================
ALTER PROCEDURE dbo.SKDOrderInfoTreeView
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

    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        SELECT  a.SKDOrderInfoId, a.OrderNo, a.Customer,
                CASE WHEN c.AssemblyType <> '' THEN c.AssemblyType
                     WHEN LEFT(a.SOName, 3) IN ( '203', '212', '221' ) THEN 'CKD'
                     WHEN LEFT(a.SOName, 3) IN ( '202', '213' ) THEN 'SKD'
                     WHEN LEFT(a.SOName, 3) IN ( '201' ) THEN 'FG'
                END AS AssemblyType,
                IIF(a.ProductsCode LIKE '7%', SUBSTRING(a.ProductsCode, 9, 2), SUBSTRING(a.ProductsCode, 5, 2)) AS '尺寸',
                a.Area, c.SalesName, a.OrderQty, a.ProductsCode, CASE WHEN a.BlastChecker = '' THEN '未比对'
                                                                      WHEN a.Checker = '' THEN '未审核'
                                                                      WHEN a.Approver = '' THEN '未批准'
                                                                      ELSE '已完成'
                                                                 END '审核状态', b.UserName AS '创建人',
                CASE WHEN a.IsQcChk = 1 AND a.IsCustChk = 1 THEN '已检验'
                     WHEN a.IsQcChk = 1 AND a.IsCustChk = 0 THEN 'QC检验'
                     ELSE '未检验'
                END AS '检验状态', a.CreateTime, CASE WHEN a.MainState = 0 THEN '待装箱'
                                                  WHEN a.MainState = 1 THEN '待装栈'
                                                  WHEN a.MainState = 2 THEN '待QC检验'
                                                  WHEN a.MainState = 3 THEN '待入库'
                                                  WHEN a.MainState = 4 THEN '待客户检验'
                                                  WHEN a.MainState = 5 THEN '待出库'
                                                  WHEN a.MainState = 6 THEN '订单完结'
                                                  WHEN a.MainState = '7' THEN '已完成'
                                                  ELSE '待装箱'
                                             END AS MainState, a.Preparer,
                CASE WHEN a.Approver <> '' THEN '[审核状态:XDY0Z]'
                     ELSE '[审核状态:X4Y0Z]'
                END + IIF(a.IsQcChk = 1 AND a.IsCustChk = 1, '[检验状态:XDY0Z]', '[检验状态:X4Y0Z]') AS ColorControlId
        FROM    dbo.SKDOrderInfo a
        LEFT JOIN dbo.SysUser b ON b.UserId = a.CreateUserId
        LEFT JOIN dbo.SO c ON c.SOName = a.SOName
        WHERE   a.SKDOrderInfoId = @I_PKId;
        SET @I_ReturnMessage = N'ServerMessage:操作成功';
        RETURN 0;
    END;

	--向前台返回所有的数据时执行
    SELECT  a.SKDOrderInfoId, a.OrderNo, a.Customer,CASE WHEN c.AssemblyType <> '' THEN c.AssemblyType
                                                          WHEN LEFT(a.SOName, 3) IN ( '203', '212', '221' ) THEN 'CKD'
                                                          WHEN LEFT(a.SOName, 3) IN ( '202', '213' ) THEN 'SKD'
                                                          WHEN LEFT(a.SOName, 3) IN ( '201' ) THEN 'FG'
                                                     END AS AssemblyType,
            IIF(a.ProductsCode LIKE '7%', SUBSTRING(a.ProductsCode, 9, 2), SUBSTRING(a.ProductsCode, 5, 2)) AS '尺寸',
            a.Area, c.SalesName, a.OrderQty, a.ProductsCode, CASE WHEN a.BlastChecker = '' THEN '未比对'
                                                                  WHEN a.Checker = '' THEN '未审核'
                                                                  WHEN a.Approver = '' THEN '未批准'
                                                                  ELSE '已完成'
                                                             END '审核状态', b.UserName AS '创建人',
            CASE WHEN a.IsQcChk = 1 AND a.IsCustChk = 1 THEN '已检验'
                 WHEN a.IsQcChk = 1 AND a.IsCustChk = 0 THEN 'QC检验'
                 ELSE '未检验'
            END AS '检验状态', a.CreateTime, CASE WHEN a.MainState = 0 THEN '待装箱'
                                              WHEN a.MainState = 1 THEN '待装栈'
                                              WHEN a.MainState = 2 THEN '待QC检验'
                                              WHEN a.MainState = 3 THEN '待入库'
                                              WHEN a.MainState = 4 THEN '待客户检验'
                                              WHEN a.MainState = 5 THEN '待出库'
                                              WHEN a.MainState = 6 THEN '订单完结'
                                              WHEN a.MainState = '7' THEN '已完成'
                                              ELSE '待装箱'
                                         END AS MainState, a.Preparer,
            CASE WHEN a.Approver <> '' THEN '[审核状态:XDY0Z]'
                 ELSE '[审核状态:X4Y0Z]'
            END + IIF(a.IsQcChk = 1 AND a.IsCustChk = 1, '[检验状态:XDY0Z]', '[检验状态:X4Y0Z]') AS ColorControlId
    FROM    dbo.SKDOrderInfo a
    LEFT JOIN dbo.SysUser b ON b.UserId = a.CreateUserId
    LEFT JOIN dbo.SO c ON c.SOName = a.SOName
    WHERE   a.CreateTime >= DATEADD(month, -3, GETDATE())
    ORDER BY a.CreateTime DESC;

    SET @I_ReturnMessage = N'ServerMessage:操作成功';
    RETURN 0;
END;
