


-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2009.4.20>
-- Description:	<获取Vendor的导航树>
-- Rev: 10.00
-- =============================================
CREATE PROCEDURE [dbo].[VendorTreeView]
    @I_PlugInCommand VARCHAR(5) = '' ,			--插件命令
    @I_OrBitUserId CHAR(12) = '' ,				--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,		--用户名
    @I_ResourceId CHAR(12) = '' ,			--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,		--资源名
    @I_FiltCondition NVARCHAR(MAX) = '' ,	--过滤条件表达式
    @I_PKId CHAR(12) = '' ,					--主键
    @I_ParentPKId CHAR(12) = '' ,				--用于过滤的上级主键
    @I_Parameter NVARCHAR(100) = ''			--插件参数
--以上变量为服务固定参数，必须在每一个TreeView过程中进行定义。>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    DECLARE @IsVendorUser BIT= 0;

	
	--是否供应商用户
    IF EXISTS ( SELECT  1
                FROM    SysUser
                WHERE   UserId = @I_OrBitUserId AND IsVendorUser = 1 )
        SET @IsVendorUser = 1;
	
    IF @I_PKId <> ''
    BEGIN
        IF @IsVendorUser = 1
        BEGIN
            SELECT  Vendor.VendorId, Vendor.VendorName, Vendor.VendorAbbr, Vendor.ERPID, Vendor.VendorDescription,
                    Vendor.CreateDate, Vendor.DeleteFlag, Vendor.ERPDate
            FROM    Vendor
            LEFT JOIN Vendor_User ON Vendor.VendorId = Vendor_User.VendorId
            WHERE   Vendor.VendorId = @I_PKId AND Vendor_User.UserId = @I_OrBitUserId;

            RETURN 0;
        END;


        SELECT  Vendor.VendorId, Vendor.VendorName, Vendor.VendorAbbr, Vendor.ERPID, Vendor.VendorDescription,
                CreateDate, Vendor.DeleteFlag, Vendor.ERPDate
        FROM    Vendor
        WHERE   ( VendorId = @I_PKId )
        ORDER BY CreateDate DESC;

        RETURN 0;
    END;


    IF @IsVendorUser = 1
    BEGIN
        SELECT  Vendor.VendorId, Vendor.VendorName, Vendor.VendorAbbr, Vendor.ERPID, Vendor.VendorDescription,
                Vendor.CreateDate, Vendor.DeleteFlag, Vendor.ERPDate
        FROM    Vendor
        LEFT JOIN Vendor_User ON Vendor.VendorId = Vendor_User.VendorId
        WHERE   ( Vendor_User.UserId = @I_OrBitUserId )
        ORDER BY Vendor.CreateDate DESC;

        RETURN 0;
    END;

    SELECT  VendorId, VendorName, VendorAbbr, Vendor.ERPID, VendorDescription, CreateDate, DeleteFlag, ERPDate
    FROM    Vendor
    WHERE   ISNUMERIC(VendorName) = 0 --AND IsVendor = 1
    ORDER BY CreateDate DESC;

    RETURN 0;
END;





