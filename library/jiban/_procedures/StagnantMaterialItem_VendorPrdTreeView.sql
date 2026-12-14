-- =============================================
-- Author:		<HUALEI01>
-- Create date: <08  7 2020  3:48PM>
-- Description:	为AbnormalMaterialBillItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[StagnantMaterialItem_VendorPrdTreeView]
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
	
    IF @I_ParentPKId <> ''
    BEGIN
        SELECT  c.VendorName, c.VendorAbbr, b.prdname, b.ProductDescription,
				SUM(a.ExceptionHandlingQty) AS ExceptionHandlingQty
        FROM    AbnormalMaterialBillItem a
        INNER JOIN Product b (NOLOCK) ON b.ProductId = a.ProductID
		LEFT JOIN dbo.Vendor c ON c.VendorId = a.VendorId
        WHERE   AbnormalMaterialBillID = @I_ParentPKId
		GROUP BY c.VendorName, c.VendorAbbr, b.prdname, b.ProductDescription

        RETURN 0;
    END;

END;


