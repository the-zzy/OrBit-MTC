
-- =============================================
-- Author:		<liaodm>
-- Create date: <05 20 2019 11:49AM>
-- Description:	为DIPFGLot创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[DIPFGLotTreeView]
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
    DECLARE @departcode VARCHAR(20)= '';
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView
	--SELECT @departcode = DEPT_CODE FROM dbo.PersonInfo WHERE userid = @I_OrBitUserId


    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        SELECT  DIPFGLotId, DIPFGLotSN, SOName, MOName, LotQty, Factoryid AS '收货公司', LGORT,
                CONVERT(VARCHAR, CreateDate, 23) AS 预入库日期, CONVERT(VARCHAR(10), InDate, 120) AS 收货日期,
                CONVERT(VARCHAR(10), InDate, 24) AS 收货时间, SyncStatus = CASE SyncStatus
                                                                         WHEN 9 THEN '创建'
                                                                         WHEN 0 THEN '预入库'
                                                                         WHEN 1 THEN '已接收(MES)'
                                                                         WHEN 2 THEN '已入库(SAP)'
                                                                         WHEN 3 THEN '入库失败'
                                                                         WHEN 19 THEN '交货失败'
                                                                         WHEN 4 THEN '交货失败'
                                                                         WHEN 5 THEN '入库中'
                                                                         WHEN 99 THEN '出库完成'
                                                                       END
        FROM    DIPFGLot (NOLOCK)
        WHERE   DIPFGLotId = @I_PKId AND IsCancel = 0
        ORDER BY CreateDate DESC;
        RETURN 0;
    END;

    IF @I_PlugInCommand = 'DIPGX'
    BEGIN
        SELECT  DIPFGLotId, DIPFGLotSN, MOName, Factoryid AS '收货公司', LotQty, LGORT,
                CONVERT(VARCHAR(10), CreateDate, 120) AS 预入库日期, CONVERT(VARCHAR(10), CreateDate, 24) AS 预入库时间,
                CONVERT(VARCHAR(10), InDate, 120) AS 收货日期, CONVERT(VARCHAR(10), InDate, 24) AS 收货时间,
                SyncStatus = CASE SyncStatus
                               WHEN 9 THEN '创建'
                               WHEN 0 THEN '预入库'
                               WHEN 1 THEN '已接收(MES)'
                               WHEN 2 THEN '已入库(SAP)'
                               WHEN 3 THEN '入库失败'
                               WHEN 19 THEN '交货失败'
                               WHEN 4 THEN '交货失败'
                               WHEN 5 THEN '入库/交货成功'
                               WHEN 99 THEN '出库完成'
                             END, CASE WHEN SyncStatus = '0' THEN '[RowColor:Y0]'
                                       WHEN SyncStatus = '1' THEN '[RowColor:Y0]'
                                       WHEN SyncStatus = '2' THEN '[RowColor:YD]'
                                       WHEN SyncStatus = '3' THEN '[RowColor:Y4]'
                                       WHEN SyncStatus = '4' THEN '[RowColor:Y4]'
                                       WHEN SyncStatus IN ( 5, 99 ) THEN '[RowColor:YE]'
                                  END ColorControlId
        FROM    DIPFGLot(NOLOCK)
        WHERE   CreateDate >= GETDATE() - 90 AND StockType = 'GX' AND IsCancel = 0
        ORDER BY CreateDate DESC;
        RETURN 0;
    END;

    IF @I_PlugInCommand = 'DIPFS'
    BEGIN
	  
        SELECT  DIPFGLotId, DIPFGLotSN, a.SOName, a.MOName, LotQty, CAST(b.MOQtyRequired AS FLOAT) AS '工单数量',
                CAST(b.MOQtyDone AS FLOAT) AS '已入库数', CONVERT(VARCHAR(10), a.CreateDate, 120) AS 预入库日期,
                CONVERT(VARCHAR(10), a.CreateDate, 24) AS 预入库时间, CONVERT(VARCHAR(10), InDate, 120) AS 收货日期,
                CONVERT(VARCHAR(10), InDate, 24) AS 收货时间, SyncStatus = CASE SyncStatus
                                                                         WHEN 9 THEN '创建'
                                                                         WHEN 0 THEN '预入库'
                                                                         WHEN 1 THEN '已接收(MES)'
                                                                         WHEN 2 THEN '已入库(SAP)'
                                                                         WHEN 3 THEN '入库失败'
                                                                         WHEN 19 THEN '交货失败'
                                                                         WHEN 4 THEN '交货失败'
                                                                         WHEN 5 THEN '入库/交货成功'
                                                                         WHEN 99 THEN '出库完成'
                                                                       END,
                CASE WHEN SyncStatus = '0' THEN '[RowColor:Y0]'
                     WHEN SyncStatus = '1' THEN '[RowColor:Y0]'
                     WHEN SyncStatus = '2' THEN '[RowColor:YD]'
                     WHEN SyncStatus = '3' THEN '[RowColor:Y4]'
                     WHEN SyncStatus = '4' THEN '[RowColor:Y4]'
                     WHEN SyncStatus IN ( 5, 99 ) THEN '[RowColor:YE]'
                END ColorControlId, a.LGORT, a.ProductName
        FROM    DIPFGLot a ( NOLOCK )
        INNER JOIN MO b ( NOLOCK ) ON a.MOId = b.MOId -- b.MOName = a.MOName	
	  -- INNER JOIN dbo.SysUser c WITH(NOLOCK) ON c.UserName = a.Operator AND c.SiteId = @siteid
        WHERE   a.CreateDate >= GETDATE() - 90 AND ISNULL(StockType, '') = 'SMT' AND IsCancel = 0
        ORDER BY a.CreateDate DESC;
        RETURN 0;
    END;
   
    SELECT  a.DIPFGLotId, a.DIPFGLotSN, a.SOName, a.MOName, LotQty, a.Factoryid AS '收货公司', a.LGORT,
            CAST(b.MOQtyRequired AS FLOAT) AS '工单数量', CAST(b.MOQtyDone AS FLOAT) AS '已入库数', a.MBLNR,
         CASE WHEN ISNULL(d.CreateDate,'')<>''  THEN   CONVERT(VARCHAR(10), d.CreateDate, 120) else CONVERT(VARCHAR(10), a.CreateDate, 120)  END AS 预入库日期,
		  CASE WHEN ISNULL(d.CreateDate,'')<>''  THEN   CONVERT(VARCHAR(10), d.CreateDate, 24) else CONVERT(VARCHAR(10), a.CreateDate, 24) END  AS 预入库时间,

            CONVERT(VARCHAR(10), InDate, 120) AS 收货日期, CONVERT(VARCHAR(10), InDate, 24) AS 收货时间,
            SyncStatus = CASE SyncStatus
                           WHEN 7 THEN '未确认'
                           WHEN 9 THEN '已确认'
                           WHEN 0 THEN '预入库'
                           WHEN 1 THEN '已接收(MES)'
                           WHEN 2 THEN '已入库(SAP)'
                           WHEN 3 THEN '入库失败'
                           WHEN 19 THEN '交货失败'
                           WHEN 4 THEN '交货失败'
                           WHEN 5 THEN '入库中'
                           WHEN 99 THEN '出库完成'
                         END, CASE WHEN SyncStatus = '0' THEN '[RowColor:Y0]'
                                   WHEN SyncStatus = '1' THEN '[RowColor:Y0]'
                                   WHEN SyncStatus = '2' THEN '[RowColor:YD]'
                                   WHEN SyncStatus = '3' THEN '[RowColor:Y4]'
                                   WHEN SyncStatus = '4' THEN '[RowColor:Y4]'
                                   WHEN SyncStatus = '5' THEN '[RowColor:Y4]'
                                   WHEN SyncStatus IN ( 99 ) THEN '[RowColor:YE]'
                              END ColorControlId, a.LGORT, a.ProductName
    FROM    DIPFGLot a ( NOLOCK )
    INNER JOIN MO b ( NOLOCK ) ON a.MOId = b.MOId -- b.MOName = a.MOName	
	LEFT JOIN dbo.DIPFGLotLog  d (NOLOCK) ON d.DIPFGLotSN = a.DIPFGLotSN
	  -- INNER JOIN dbo.SysUser c WITH(NOLOCK) ON c.UserName = a.Operator AND c.SiteId = @siteid
    WHERE   a.CreateDate >= GETDATE() - 600 AND ISNULL(StockType, '') IN ( 'DIP', 'DIPTEST', 'BJ' ) AND IsCancel = 0
    UNION
    SELECT  DIPFGLotId, DIPFGLotSN, a.SOName, a.MOName, LotQty, a.Factoryid AS '收货公司', a.LGORT,
            CAST(b.MOQtyRequired AS FLOAT) AS '工单数量', CAST(b.MOQtyDone AS FLOAT) AS '已入库数', a.MBLNR,
            CONVERT(VARCHAR(10), a.CreateDate, 120) AS 预入库日期, CONVERT(VARCHAR(10), a.CreateDate, 24) AS 预入库时间,
            CONVERT(VARCHAR(10), InDate, 120) AS 收货日期, CONVERT(VARCHAR(10), InDate, 24) AS 收货时间,
            SyncStatus = CASE SyncStatus
                           WHEN 7 THEN '未确认'
                           WHEN 9 THEN '已确认'
                           WHEN 0 THEN '预入库'
                           WHEN 1 THEN '已接收(MES)'
                           WHEN 2 THEN '已入库(SAP)'
                           WHEN 3 THEN '入库失败'
                           WHEN 19 THEN '交货失败'
                           WHEN 4 THEN '交货失败'
                           WHEN 5 THEN '入库中'
                           WHEN 99 THEN '出库完成'
                         END, CASE WHEN SyncStatus = '0' THEN '[RowColor:Y0]'
                                   WHEN SyncStatus = '1' THEN '[RowColor:Y0]'
                                   WHEN SyncStatus = '2' THEN '[RowColor:YD]'
                                   WHEN SyncStatus = '3' THEN '[RowColor:Y4]'
                                   WHEN SyncStatus = '4' THEN '[RowColor:Y4]'
                                   WHEN SyncStatus = '5' THEN '[RowColor:Y4]'
                                   WHEN SyncStatus IN ( 99 ) THEN '[RowColor:YE]'
                              END ColorControlId, a.LGORT, a.ProductName
    FROM    DIPFGLot a ( NOLOCK )
    INNER JOIN MO b ( NOLOCK ) ON a.MOId = b.MOId
    WHERE   a.MOName IN ( '001010748241', '001010737942', '001010762306', '001010790736', '001010832061', '001010748240', '001010737941', '001010762305', '001010885551' )
    ORDER BY 预入库日期 DESC;

    RETURN 0;
END;



