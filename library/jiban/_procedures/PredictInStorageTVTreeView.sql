
-- =============================================
-- Author:		<Andraw>
-- Create date: <11 10 2016 10:51PM>
-- Description:	为PredictInStorage创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[PredictInStorageTVTreeView]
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
	DECLARE @StartDate DATETIME = GETDATE() -150
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView

	--if CAST(SERVERPROPERTY('MachineName') as varchar)<>(select top 1 ParameterValue from SysParameter where ParameterName='[Report Server]')
	--begin
	--	set @I_ReturnMessage='ServerMessage:当前为生产服务器，查询报表请转到报表服务器.'
	--	return -1
	--END

    --SELECT DISTINCT
    --        PredictInStorageId, '1' AS AffirmResult,ExecStatus
    --INTO    #TempPredictInStorageAll
    --FROM    dbo.Interface_MOInStorage WITH ( NOLOCK )
    --WHERE   CreateDate >=@StartDate;

    --SELECT  PredictInStorageId, COUNT(DISTINCT ExecStatus) StatusTimes
    --INTO    #TempPredictInStorageFail
    --FROM    dbo.Interface_MOInStorage WITH ( NOLOCK )
    ----WHERE   CreateDate > DATEADD(DAY, -150, GETDATE())
    --GROUP BY PredictInStorageId
    --HAVING  COUNT(DISTINCT ExecStatus) > 1
    --ORDER BY PredictInStorageId;

    --UPDATE  a
    --SET     a.AffirmResult = '2'
    --FROM    #TempPredictInStorageAll a
    --INNER JOIN #TempPredictInStorageFail b ON b.PredictInStorageId = a.PredictInStorageId;
   
	SELECT    PredictInStorageid,MIN(AffirmResult) AffirmResult INTO #presto FROM dbo.PredictInStorageItemPalletSN WHERE CreateDate>= GETDATE() -5 GROUP BY PredictInStorageId
	UPDATE  a SET a.AffirmResult = b.AffirmResult   FROM PredictInStorage a 
	   INNER JOIN #presto b ON b.PredictInStorageId = a.PredictInStorageId
   DROP TABLE #presto
      UPDATE a SET a.ExecStatus =b.ExecStatus  FROM PredictInStorage a
	       INNER JOIN dbo.Interface_MOInStorage b ON b.PredictInStorageId = a.PredictInStorageId AND b.ExecStatus = '2'
	  UPDATE a SET a.ExecStatus =b.ExecStatus  FROM PredictInStorage a
	       INNER JOIN (SELECT t1.PredictInStorageId,MAX(t2.ExecStatus) AS ExecStatus   FROM  dbo.PredictInStorage t1 
		                  INNER  JOIN dbo.Interface_MOInStorage t2 ON t2.PredictInStorageId= t1.PredictInStorageId 
						  WHERE ISNULL(t1.ExecStatus,0) = 0 GROUP BY t1.PredictInStorageId) b      ON b.PredictInStorageId = a.PredictInStorageId 
		   WHERE ISNULL(a.ExecStatus,0) IN(0,2)
	
    IF @I_PlugInCommand = 'TPIG'
    BEGIN
        SELECT  TA.PredictInStorageId, TA.PredictInStorageDate, TA.SOName AS SOName,
                CASE WHEN Ta.AffirmResult = '1' THEN '已确认'
                     WHEN Ta.AffirmResult = '2' THEN '部分确认'
                     ELSE '未确认'
                END AffirmResult, ISNULL(TD.PredictInStorageQty, 0) AS PredictInStorageQty,
                Product.prdname AS Productname, Site.SiteName, CASE WHEN Ta.AffirmResult = '1' THEN '[RowColor:YDZ]'
                                                                    ELSE '[RowColor:Y4Z]'
                                                               END ColorControlId, TA.CheckDesc
        FROM    PredictInStorage TA WITH ( NOLOCK )
        LEFT JOIN Product WITH ( NOLOCK ) ON Product.ProductId = TA.ProductId
		--left join ProductRoot with(nolock) on ProductRoot.ProductRootId=Product.ProductRootId
        LEFT JOIN Site WITH ( NOLOCK ) ON Site.SiteId = TA.SiteId
        LEFT JOIN Site_User S WITH ( NOLOCK ) ON Site.SiteId = S.SiteId AND S.UserId = @I_OrBitUserId
       -- LEFT JOIN #TempPredictInStorageAll T2 ON T2.PredictInStorageId = TA.PredictInStorageId
        LEFT JOIN (
                    SELECT  SUM(ISNULL(TC.CurrentQty, 0)) AS PredictInStorageQty, TC.PredictInStorageId
                    FROM    PredictInStorageItemPalletSN TC WITH ( NOLOCK )
                    WHERE   TC.IsCancel = 0 AND TC.CreateDate >= @StartDate
                    GROUP BY TC.PredictInStorageId
                  ) TD ON TD.PredictInStorageId = TA.PredictInStorageId
        WHERE   TA.FactoryName = 1000 AND  TA.CreateDate >= @StartDate  -- OR T2.AffirmResult = '0'
                                             --增加条件，只查询前10天或未确认数据
        ORDER BY TA.CreateDate DESC;
    END;

    IF @I_PlugInCommand = 'TPIGA'
    BEGIN
        SELECT  TA.PredictInStorageId, TA.PredictInStorageDate, TA.SOName AS SOName,
                CASE WHEN Ta.AffirmResult = '1' THEN '已确认'
                     WHEN Ta.AffirmResult = '2' THEN '部分确认'
                     ELSE '未确认'
                END AffirmResult,
				CASE WHEN Ta.ExecStatus = 1 THEN '成功' WHEN ta.ExecStatus = 2 THEN '失败' ELSE '未同步' END AS 'SAP回写状态',
				ISNULL(TD.PredictInStorageQty, 0) AS PredictInStorageQty,
                Product.prdname AS productname, Site.SiteName,
				
				CASE WHEN Ta.AffirmResult = '1' AND ExecStatus = 1 THEN '[RowColor:YDZ]'
                                                                    ELSE '[RowColor:Y4Z]'
                                                               END ColorControlId, TA.CheckDesc
			 
        FROM    PredictInStorage TA WITH ( NOLOCK )
        LEFT JOIN Product WITH ( NOLOCK ) ON Product.ProductId = TA.ProductId
		--left join ProductRoot with(nolock) on ProductRoot.ProductRootId=Product.ProductRootId
        LEFT JOIN Site WITH ( NOLOCK ) ON Site.SiteId = TA.SiteId
       -- LEFT JOIN Site_User S WITH ( NOLOCK ) ON Site.SiteId = S.SiteId AND S.UserId = @I_OrBitUserId
       -- LEFT JOIN #TempPredictInStorageAll T2 ON T2.PredictInStorageId = TA.PredictInStorageId
        LEFT JOIN (
                    SELECT  SUM(ISNULL(TC.CurrentQty, 0)) AS PredictInStorageQty, TC.PredictInStorageId
                    FROM    PredictInStorageItemPalletSN TC WITH ( NOLOCK )
                    WHERE   TC.IsCancel = 0
                    GROUP BY TC.PredictInStorageId
                  ) TD ON TD.PredictInStorageId = TA.PredictInStorageId
        WHERE   TA.FactoryName IN ('1000', '1050') AND ta.CreateDate >=  GETDATE() - 30---@StartDate
        ORDER BY TA.CreateDate DESC;
    END;

    IF OBJECT_ID('tempdb..#TempPredictInStorageAll') IS NOT NULL
        DROP TABLE #TempPredictInStorageAll;
    IF OBJECT_ID('tempdb..#TempPredictInStorageFail') IS NOT NULL
        DROP TABLE #TempPredictInStorageFail;

    RETURN 0;
END;




