
-- =============================================
-- Author:		<terry>
-- Create date: <02 28 2012  9:53AM>
-- Description:	为VendorDelivery创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SRMVendorDeliveryTreeView]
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

	--RETURN 
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView

    DECLARE @IsVendorUser BIT= 0;
    DECLARE @IsAdmin BIT= 0;
    DECLARE @vendorid VARCHAR(12)= '';
    DECLARE @int INT = 360;
    DECLARE @SDate DATETIME = GETDATE() - 30;
    SET @IsVendorUser = 0;
    SET @IsAdmin = 0;
	--获取登陆用户的工厂和部门
    DECLARE @FactoryId CHAR(12) ,
        @DivisionId CHAR(12);

    IF @I_OrBitUserName IN ( 'IT1003', 'YF1002', 'IQC002','8081193' )
        SET @int = 180;
    SET @SDate = GETDATE() - @int;

    SELECT  @FactoryId = FactoryId, @DivisionId = DivisionId, @IsVendorUser = IsVendorUser, @IsAdmin = IsAdmin
    FROM    SysUser
    WHERE   UserId = @I_OrBitUserId;




	IF  @I_OrBitUserName='8081193'
		SET @IsAdmin=1


    IF @DivisionId = 'DIV100000011' AND  @IsAdmin=0
    BEGIN
	   
        SELECT  b.VendorDeliveryId, b.VendorDeliveryName, a.VendorName + ' ' + a.VendorAbbr AS VendorName, c.FactoryName,
                CASE b.VendorDeliveryStatus
                  WHEN '00' THEN ''
                  WHEN '10' THEN '已报检'
                  WHEN '15' THEN 'MRB待办'
                  WHEN '20' THEN '入库失败'
                  WHEN '30' THEN '部分报检'
                  WHEN '40' THEN '部分退货'
                  WHEN '50' THEN '已入库'
                  WHEN '60' THEN '已处理完'
                END AS '状态', b.CreateDate, b.VendorDeliveryDescription, CASE b.VendorDeliveryStatus
                                                                          WHEN '10' THEN '[RowColor:Y4A]'
                                                                          WHEN '20' THEN '[RowColor:Y4Z]'
                                                                          WHEN '30' THEN '[RowColor:YAZ]'
                                                                          WHEN '35' THEN '[RowColor:YAF]'
                                                                          WHEN '40' THEN '[RowColor:YAE]'
                                                                          WHEN '50' THEN '[RowColor:YEZ]'
                                                                          WHEN '60' THEN '[RowColor:YEZ]'
                                                                        END AS ColorControlId
        FROM    dbo.User_Vendor a WITH ( NOLOCK )
        INNER JOIN dbo.VendorDelivery b WITH ( NOLOCK ) ON b.VendorId = a.Vendorid
        INNER JOIN dbo.Factory c WITH ( NOLOCK ) ON c.FactoryId = b.FactoryId
        WHERE   a.UserId = @I_OrBitUserId AND b.IsSRM = 1;

        RETURN 0;
    END;

    IF @I_PlugInCommand = 'PUVES' AND @I_OrBitUserName IN ( 'CK3228', 'CK3226', 'CK3231', 'CK3104', 'CK3232' ,'2061399','8081193')
    BEGIN
        SELECT  a.VendorDeliveryId, a.VendorDeliveryName, FactoryName, c.VendorName + ' ' + c.VendorAbbr AS VendorName,
                CASE a.VendorDeliveryStatus
                  WHEN '00' THEN '新建'
                  WHEN '05' THEN '部分报检'
                  WHEN '10' THEN '已报检'
                  WHEN '15' THEN 'MRB待办'
                  WHEN '20' THEN '入库失败'
                  WHEN '25' THEN '部分检验'
                  WHEN '30' THEN '已检验'
                  WHEN '31' THEN '待手工确认'
                  WHEN '35' THEN '部分退未提交'
                  WHEN '38' THEN '验退未提交'
                  WHEN '40' THEN '已验退'
                  WHEN '45' THEN '部分入库'
                  WHEN '50' THEN '已入库'
                  WHEN '60' THEN '已关闭'
                  WHEN '90' THEN '删除'
                END AS '状态', a.ModifyDate, a.VendorDeliveryDescription, CASE a.VendorDeliveryStatus
                                                                          WHEN '10' THEN '[RowColor:Y4A]'
                                                                          WHEN '20' THEN '[RowColor:Y4Z]'
                                                                          WHEN '30' THEN '[RowColor:YAZ]'
                                                                          WHEN '35' THEN '[RowColor:YAF]'
                                                                          WHEN '40' THEN '[RowColor:YAE]'
                                                                          WHEN '50' THEN '[RowColor:YEZ]'
                                                                          WHEN '70' THEN '[RowColor:YEZ]'
                                                                        END AS ColorControlId
        FROM    VendorDelivery a WITH ( INDEX ( IX_VendorDeliveryModify ) NOLOCK )
        INNER JOIN dbo.VendorDeliveryItem b WITH ( NOLOCK ) ON b.VendorDeliveryId = a.VendorDeliveryId
        INNER JOIN dbo.Product e ON e.ProductId = b.ProductId
        LEFT JOIN Vendor c ON c.VendorId = a.VendorId
        LEFT JOIN dbo.Factory WITH ( NOLOCK ) ON Factory.FactoryId = a.FactoryId
        WHERE   CHARINDEX('316', LEFT(e.prdname, 4)) > 0 AND a.ModifyDate >= @SDate;		
        RETURN 0;
    END;

    IF @I_PKId <> ''
    BEGIN
        IF @IsAdmin = 1
        BEGIN
            SELECT  VendorDelivery.VendorDeliveryId, VendorDelivery.VendorDeliveryName,
                    Vendor.VendorName + ' ' + Vendor.VendorAbbr AS VendorName, CASE VendorDelivery.VendorDeliveryStatus
                                                                                 WHEN '00' THEN '新建'
                                                                                 WHEN '05' THEN '部分报检'
                                                                                 WHEN '10' THEN '已报检'
                                                                                 WHEN '15' THEN 'MRB待办'
                                                                                 WHEN '20' THEN '入库失败'
                                                                                 WHEN '25' THEN '部分检验'
                                                                                 WHEN '30' THEN '已检验'
                                                                                 WHEN '31' THEN '待手工确认'
                                                                                 WHEN '35' THEN '部分退未提交'
                                                                                 WHEN '38' THEN '验退未提交'
                                                                                 WHEN '40' THEN '已验退'
                                                                                 WHEN '45' THEN '部分入库'
                                                                                 WHEN '50' THEN '已入库'
                                                                                 WHEN '60' THEN '已关闭'
                                                                                 WHEN '90' THEN '删除'
                                                                               END AS '状态', VendorDelivery.ModifyDate,
                    VendorDeliveryDescription, CASE VendorDelivery.VendorDeliveryStatus
                                                 WHEN '10' THEN '[RowColor:Y4A]'
                                                 WHEN '20' THEN '[RowColor:Y4Z]'
                                                 WHEN '30' THEN '[RowColor:YAZ]'
                                                 WHEN '35' THEN '[RowColor:YAF]'
                                                 WHEN '40' THEN '[RowColor:YAE]'
                                                 WHEN '50' THEN '[RowColor:YEZ]'
                                                 WHEN '70' THEN '[RowColor:YEZ]'
                                               END AS ColorControlId
            FROM    VendorDelivery WITH ( INDEX ( IX_VendorDeliveryModify ) NOLOCK )
            LEFT JOIN Vendor ON Vendor.VendorId = VendorDelivery.VendorId
            WHERE   VendorDeliveryId = @I_PKId AND IsSRM = 1 AND ( VendorDelivery.ModifyDate >= @SDate );

            RETURN 0;
        END;

        IF @IsVendorUser = 1
        BEGIN
            SELECT  @vendorid = VendorId
            FROM    dbo.Vendor_User
            WHERE   UserId = @I_OrBitUserId;
            SELECT  VendorDelivery.VendorDeliveryId, VendorDelivery.VendorDeliveryName, FactoryName,
                    Vendor.VendorName + ' ' + Vendor.VendorAbbr AS VendorName, CASE VendorDelivery.VendorDeliveryStatus
                                                                                 WHEN '00' THEN '新建'
                                                                                 WHEN '05' THEN '部分报检'
                                                                                 WHEN '10' THEN '已报检'
                                                                                 WHEN '15' THEN 'MRB待办'
                                                                                 WHEN '20' THEN '入库失败'
                                                                                 WHEN '25' THEN '部分检验'
                                                                                 WHEN '30' THEN '已检验'
                                                                                 WHEN '31' THEN '待手工确认'
                                                                                 WHEN '35' THEN '部分退未提交'
                                                                                 WHEN '38' THEN '验退未提交'
                                                                                 WHEN '40' THEN '已验退'
                                                                                 WHEN '45' THEN '部分入库'
                                                                                 WHEN '50' THEN '已入库'
                                                                                 WHEN '60' THEN '已关闭'
                                                                                 WHEN '90' THEN '删除'
                                                                               END AS '状态', VendorDelivery.ModifyDate,
                    VendorDeliveryDescription, CASE VendorDelivery.VendorDeliveryStatus
                                                 WHEN '10' THEN '[RowColor:Y4A]'
                                                 WHEN '20' THEN '[RowColor:Y4Z]'
                                                 WHEN '30' THEN '[RowColor:YAZ]'
                                                 WHEN '35' THEN '[RowColor:YAF]'
                                                 WHEN '40' THEN '[RowColor:YAE]'
                                                 WHEN '50' THEN '[RowColor:YEZ]'
                                                 WHEN '70' THEN '[RowColor:YEZ]'
                                               END AS ColorControlId
            FROM    VendorDelivery WITH ( INDEX ( IX_VendorDeliveryModify ) NOLOCK )
            INNER  JOIN Vendor (NOLOCK) ON Vendor.VendorId = VendorDelivery.VendorId AND Vendor.VendorId = @vendorid
            LEFT JOIN dbo.Factory WITH ( NOLOCK ) ON Factory.FactoryId = VendorDelivery.FactoryId
            WHERE   VendorDelivery.VendorId = @vendorid AND ( VendorDelivery.ModifyDate >= @SDate );
			--AND ISNULL(VendorDelivery.DeleteFlag,'') =''
			 --order by VendorDelivery.createdate desc
            RETURN 0;
        END;

        SELECT  VendorDelivery.VendorDeliveryId, VendorDelivery.VendorDeliveryName, FactoryName,
                Vendor.VendorName + ' ' + Vendor.VendorAbbr AS VendorName, CASE VendorDelivery.VendorDeliveryStatus
                                                                             WHEN '00' THEN '新建'
                                                                             WHEN '05' THEN '部分报检'
                                                                             WHEN '10' THEN '已报检'
                                                                             WHEN '15' THEN 'MRB待办'
                                                                             WHEN '20' THEN '入库失败'
                                                                             WHEN '25' THEN '部分检验'
                                                                             WHEN '30' THEN '已检验'
                                                                             WHEN '31' THEN '待手工确认'
                                                                             WHEN '35' THEN '部分验退'
                                                                             WHEN '38' THEN '验退未提交'
                                                                             WHEN '40' THEN '已验退'
                                                                             WHEN '45' THEN '部分入库'
                                                                             WHEN '50' THEN '已入库'
                                                                             WHEN '60' THEN '已关闭'
                                                                             WHEN '90' THEN '删除'
                                                                           END AS '状态', VendorDelivery.CreateDate,
                VendorDeliveryDescription, CASE VendorDelivery.VendorDeliveryStatus
                                             WHEN '10' THEN '[RowColor:Y4A]'
                                             WHEN '20' THEN '[RowColor:Y4Z]'
                                             WHEN '30' THEN '[RowColor:YAZ]'
                                             WHEN '35' THEN '[RowColor:YAF]'
                                             WHEN '40' THEN '[RowColor:YAE]'
                                             WHEN '50' THEN '[RowColor:YEZ]'
                                             WHEN '70' THEN '[RowColor:YEZ]'
                                           END AS ColorControlId
        FROM    VendorDelivery WITH ( INDEX ( IX_VendorDeliveryModify ) NOLOCK )
        LEFT JOIN Vendor WITH ( NOLOCK ) ON Vendor.VendorId = VendorDelivery.VendorId
        LEFT JOIN dbo.Factory WITH ( NOLOCK ) ON Factory.FactoryId = VendorDelivery.FactoryId
        WHERE   VendorDelivery.ModifyDate >= @SDate AND VendorDeliveryId = @I_PKId; --AND IsSRM = 1;  --  VendorDelivery.FactoryId = @FactoryId AND
	--order by VendorDelivery.CreateDate desc

        RETURN 0;
    END;

    IF @IsAdmin = 1
    BEGIN
        SELECT  VendorDelivery.VendorDeliveryId, VendorDelivery.VendorDeliveryName, FactoryName,
                Vendor.VendorName + ' ' + Vendor.VendorAbbr AS VendorName, CASE VendorDelivery.VendorDeliveryStatus
                                                                             WHEN '00' THEN '新建'
                                                                             WHEN '05' THEN '部分报检'
                                                                             WHEN '10' THEN '已报检'
                                                                             WHEN '15' THEN 'MRB待办'
                                                                             WHEN '20' THEN '入库失败'
                                                                             WHEN '25' THEN '部分检验'
                                                                             WHEN '30' THEN '已检验'
                                                                             WHEN '31' THEN '待手工确认'
                                                                             WHEN '35' THEN '部分验退'
                                                                             WHEN '38' THEN '验退未提交'
                                                                             WHEN '40' THEN '已验退'
                                                                             WHEN '45' THEN '部分入库'
                                                                             WHEN '50' THEN '已入库'
                                                                             WHEN '60' THEN '已关闭'
                                                                             WHEN '90' THEN '删除'
                                                                           END AS '状态', VendorDelivery.CreateDate,
                VendorDeliveryDescription, CASE VendorDelivery.VendorDeliveryStatus
                                             WHEN '10' THEN '[RowColor:Y4A]'
                                             WHEN '20' THEN '[RowColor:Y4Z]'
                                             WHEN '30' THEN '[RowColor:YAZ]'
                                             WHEN '35' THEN '[RowColor:YAF]'
                                             WHEN '40' THEN '[RowColor:YAE]'
                                             WHEN '50' THEN '[RowColor:YEZ]'
                                             WHEN '70' THEN '[RowColor:YEZ]'
                                           END AS ColorControlId
        FROM    VendorDelivery WITH ( INDEX ( IX_VendorDeliveryModify ) NOLOCK )
        LEFT JOIN Vendor WITH ( NOLOCK ) ON Vendor.VendorId = VendorDelivery.VendorId
        LEFT JOIN dbo.Factory WITH ( NOLOCK ) ON Factory.FactoryId = VendorDelivery.FactoryId
		--left join Factory on Factory.FactoryId=Vendor.FactoryId
        WHERE   ( VendorDelivery.ModifyDate >= @SDate ); --AND IsSRM = 1;		
		--order by VendorDelivery.CreateDate desc

        RETURN 0;
    END;

    IF @IsVendorUser = 1
    BEGIN
        SELECT  @vendorid = VendorId
        FROM    dbo.Vendor_User
        WHERE   UserId = @I_OrBitUserId;

        SELECT  VendorDelivery.VendorDeliveryId, VendorDelivery.VendorDeliveryName, FactoryName,
                Vendor.VendorName + ' ' + Vendor.VendorAbbr AS VendorName, CASE VendorDelivery.VendorDeliveryStatus
                                                                             WHEN '00' THEN '新建'
                                                                             WHEN '05' THEN '部分报检'
                                                                             WHEN '10' THEN '已报检'
                                                                             WHEN '15' THEN 'MRB待办'
                                                                             WHEN '20' THEN '入库失败'
                                                                             WHEN '25' THEN '部分检验'
                                                                             WHEN '30' THEN '已检验'
                                                                             WHEN '31' THEN '待手工确认'
                                                                             WHEN '35' THEN '部分验退'
                                                                             WHEN '38' THEN '验退未提交'
                                                                             WHEN '40' THEN '已验退'
                                                                             WHEN '45' THEN '部分入库'
                                                                             WHEN '50' THEN '已入库'
                                                                             WHEN '60' THEN '已关闭'
                                                                             WHEN '90' THEN '删除'
                                                                           END AS '状态', VendorDelivery.CreateDate,
                VendorDeliveryDescription, CASE VendorDelivery.VendorDeliveryStatus
                                             WHEN '10' THEN '[RowColor:Y4A]'
                                             WHEN '20' THEN '[RowColor:Y4Z]'
                                             WHEN '30' THEN '[RowColor:YAZ]'
                                             WHEN '35' THEN '[RowColor:YAF]'
                                             WHEN '40' THEN '[RowColor:YAE]'
                                             WHEN '50' THEN '[RowColor:YEZ]'
                                             WHEN '70' THEN '[RowColor:YEZ]'
                                           END AS ColorControlId
        FROM    VendorDelivery WITH ( INDEX ( IX_VendorDeliveryModify ) NOLOCK )
        INNER  JOIN Vendor WITH ( NOLOCK ) ON Vendor.VendorId = VendorDelivery.VendorId AND Vendor.VendorId = @vendorid
        LEFT JOIN dbo.Factory WITH ( NOLOCK ) ON Factory.FactoryId = VendorDelivery.FactoryId
        WHERE   ( VendorDelivery.CreateDate >= @SDate ); --IsSRM = 1 AND;
		--order by VendorDelivery.CreateDate desc

        RETURN 0;
    END;

    SELECT  VendorDelivery.VendorDeliveryId, VendorDelivery.VendorDeliveryName, FactoryName,
            Vendor.VendorName + ' ' + Vendor.VendorAbbr AS VendorName, CASE 
                                                                         WHEN VendorDelivery.VendorDeliveryStatus= '00' THEN '新建'
                                                                         WHEN VendorDelivery.VendorDeliveryStatus= '05' THEN '部分报检'
                                                                         WHEN VendorDelivery.VendorDeliveryStatus= '10' THEN '已报检'
                                                                         WHEN VendorDelivery.VendorDeliveryStatus= '15' THEN 'MRB待办'
                                                                         WHEN VendorDelivery.VendorDeliveryStatus= '20' THEN '入库失败'
                                                                         WHEN VendorDelivery.VendorDeliveryStatus= '25' THEN '部分检验'
                                                                         WHEN VendorDelivery.VendorDeliveryStatus= '30' THEN '已检验'
                                                                         WHEN VendorDelivery.VendorDeliveryStatus= '31' THEN '待手工确认'
                                                                         WHEN VendorDelivery.VendorDeliveryStatus= '35' THEN '部分验退'
                                                                         WHEN VendorDelivery.VendorDeliveryStatus= '38' THEN '验退未提交'
                                                                         WHEN VendorDelivery.VendorDeliveryStatus= '40' THEN '已验退'
                                                                         WHEN VendorDelivery.VendorDeliveryStatus= '45' THEN '部分入库'
                                                                         WHEN VendorDelivery.VendorDeliveryStatus= '50' THEN '已入库'
                                                                         WHEN VendorDelivery.VendorDeliveryStatus= '60' THEN '已关闭'
                                                                         WHEN VendorDelivery.VendorDeliveryStatus= '90' THEN '删除'
																         WHEN VendorDelivery.DeleteFlag='x' THEN '已作废'
                                                                       END AS '状态', VendorDelivery.CreateDate,
            VendorDeliveryDescription, CASE VendorDelivery.VendorDeliveryStatus
                                         WHEN '10' THEN '[RowColor:Y4A]'
                                         WHEN '20' THEN '[RowColor:Y4Z]'
                                         WHEN '30' THEN '[RowColor:YAZ]'
                                         WHEN '35' THEN '[RowColor:YAF]'
                                         WHEN '40' THEN '[RowColor:YAE]'
                                         WHEN '50' THEN '[RowColor:YEZ]'
                                         WHEN '70' THEN '[RowColor:YEZ]'
                                       END AS ColorControlId
    FROM    VendorDelivery WITH ( NOLOCK )
    LEFT JOIN Vendor WITH ( NOLOCK ) ON Vendor.VendorId = VendorDelivery.VendorId
    LEFT JOIN dbo.Factory WITH ( NOLOCK ) ON Factory.FactoryId = VendorDelivery.FactoryId
    WHERE   VendorDelivery.ModifyDate >= @SDate; --AND IsSRM = 1;  --  AND  VendorDelivery.FactoryId = @FactoryId
	--order by VendorDelivery.CreateDate desc

    RETURN 0;
END;








