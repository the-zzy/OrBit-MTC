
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
CREATE PROCEDURE [dbo].[POTreeView]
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

	--RETURN 

    DECLARE @IsVendorUser BIT= 0;
    DECLARE @IsAdmini BIT= 0;
    DECLARE @Divisininid VARCHAR(12)= '';
	--DECLARE @Divisonid VARCHAR(12)

	--SELECT * FROM dbo.SysUser WHERE UserName ='YF1002'
	--是否供应商用户
    SELECT  @IsVendorUser = IsVendorUser, @IsAdmini = IsAdmin, @Divisininid = DivisionId
    FROM    SysUser
    WHERE   UserId = @I_OrBitUserId;  

	--SELECT * FROM dbo.SysUser 
	--SELECT * FROM dbo.SysUser WHERE UserName ='ck1001'

	--create table #temp001(
	--	POId char(12)
	--)

    IF @Divisininid IN ( 'DIV10000000T', 'DIV100000005' )
        SET @IsAdmini = 1;
    IF @I_OrBitUserName = 'YF1002'
        SET @IsAdmini = 1;

    IF EXISTS ( SELECT TOP 1
                        1
                FROM    dbo.User_Vendor
                WHERE   UserId = @I_OrBitUserId )
    BEGIN
        SET @Divisininid = 'DIV100000011';
    END;

	--SELECT * FROM dbo.SysUser WHERE UserName ='ck1001'
    --INSERT  INTO dbo.Activerpo ( PoID )
    --        SELECT DISTINCT
    --                a.POId
    --        FROM    PO a
    --        INNER JOIN POItem b ON b.POId = a.POId
    --        LEFT JOIN dbo.Activerpo c ON c.PoID = a.POId
    --        WHERE   a.ModifyDate >= GETDATE() - 360 AND b.POItemStatus = '交货未完成' AND c.PoID IS NULL;
	   
    IF @I_PKId <> ''
    BEGIN
		--insert into #temp001
		--SELECT DISTINCT poid FROM dbo.POItem WITH(NOLOCK) WHERE POItemStatus ='交货未完成' 

        IF @IsVendorUser = 1
        BEGIN
            SELECT  PO.POId, PO.POName, PO.POStatus, PO.CreateDate
            FROM    PO -- INNER JOIN #temp01 pitem ON pitem.PoID = PO.POId
            INNER JOIN Vendor ON PO.VendorId = Vendor.VendorId
            LEFT JOIN Vendor_User ON Vendor.VendorId = Vendor_User.VendorId
            INNER JOIN Factory ON Factory.FactoryId = PO.FactoryId AND Factory.IsActivity = 1
            WHERE   PO.POId = @I_PKId AND UserId = @I_OrBitUserId
            ORDER BY PO.POName DESC;

			--drop table #temp001

            RETURN 0;
        END;

        SELECT  PO.POId, PO.POName, PO.POStatus, PO.CreateDate
        FROM    PO WITH ( NOLOCK )
        LEFT JOIN Vendor WITH ( NOLOCK ) ON PO.VendorId = Vendor.VendorId
        INNER JOIN Factory WITH ( NOLOCK ) ON Factory.FactoryId = PO.FactoryId AND Factory.IsActivity = 1
        WHERE   PO.POId = @I_PKId AND PO.ModifyDate >= GETDATE() - 60
        ORDER BY PO.POName DESC;

		--drop table #temp001

        RETURN 0;
    END;

    IF @I_PlugInCommand = 'POLD'
    BEGIN
		
        SELECT  PO.POId, PO.POName, PO.POStatus, Vendor.VendorName + ' ' + Vendor.VendorAbbr AS VendorName
        FROM    PO --  INNER JOIN #temp001 pitem ON pitem.PoID = PO.POId
        INNER JOIN Vendor ON PO.VendorId = Vendor.VendorId
        LEFT JOIN UserCode ON UserCode.UserCodeId = PO.POTypeId AND UserCode.ParentUserCodeId = 'URC1000000Q7'
        INNER JOIN Factory ON Factory.FactoryId = PO.FactoryId AND Factory.IsActivity = 1
        WHERE   UserCode.UserCodeName IN ( 'Z001', 'Z002', 'Z003', 'Z019', 'Z020', 'Z021', 'Z004', 'Z016' ) AND PO.VendorId IN (
                'VEN1000006AJ', 'VEN100000C9B', 'VEN100000EVB', 'VEN100000OSK', 'VEN100000YKH' ) AND PO.ModifyDate >= GETDATE() - 360
        ORDER BY PO.CreateDate DESC;

		--drop table #temp001

        RETURN 0;
    END;

    IF @Divisininid = 'DIV100000011'
    BEGIN

        SELECT  a.POId, a.POName, b.VendorAbbr, a.POStatus, a.CreateDate, c.FactoryName
        FROM    PO a WITH ( NOLOCK )
        INNER JOIN User_Vendor b WITH ( NOLOCK ) ON b.Vendorid = a.VendorId
        LEFT JOIN dbo.Factory c WITH ( NOLOCK ) ON c.FactoryId = a.FactoryId
        WHERE   b.UserId = @I_OrBitUserId
		AND POName NOT LIKE 'XM%'
        ORDER BY a.POName DESC;

		--drop table #temp001

        RETURN 0;
    END;
	
    IF @IsVendorUser = 1
    BEGIN
	
        SELECT  PO.POId, PO.POName, PO.POStatus, PO.CreateDate
        FROM    PO WITH ( NOLOCK )
        LEFT JOIN Vendor WITH ( NOLOCK ) ON PO.VendorId = Vendor.VendorId
        LEFT JOIN Vendor_User WITH ( NOLOCK ) ON Vendor.VendorId = Vendor_User.VendorId
        INNER JOIN Factory WITH ( NOLOCK ) ON Factory.FactoryId = PO.FactoryId AND Factory.IsActivity = 1
        WHERE   UserId = @I_OrBitUserId
		AND POName NOT LIKE 'XM%'
        ORDER BY PO.POName DESC;

		--drop table #temp001

        RETURN 0;
    END;
     
    IF @IsAdmini = 1
    BEGIN
        SELECT  PO.POId, PO.POName, PO.POStatus, Vendor.VendorName + ' ' + Vendor.VendorAbbr AS VendorName
        FROM    PO WITH ( NOLOCK )
        INNER JOIN Vendor WITH ( NOLOCK ) ON PO.VendorId = Vendor.VendorId
     --   INNER JOIN UserCode WITH ( NOLOCK ) ON UserCode.UserCodeId = PO.POTypeId AND UserCode.ParentUserCodeId = 'URC1000000Q7'
        WHERE   PO.ModifyDate >= GETDATE() - 360
		AND POName NOT LIKE 'XM%'
        ORDER BY PO.CreateDate DESC; 

	--	drop table #temp001


        RETURN 0;

    END;

	
    SELECT  PO.POId, PO.POName, PO.POStatus, Vendor.VendorName + ' ' + Vendor.VendorAbbr AS VendorName
    FROM    PO WITH ( NOLOCK )
    LEFT JOIN Vendor_User WITH ( NOLOCK ) ON PO.VendorId = Vendor_User.VendorId
    INNER JOIN Vendor WITH ( NOLOCK ) ON PO.VendorId = Vendor.VendorId
    INNER JOIN UserCode WITH ( NOLOCK ) ON UserCode.UserCodeId = PO.POTypeId AND UserCode.ParentUserCodeId = 'URC1000000Q7'
    INNER JOIN Factory WITH ( NOLOCK ) ON Factory.FactoryId = PO.FactoryId AND Factory.IsActivity = 1
    WHERE   UserCode.UserCodeName IN ( 'Z001', 'Z002', 'Z003', 'Z019', 'Z020', 'Z021', 'Z004', 'Z016' ) AND PO.ModifyDate >= GETDATE() - 60
	AND POName NOT LIKE 'XM%'
    ORDER BY PO.CreateDate DESC;

	--drop table #temp001

    RETURN 0;
		
END;

--SELECT * FROM po WHERE poname ='4500575490'
--SELECT * FROM dbo.UserCode WHERE UserCodeId ='URC1000000QN'

--		--SELECT * FROM dbo.SysUser WHERE UserName ='CG1045'

--		--SELECT * FROM PO WHERE PONAME ='4500576814'
--		--SELECT * FROM dbo.Vendor WHERE VENDORID ='VEN1000001FK'

--		 SELECT  a.POId, a.POName, b.VendorAbbr, a.POStatus, a.CreateDate, c.FactoryName
--        FROM    PO a WITH ( NOLOCK )
--        left JOIN User_Vendor b WITH ( NOLOCK ) ON b.Vendorid = a.VendorId
--        LEFT JOIN dbo.Factory c WITH ( NOLOCK ) ON c.FactoryId = a.FactoryId
--        WHERE   b.UserId = 'SUR1000004MG' AND a.POName ='4500576814'
--        ORDER BY a.POName DESC;




