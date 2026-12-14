
-- =============================================
-- Author:		<administrator>
-- Create date: <07 23 2009  1:01PM>
-- Description:	为PO创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- alter table factory add Origin varchar(10)
--UPDATE factory SET origin = 'TV' WHERE FactoryName IN('1000','9000')
-- =============================================
CREATE PROCEDURE [dbo].[POFor471TreeView]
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
	   
    IF @I_PKId <> ''
    BEGIN
        SELECT  PO.POId, PO.POName, PO.POStatus + IIF(ISNULL(PO.PKBAR, '') = 'X', '', '(不可退货)') AS POStatus, PO.CreateDate
        FROM    PO WITH ( NOLOCK )
        LEFT JOIN Vendor WITH ( NOLOCK ) ON PO.VendorId = Vendor.VendorId
        INNER JOIN Factory WITH ( NOLOCK ) ON Factory.FactoryId = PO.FactoryId AND Factory.IsActivity = 1
        WHERE   PO.POId = @I_PKId AND PO.ModifyDate >= GETDATE() - 60
        ORDER BY PO.POName DESC;

        RETURN 0;
    END;

	
    SELECT  PO.POId, PO.POName, PO.POStatus + IIF(ISNULL(PO.PKBAR, '') = 'X', '', '(不可退货)') AS POStatus, Vendor.VendorName + ' ' + Vendor.VendorAbbr AS VendorName,
    	CASE WHEN VendorMatMove.DocStatus IS NULL THEN '未开始' 
    		 WHEN VendorMatMove.DocStatus = '50' THEN '退货完成'
    		 ELSE '退货中' END AS '状态', PO.CreateDate
    FROM    PO WITH ( NOLOCK )
    LEFT JOIN Vendor_User WITH ( NOLOCK ) ON PO.VendorId = Vendor_User.VendorId
    INNER JOIN Vendor WITH ( NOLOCK ) ON PO.VendorId = Vendor.VendorId
    INNER JOIN Factory WITH ( NOLOCK ) ON Factory.FactoryId = PO.FactoryId AND Factory.IsActivity = 1
    LEFT JOIN VendorMatMove WITH (NOLOCK) ON PO.POName = VendorMatMove.MatMoveName
    WHERE LEFT(POName, 3) = '471'
    AND Factory.FactoryName IN ('1000', '1010', '1050','5070')
    AND (PO.CreateDate > DATEADD(MONTH, -12, GETDATE()) OR PO.ModifyDate > DATEADD(MONTH, -1, GETDATE()))
    AND PO.CreateUserId IN ('NewSRM', 'QQT01')
    AND PO.POName NOT IN ('4710047163', '4710051482')
    ORDER BY PO.CreateDate DESC;


    RETURN 0;
		
END;

