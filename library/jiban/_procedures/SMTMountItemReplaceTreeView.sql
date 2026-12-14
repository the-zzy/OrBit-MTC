

-- =============================================
-- Author:		<benson>
-- Create date: <06  3 2015  9:26AM>
-- Description:	为SMTMountItemReplace创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SMTMountItemReplaceTreeView]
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

    IF @I_ParentPKId <> ''
    BEGIN
        SELECT  a.SMTMountItemReplaceId, a.SMTMountItemId, a.ProductId, b.prdname AS MaterialName, a.IsProtect,
                b.ProductDescription AS MaterialDescription, d.UserName AS ModifyUserName, a.ModifyDate,
                ISNULL(c.ProductTypeName, '') AS ProductTypeName
        FROM    SMTMountItemReplace a
        INNER JOIN Product b ON b.ProductId = a.ProductId
        LEFT JOIN ProductTypeSTD c ON c.ProductTypeSTDID = b.ProductTypeSTDID
        LEFT JOIN SysUser d ON d.UserId = a.ModifyUserId
        WHERE   a.SMTMountItemId = @I_ParentPKId;

        RETURN 0;
    END;

    IF @I_PKId <> ''
    BEGIN
        SELECT  SMTMountItemReplaceId, SMTMountItemId, SMTMountItemReplace.ProductId,
                ProductRoot.ProductName AS MaterialName, SMTMountItemReplace.IsProtect,
                Product.ProductDescription AS MaterialDescription, SysUser.UserName AS ModifyUserName,
                SMTMountItemReplace.ModifyDate
        FROM    SMTMountItemReplace
        INNER JOIN Product ON Product.ProductId = SMTMountItemReplace.ProductId
        INNER JOIN ProductRoot ON ProductRoot.ProductRootId = Product.ProductRootId
        LEFT JOIN SysUser ON SysUser.UserId = SMTMountItemReplace.ModifyUserId
        WHERE   SMTMountItemReplace.SMTMountItemReplaceId = @I_PKId;

        RETURN 0;
    END;

    SELECT  SMTMountItemReplaceId, SMTMountItemId, SMTMountItemReplace.ProductId,
            ProductRoot.ProductName AS MaterialName, SMTMountItemReplace.IsProtect,
            Product.ProductDescription AS MaterialDescription, SysUser.UserName AS ModifyUserName,
            SMTMountItemReplace.ModifyDate
    FROM    SMTMountItemReplace
    INNER JOIN Product ON Product.ProductId = SMTMountItemReplace.ProductId
    INNER JOIN ProductRoot ON ProductRoot.ProductRootId = Product.ProductRootId
    LEFT JOIN SysUser ON SysUser.UserId = SMTMountItemReplace.ModifyUserId;

    RETURN 0;
END;




