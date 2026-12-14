
-- =============================================
-- Author:		<1001714>
-- Create date: <05 21 2020  7:57PM>
-- Description:	为SMTICBurnItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SMTICBurnItemTreeView]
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
   
    --SET @I_ParentPKId = 'ICBH000000VU'; 
 
	-- 2. 修正表变量的类型定义（避免隐式转换）
	DECLARE @SMTICBurnLabal TABLE (
		MOName NVARCHAR(50),
		ICProductName  NVARCHAR(50),          -- 原来写的 NVARCHAR(50)，与表定义不一致
		prdCodeNumber DECIMAL(18, 4),    -- 原来写的 INT，实际是 decimal(18,4)
		INDEX IDX_SMTICBurnLabal_MOName NONCLUSTERED (MOName),
		INDEX IDX_SMTICBurnLabal_ICProductName NONCLUSTERED (ICProductName)
	);


	
	INSERT INTO @SMTICBurnLabal (MOName, ICProductName, prdCodeNumber)
    SELECT a.MOName, a.ICProductName, SUM(prdCodeNumber) AS prdCodeNumber
    FROM dbo.SMTICBurnLabal a
    INNER JOIN dbo.MO b ON a.MOName = b.MOName
    WHERE a.CreateDate > DATEADD(MONTH, -12, GETDATE())
    GROUP BY a.MOName, a.ICProductName;
   

    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        SELECT  SMTICBurnItemId, a.SMTICBurnId,c.CustomerAbbr, a.CustModel AS '客户机型', p.prdname,
                p.ProductDescription, a.MOName, a.SOName, a.WorkcenterName
				--, a.LotQty
				,q.prdname AS ICProductName
				, a.SoftStatus, a.BurnType, a.SoftVer,a.SoftPath,a.MD51,a.MD52,a.CompileTime AS '编译时间',CAST(a.CreateDate AS DATETIME) CreateDate
				,CASE WHEN a.LableStatus=1 THEN '完成' ELSE '未完成' END  '标签当前状态',x.ItemQtyRequired,g.prdCodeNumber AS 'IC已合并数量'
        FROM    dbo.SMTICBurnItem a
        LEFT JOIN dbo.SO b ON b.SOName = a.SOName
        LEFT JOIN dbo.MO m ON m.MOName = a.MOName
        LEFT JOIN dbo.Product p ON p.ProductId = m.ProductId
        LEFT JOIN dbo.Product q ON q.ProductId = a.ICProductId
        LEFT JOIN dbo.Customer c ON c.CustomerId = b.CustomerId
		LEFT JOIN @SMTICBurnLabal g ON g.MOName = a.MOName AND g.ICProductName =q.prdname
		LEFT JOIN dbo.MOItem x WITH(NOLOCK,INDEX(IX_MOItem_MOId)) ON m.MOId=x.MOId AND a.ICProductId=x.ProductId
        WHERE   a.SMTICBurnItemId = @I_PKId ;
               
        RETURN 0;
    END;
    IF @I_ParentPKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        SELECT  SMTICBurnItemId, a.SMTICBurnId,c.CustomerAbbr, a.CustModel AS '客户机型', p.prdname,
                p.ProductDescription, a.MOName, a.SOName, a.RepeatRrder, fac.FactoryName, a.WorkcenterName
				--, a.LotQty
				,q.prdname AS ICProductName
				, a.SoftStatus, a.BurnType, a.SoftVer,a.SoftPath,a.MD51,a.MD52,a.CompileTime AS '编译时间',CAST(a.CreateDate AS DATETIME) CreateDate
				,CASE WHEN a.LableStatus=1 THEN '完成' ELSE '未完成' END  '标签当前状态',x.ItemQtyRequired,g.prdCodeNumber AS 'IC已合并数量'
        FROM    dbo.SMTICBurnItem a
        LEFT JOIN dbo.SO b ON b.SOName = a.SOName
        LEFT JOIN dbo.MO m ON m.MOName = a.MOName
        LEFT JOIN dbo.Factory fac ON fac.FactoryId = m.FactoryId
        LEFT JOIN dbo.Product p ON p.ProductId = m.ProductId
        LEFT JOIN dbo.Product q ON q.ProductId = a.ICProductId
        LEFT JOIN dbo.Customer c ON c.CustomerId = b.CustomerId
		LEFT JOIN @SMTICBurnLabal g ON g.MOName = a.MOName AND g.ICProductName =q.prdname
		LEFT JOIN dbo.MOItem x ON m.MOId=x.MOId AND a.ICProductId=x.ProductId
        WHERE   SMTICBurnId = @I_ParentPKId --AND ISNULL(x.ItemQtyRequired, 0) > 0 
        AND a.CreateDate > DATEADD(MONTH, -12, GETDATE())
		ORDER BY a.CreateDate DESC
		
        RETURN 0;
    END;
			
			--向前台返回所有的数据时执行
    SELECT  SMTICBurnItemId, a.SMTICBurnId,c.CustomerAbbr, a.CustModel AS '客户机型', p.prdname,
                p.ProductDescription, a.MOName, a.SOName, a.WorkcenterName
				--, a.LotQty
				,q.prdname AS ICProductName
				, a.SoftStatus, a.BurnType, a.SoftVer,a.SoftPath,a.MD51,a.MD52,a.CompileTime AS '编译时间',CAST(a.CreateDate AS DATETIME) CreateDate
				,CASE WHEN a.LableStatus=1 THEN '完成' ELSE '未完成' END  '标签当前状态',x.ItemQtyRequired,g.prdCodeNumber AS 'IC已合并数量'
        FROM    dbo.SMTICBurnItem a
        LEFT JOIN dbo.SO b ON b.SOName = a.SOName
        LEFT JOIN dbo.MO m ON m.MOName = a.MOName
        LEFT JOIN dbo.Product p ON p.ProductId = m.ProductId
        LEFT JOIN dbo.Product q ON q.ProductId = a.ICProductId
        LEFT JOIN dbo.Customer c ON c.CustomerId = b.CustomerId
		LEFT JOIN @SMTICBurnLabal g ON g.MOName = a.MOName AND g.ICProductName =q.prdname
		LEFT JOIN dbo.MOItem x ON m.MOId=x.MOId AND a.ICProductId=x.ProductId
        WHERE   a.CreateDate > DATEADD(MONTH, -12, GETDATE())
		ORDER BY a.CreateDate DESC
	
    RETURN 0;
END;










