-- =============================================
-- Author:		<MTC m.h.y>
-- Create date: <2008.8.8>
-- Description:	<获取ProductRoot导航树>
-- Rev: 10.00
-- =============================================
CREATE PROCEDURE dbo.ProductRootinvTreeView
    @I_PlugInCommand VARCHAR(5) = '' ,			--插件命令
    @I_OrBitUserId CHAR(12) = '' ,				--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,		--用户名
    @I_ResourceId CHAR(12) = '' ,			--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,		--资源名
    @I_FiltCondition NVARCHAR(MAX) = '' ,	--过滤条件表达式
    @I_PKId CHAR(12) = '' ,					--主键
    @I_ParentPKId CHAR(12) = '' ,				--用于过滤的上级主键
    @I_Parameter NVARCHAR(100) = ''			--插件参数
--以上变量为服务固定参数，必须在每一个TreeView过程中进行定义。>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    IF @I_PKId <> ''
    BEGIN
        SELECT  ProductId, ProductRootId, prdname AS ProductName
        FROM    Product
        WHERE   ProductId = @I_PKId;
        RETURN 0;
    END;

    IF @I_OrBitUserName LIKE 'CK%' OR @I_OrBitUserName IN ( '1002731', '1002877', '1001714', '2061399','1002950', '1002873' ,'8083926','2061399','1003153','1003076')
    BEGIN
        SELECT  ProductId, ProductRootId, prdname AS ProductName
        FROM    Product
        WHERE   prdname NOT LIKE '7%'
        AND LEFT(prdname,2) NOT IN('KG','KV') 
		UNION
		SELECT  ProductId, ProductRootId, prdname AS ProductName
        FROM    Product
        WHERE   prdname ='797LDPCL00LMG00F0B'
        ORDER BY ProductName;
    END;
    IF LEFT(@I_OrBitUserName, 2) IN ( 'GC', 'SC', 'YF' )
    BEGIN
        SELECT  ProductId, ProductRootId, prdname AS ProductName
        FROM    Product
        WHERE   prdname LIKE '5%'
        ORDER BY ProductName;
    END;
	 
    RETURN 0;

END;


