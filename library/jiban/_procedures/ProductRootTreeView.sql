


-- =============================================
-- Author:		<OBit Team >
-- Create date: <2008.8.8>
-- Description:	<获取ProductRoot导航树>
-- Rev: 10.00
-- =============================================
CREATE PROCEDURE [dbo].[ProductRootTreeView]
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
        FROM    dbo.Product
        WHERE   ProductId = @I_PKId
        ORDER BY ProductName;

        RETURN 0;
    END;
	
    IF @I_PlugInCommand = 'PROD2'
    BEGIN
        SELECT  a.ProductId AS ProductId, a.ProductRootId, a.prdname AS ProductName
        FROM    Product a
        INNER JOIN UserCode b ON b.UserCodeId = a.ProductTypeId
        WHERE   a.prdname LIKE '[5^7]%' AND b.UserCodeName IN ( 'Z101', 'Z102', 'Z103', 'Z104', 'Z201', 'Z303' )
        UNION
        SELECT  a.ProductId, a.ProductRootId, a.prdname AS ProductName
        FROM    Product a
        WHERE   a.prdname = '513C8521S01'
        ORDER BY ProductName;
        RETURN 0;
    END;

    SELECT  a.ProductId, a.ProductRootId, a.prdname AS ProductName
    FROM    Product a
    INNER JOIN UserCode b ON b.UserCodeId = a.ProductTypeId
    WHERE   b.UserCodeName IN ( 'Z101', 'Z102', 'Z103', 'Z104', 'Z201', 'Z303', 'Z305' )
    UNION
    SELECT  a.ProductId, a.ProductRootId, a.prdname AS ProductName
    FROM    Product a
    WHERE   a.prdname = '513C8521S01'
    ORDER BY ProductName;

    RETURN 0;
	
END;

