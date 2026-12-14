
-- =============================================
-- Author:		<Billy>
-- Create date: <2019.03.02>
-- Description:	为BinKeyManager创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[BinKeyManagerTreeView]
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

    IF @I_PKId <> ''
    BEGIN
        SELECT  BinKeyId, Region, KeyName, b.UserCodeDescription AS  KeyDesc, Device, Product, Brand, Manufacturer,
        	Model, KeyFileName, MD5Code,
                CASE IsUse
                  WHEN 0 THEN '未使用'
                  WHEN 1 THEN '已使用'
                  WHEN 2 THEN '占用中'
                END AS IsUse, UseOperator, UseDateTime, LotSN, IsCancel, Operator, a.CreateDate
        FROM    BinKey a WITH ( NOLOCK )
        INNER JOIN dbo.UserCode b ON a.KeyName = b.UserCodeName
        WHERE   BinKeyId = @I_PKId;

        RETURN 0;
    END;

    IF ISNULL(@I_OrBitUserId, '') IN ( 'SUR1000003FP', 'SUR1000003FR', 'SUR1000004LJ' ) -- 田重庆,江诚
    BEGIN 
        SELECT  BinKeyId, OrderName, CustName, KeyName, b.UserCodeDescription AS  KeyDesc, Device, Product, Brand, Manufacturer, Model,
                KeyFileName, MD5Code, CASE IsUse
                               WHEN 0 THEN '未使用'
                               WHEN 1 THEN '已使用'
                               WHEN 2 THEN '占用中'
                             END AS IsUse, LotSN, IsCancel, Operator,GroupFlat, FolderName, a.CreateDate
        FROM    BinKey a WITH ( NOLOCK )
        INNER JOIN dbo.UserCode b ON a.KeyName = b.UserCodeName
        WHERE   a.CreateDate >= DATEADD(DAY, -6, GETDATE()) AND DivisionType = 'TV' AND IsUse <> 0
        ORDER BY a.CreateDate DESC 


     RETURN 0;
    END;
    ELSE
    BEGIN 

        SELECT  BinKeyId, Region, KeyName, b.UserCodeDescription AS  KeyDesc, Device, Product, Brand, Manufacturer, 
        Model, KeyFileName, MD5Code,
                CASE IsUse
                  WHEN 0 THEN '未使用'
                  WHEN 1 THEN '已使用'
                  WHEN 2 THEN '占用中'
                END AS IsUse,LotSN, IsCancel, Operator, a.CreateDate
        FROM    BinKey a WITH ( NOLOCK )
        INNER JOIN dbo.UserCode b ON a.KeyName = b.UserCodeName
        WHERE   a.CreateDate >= DATEADD(DAY, -6, GETDATE()) AND DivisionType = 'DIP' AND IsUse <> 0
        ORDER BY a.CreateDate DESC 

        RETURN 0;
    END; 
   
    RETURN 0;
END;


