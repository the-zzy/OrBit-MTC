
-- =============================================
-- Author:		<administrator>
-- Create date: <09 17 2009  2:12PM>
-- Description:	为MOItemLot创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MOItemLotTreeView]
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
    DECLARE @maxlotsn NVARCHAR(80)= '';
    DECLARE @minlotsn NVARCHAR(80)= '';

	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView
    IF @I_ParentPKId <> ''
    BEGIN
  --      IF EXISTS(SELECT TOP 1 1 FROM mo WITH(NOLOCK) WHERE moid = @I_ParentPKId AND ISNULL(MODescription,'') ='')
		--BEGIN
		--   SELECT @maxlotsn = MAX(lotsn),@minlotsn = MIN(lotsn) FROM moitemlot WITH(NOLOCK) WHERE moid = @I_ParentPKId AND DeleteFlag <>'X'
		--   IF ISNULL(@maxlotsn,'') <> '' AND ISNULL(@minlotsn,'')<>'' AND LEN(@maxlotsn) = LEN(@minlotsn)
  --         UPDATE  mo SET MODescription = RTRIM(@maxlotsn) + ';' + RTRIM(@minlotsn)     WHERE moid = @I_ParentPKId
		      
		--end

        IF NOT EXISTS ( SELECT  1
                        FROM    MOItemLot WITH ( NOLOCK )
                        WHERE   MOId = @I_ParentPKId )
        BEGIN
            SELECT  a.MOItemLotId, a.MOId, a.MOItemTaskId, a.MOItemId, a.LotId, a.LotSN, d.WorkflowName,
                    c.SpecificationName, a.LotQty, a.PrintCount, CONVERT(CHAR, a.CreateDate, 120)
            FROM    MOItemLotST a WITH ( NOLOCK )
            LEFT JOIN Lot b WITH ( NOLOCK ) ON b.LotId = a.LotId
            LEFT JOIN dbo.SpecificationRoot c WITH ( NOLOCK ) ON c.DefaultSpecificationId = b.SpecificationId
            LEFT JOIN dbo.WorkflowRoot d WITH ( NOLOCK ) ON d.DefaultWorkflowId = b.WorkflowId
            WHERE   a.MOItemId = @I_ParentPKId AND a.DeleteFlag <> 'X'
            RETURN 0;
        END;
		 

        IF @I_PlugInCommand = 'MOSTL'
        BEGIN
            SELECT  a.MOItemLotId, a.MOId, a.MOItemTaskId, a.MOItemId, c.PalletSN, a.LotSN, a.MacNo AS '料号名称',
                    a.MacType AS '供应商', a.LotQty, a.PrintCount, a.StockStatus,
                    CONVERT(CHAR, a.CreateDate, 120) AS PrintDate
            FROM    MOItemLot a WITH ( NOLOCK )
            LEFT JOIN Lot b WITH ( NOLOCK ) ON b.LotId = a.LotId
            LEFT JOIN dbo.ShipPallet c WITH ( NOLOCK ) ON c.BoxSN = a.LotSN
            WHERE   a.MOId = @I_ParentPKId AND a.DeleteFlag <> 'X'

        END;
        ELSE
        BEGIN
            SELECT  a.MOItemLotId, a.MOId, a.MOItemTaskId, a.MOItemId, a.LotId, a.LotSN, d.WorkflowName,
                    c.SpecificationName, a.LotQty, a.PrintCount, CONVERT(CHAR, a.CreateDate, 120) AS CreateDate
            FROM    MOItemLot a WITH ( NOLOCK )
            LEFT JOIN Lot b WITH ( NOLOCK ) ON b.LotId = a.LotId
            LEFT JOIN dbo.SpecificationRoot c WITH ( NOLOCK ) ON c.DefaultSpecificationId = b.SpecificationId
            LEFT JOIN dbo.WorkflowRoot d WITH ( NOLOCK ) ON d.DefaultWorkflowId = b.WorkflowId
            WHERE   a.MOId = @I_ParentPKId AND a.DeleteFlag <> 'X';

        END;

        RETURN 0;
    END;

    IF @I_PKId <> ''
    BEGIN
        SELECT  a.MOItemLotId, a.MOId, a.MOItemTaskId, a.MOItemId, a.LotId, a.LotSN, d.WorkflowName, c.SpecificationName,
                a.LotQty, a.PrintCount, CONVERT(CHAR, a.CreateDate, 120)
        FROM    MOItemLot a WITH ( NOLOCK )
        LEFT JOIN Lot b WITH ( NOLOCK ) ON b.LotId = a.LotId
        LEFT JOIN dbo.SpecificationRoot c WITH ( NOLOCK ) ON c.DefaultSpecificationId = b.SpecificationId
        LEFT JOIN dbo.WorkflowRoot d WITH ( NOLOCK ) ON d.DefaultWorkflowId = b.WorkflowId
        WHERE   a.MOItemId = @I_PKId;

        RETURN 0;
    END;

	return 0
    SELECT  a.MOItemLotId, a.MOId, a.MOItemTaskId, a.MOItemId, a.LotId, a.LotSN, d.WorkflowName, c.SpecificationName,
            a.LotQty, a.PrintCount, a.CreateDate
    FROM    MOItemLot a WITH ( NOLOCK )
    LEFT JOIN Lot b WITH ( NOLOCK ) ON b.LotId = a.LotId
    LEFT JOIN dbo.SpecificationRoot c WITH ( NOLOCK ) ON c.DefaultSpecificationId = b.SpecificationId
    LEFT JOIN dbo.WorkflowRoot d WITH ( NOLOCK ) ON d.DefaultWorkflowId = b.WorkflowId
    WHERE   a.DeleteFlag <> 'X';


    RETURN 0;
END;






