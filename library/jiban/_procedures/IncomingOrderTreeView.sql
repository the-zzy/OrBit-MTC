
-- =============================================
-- Author:		<OrBit benson>
-- Create date: <2016-04-11>
-- Description:	为IncomingOrder创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[IncomingOrderTreeView]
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
    DECLARE @VendorId VARCHAR(20)= '';

	--获取登陆用户的工厂和部门
    DECLARE @FactoryId CHAR(12) ,
        @DivisionId CHAR(12);
    DECLARE @IsVendorUser BIT= 0;
    SELECT  @FactoryId = FactoryId, @DivisionId = DivisionId, @IsVendorUser = IsVendorUser
    FROM    SysUser
    WHERE   UserId = @I_OrBitUserId;

    SELECT  @VendorId = VendorId
    FROM    dbo.Vendor_User
    WHERE   UserId = @I_OrBitUserId;

    IF ISNULL(@DivisionId, '') = 'DIV1000000T1' -- 如果是小米供应商
    BEGIN 

        IF @I_PKId <> ''
        BEGIN
            SELECT  VendorDelivery.VendorDeliveryId, VendorDelivery.VendorDeliveryName AS IncomingOrderName,
                    VendorDelivery.VendorDeliveryDescription, VendorDelivery.ModifyDate
            FROM    VendorDelivery
            WHERE   VendorDeliveryId = @I_PKId AND VendorDeliveryType = 'M101'
            ORDER BY VendorDelivery.ModifyDate DESC;

            RETURN 0;
        END;

        SELECT  VendorDelivery.VendorDeliveryId, VendorDelivery.VendorDeliveryName AS IncomingOrderName,
                VendorDelivery.VendorDeliveryDescription, VendorDelivery.ModifyDate
        FROM    VendorDelivery
        WHERE   VendorDeliveryType = 'M101' AND VendorId = @VendorId
        ORDER BY VendorDelivery.ModifyDate DESC;

        RETURN 0;

    END; 


    IF @I_PKId <> ''
    BEGIN
        SELECT  VendorDelivery.VendorDeliveryId, VendorDelivery.VendorDeliveryName AS IncomingOrderName,
                VendorDelivery.VendorDeliveryDescription, VendorDelivery.ModifyDate
        FROM    VendorDelivery
        WHERE   VendorDeliveryId = @I_PKId AND FactoryId = @FactoryId AND VendorDeliveryType = 'B102' AND CreateDate > GETDATE() - 365
        ORDER BY ModifyDate DESC;

        RETURN 0;
    END;

    DECLARE @TempVendorDeliveryId TABLE
        (
          VendorDeliveryId CHAR(12)
        );

    INSERT  INTO @TempVendorDeliveryId ( VendorDeliveryId )
            SELECT DISTINCT
                    c.VendorDeliveryId
            FROM    dbo.VendorDeliveryItemPOItem a
            INNER JOIN dbo.VendorDeliveryItem b ON b.VendorDeliveryItemId = a.VendorDeliveryItemId
            INNER JOIN dbo.VendorDelivery c ON c.VendorDeliveryId = b.VendorDeliveryId;

    IF @I_OrBitUserName IN ( 'CK1001', 'CK10004' )
    BEGIN
        SELECT  a.VendorDeliveryId, a.VendorDeliveryName AS IncomingOrderName, a.VendorDeliveryDescription, a.ModifyDate
        FROM    VendorDelivery a WITH ( NOLOCK )
        LEFT JOIN @TempVendorDeliveryId b ON b.VendorDeliveryId = a.VendorDeliveryId
        WHERE   CreateDate > GETDATE() - 365 AND VendorDeliveryType IN ( 'B102', 'B103' ) AND b.VendorDeliveryId IS NULL AND a.DeleteFlag = ''
        ORDER BY a.ModifyDate DESC;
    END;
    ELSE
    BEGIN
        SELECT  a.VendorDeliveryId, a.VendorDeliveryName AS IncomingOrderName, a.VendorDeliveryDescription, a.ModifyDate
        FROM    VendorDelivery a WITH ( NOLOCK )
        LEFT JOIN @TempVendorDeliveryId b ON b.VendorDeliveryId = a.VendorDeliveryId
        WHERE   CreateDate > GETDATE() - 365 AND VendorDeliveryType IN ( 'B102', 'B103' ) AND b.VendorDeliveryId IS NULL AND a.DeleteFlag = ''
        ORDER BY ModifyDate DESC;
    END;

    RETURN 0;
		
END;




