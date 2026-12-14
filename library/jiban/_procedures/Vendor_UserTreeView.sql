

-- =============================================
-- Author:		<administrator>
-- Create date: <07 22 2009  7:33PM>
-- Description:	为Vendor_User创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[Vendor_UserTreeView]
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
        SELECT TOP ( 100 ) PERCENT
                dbo.Vendor_User.Vendor_UserId, dbo.Vendor_User.UserId, dbo.SysUser.UserName, dbo.SysUser.UserDescription,
                dbo.SysUser.Duties
        FROM    dbo.Vendor_User
        INNER JOIN dbo.SysUser ON dbo.Vendor_User.UserId = dbo.SysUser.UserId
        WHERE   ( dbo.Vendor_User.VendorId = @I_ParentPKId )
        ORDER BY dbo.SysUser.UserName; 
        RETURN 0;
    END;

    IF @I_PKId <> ''
    BEGIN
        SELECT TOP ( 100 ) PERCENT
                dbo.Vendor_User.Vendor_UserId, dbo.Vendor_User.UserId, dbo.SysUser.UserName, dbo.SysUser.UserDescription,
                dbo.SysUser.Duties
        FROM    dbo.Vendor_User
        INNER JOIN dbo.SysUser ON dbo.Vendor_User.UserId = dbo.SysUser.UserId
        WHERE   ( dbo.Vendor_User.Vendor_UserId = @I_PKId );			
        RETURN 0;
    END;

    SELECT  *
    FROM    Vendor_User;
    RETURN 0;
END;

