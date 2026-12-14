
/*

EXEC dbo.SMT_SRTA_OpenStockTreeView
    @I_ReturnMessage = N'' , -- nvarchar(max)
    @I_LanguageId = '' , -- char(1)
    @I_PlugInCommand = '' , -- varchar(5)
    @I_FiltCondition = N'' , -- nvarchar(max)
    @I_OrBitUserId = '' , -- char(12)
    @I_OrBitUserName = N'' , -- nvarchar(100)
    @I_ResourceId = '' , -- char(12)
    @I_ResourceName = N'' , -- nvarchar(100)
    @I_PKId = '' , -- char(12)
    @I_ParentPKId = 'SRTA000000RT' , -- char(12)
    @I_Parameter = N'' -- nvarchar(100)



*/

-- =============================================
-- Author:		<1001714>
-- Create date: <03  9 2021  7:33PM>
-- Description:	为SMT_SRTA_Schedule创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE  PROCEDURE [dbo].[SMT_SRTA_OpenStockTreeView]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_FiltCondition NVARCHAR(MAX) = '' ,	--过滤条件表达式
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKId CHAR(12) = '' ,				--主键
    @I_ParentPKId CHAR(36) = '' ,			--父级主键
    @I_Parameter NVARCHAR(100) = ''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView

    IF @I_ParentPKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN

        CREATE TABLE #TempOpenStockView
            (
              ProductName VARCHAR(100) ,
              PlanDate VARCHAR(20) ,
              PlanQty NUMERIC(18, 4)
            );	

        INSERT  INTO #TempOpenStockView ( ProductName, PlanDate, PlanQty )
                SELECT  ProductName, 'D' + CONVERT(VARCHAR(10), LeadTime, 112), OpenQty
                FROM    dbo.SMT_SRTA_OpenStock
                WHERE   SMT_SRTA_OpenStockId = @I_ParentPKId;

        DECLARE @StrSQLOpenStock VARCHAR(8000)= '';

        SELECT  @StrSQLOpenStock = @StrSQLOpenStock + ',' + PlanDate
        FROM    #TempOpenStockView
        GROUP BY PlanDate
        ORDER BY PlanDate ASC;
-- 变量多值赋值

        SET @StrSQLOpenStock = STUFF(@StrSQLOpenStock, 1, 1, '');
--去掉首个','


        SET @StrSQLOpenStock = ' SELECT  *
							FROM    (
									  SELECT    *
									  FROM      #TempOpenStockView PIVOT ( MAX(PlanQty) FOR PlanDate IN ( ' + @StrSQLOpenStock + ' ) ) a
									) t  
									ORDER BY ProductName ASC ';

        PRINT ( @StrSQLOpenStock );
        EXEC(@StrSQLOpenStock);

        DROP TABLE #TempOpenStockView;

        RETURN 0;
    END;

END;