
-- =============================================
-- Author:		<1001570>
-- Create date: <2020-12-07>
-- Description:	打印货架条码
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[PrintCellNameStable_DoMethod]
    @I_Sender NVARCHAR(200) = '' ,                    --客户端执行按钮
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,      --返回的信息,支持多语言
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT , --向客户端报告引起冲突的字段
    @I_LanguageId CHAR(1) = '1' ,                     --客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,                --插件命令
    @I_FiltCondition NVARCHAR(MAX) = '' ,             --过滤条件表达式
    @I_OrBitUserId CHAR(12) = '' ,                    --用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,             --用户名
    @I_ResourceId CHAR(12) = '' ,                     --资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,              --资源名
    @I_PKId CHAR(12) = '' ,                           --主键
    @I_ParentPKId CHAR(12) = '' ,                     --父级主键
    @I_Parameter NVARCHAR(MAX) = '' ,                   --插件参数
--以上变量为服务固定接口参数，必须在每一个过程中实现。
    @StartCellName NVARCHAR(50) = '' ,
    @EndCellName NVARCHAR(50) = ''

--用户变量结束
AS
BEGIN
    -- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
    --执行SaveData,注意：以下过程必须根据业务的需求进行调整
    --如果您不了解SaveData过程如何编写，请参考我们提供的示例_SampleProjectSaveData

    IF @I_Sender = 'OutputExcel'
    BEGIN
		
        SELECT  CASE WHEN ISNULL(CHARINDEX('_', a.CellName) - 1, '') > 0
                     THEN LEFT(a.CellName, CHARINDEX('_', a.CellName) - 1)
                     ELSE a.CellName
                END AS CellNameMain, a.CellName, b.ItemNumber, d.prdname, CAST(a.IsSingleProduct AS INT) AS IsSingleProduct, a.WHPerson
        FROM    dbo.Cell a WITH ( NOLOCK )
        LEFT JOIN LightControlItem b WITH ( NOLOCK ) ON b.LightControlItemId = a.LightControlItemId
        LEFT JOIN dbo.Cell_Product c WITH ( NOLOCK ) ON c.CellId = a.CellId
        LEFT JOIN dbo.Product d WITH ( NOLOCK ) ON d.ProductId = c.ProductId
        WHERE   IsMobileCell <> 1;

        RETURN 0;
    END;

	--获取登陆用户的工厂和部门
    DECLARE @FactoryId CHAR(12) ,
        @DivisionId CHAR(12);
    SELECT  @FactoryId = FactoryId, @DivisionId = DivisionId
    FROM    SysUser
    WHERE   UserId = @I_OrBitUserId;

    IF EXISTS ( SELECT  1
                FROM    Cell
                WHERE   CellName >= @StartCellName AND CellName <= @EndCellName AND ISNULL(IsMobileCell, '') = 1 )
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:条码中有非货架条码，请检查!';
        RETURN -1;
    END;
    IF CHARINDEX('AGV',@StartCellName) > 1
	BEGIN
      SELECT  CellName AS Lotsn, LEFT(CellName,8) AS CellName,
           SUBSTRING(RIGHT(CellName,LEN(CellName)-8),1,3) +'_'+ SUBSTRING(RIGHT(CellName,LEN(CellName)-8),4,2) + '_'+ SUBSTRING(RIGHT(CellName,LEN(CellName)-8),6,2) AS LOCATION
        FROM    Cell  ---WHERE LEFT(CellName,7) ='1#2FAGV'
        WHERE   CellName >= @StartCellName AND CellName <= @EndCellName; 
	END
    ELSE
    begin
        SELECT  CellName AS Lotsn, dbo.ConvertStrToClumn(CellName, '/', 1) AS CellName,
            dbo.ConvertStrToClumn(CellName, '/', 2) AS LOCATION
        FROM    Cell
        WHERE   CellName >= @StartCellName AND CellName <= @EndCellName; 
	end
    SET @I_ReturnMessage = 'ServerMessage:打印完成!';
    RETURN 0;

END;

-- SELECT  CellName AS Lotsn, LEFT(CellName,8) AS CellName,
--           SUBSTRING(RIGHT(CellName,LEN(CellName)-8),1,3) +'_'+ SUBSTRING(RIGHT(CellName,LEN(CellName)-8),4,2) + '_'+ SUBSTRING(RIGHT(CellName,LEN(CellName)-8),6,2) AS LOCATION
--        FROM    Cell  ---WHERE LEFT(CellName,7) ='1#2FAGV'
--        WHERE   CellName >= '1#2FAGVA0010501' AND CellName <= '1#2FAGVA0010506'; 

--SELECT * FROM CELL 