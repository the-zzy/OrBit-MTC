-- =============================================
-- Author:		<OrBit benson>
-- Create date: <2016-04-05>
-- Description:	为MiscDelivery创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MiscDeliveryTreeView]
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

    DECLARE @IsVendorUser BIT= 0;
	--获取登陆用户的工厂和部门
    DECLARE @UFactoryId CHAR(12) ,
        @UDivisionId CHAR(12);

    SELECT  @UFactoryId = FactoryId, @UDivisionId = DivisionId, @IsVendorUser = ISNULL(IsVendorUser, 0)
    FROM    SysUser
    WHERE   UserId = @I_OrBitUserId;

    IF @I_PKId <> ''
    BEGIN
        SELECT  VendorDelivery.VendorDeliveryId, VendorDelivery.VendorDeliveryName AS MiscDeliveryName,
                Vendor.VendorName + ' ' + Vendor.VendorAbbr AS VendorName,
                VendorDelivery.VendorDeliveryStatus + ' ' + VendorDeliveryStatusTable.BillStatesDescription AS MiscDeliveryStatus,
                VendorDelivery.CreateDate
        FROM    VendorDelivery
        LEFT JOIN Vendor ON VendorDelivery.VendorId = Vendor.VendorId
        LEFT JOIN Vendor_User ON Vendor.VendorId = Vendor_User.VendorId
        LEFT JOIN (
                    SELECT  BillStates.BillStates, BillStates.BillStatesDescription
                    FROM    Bill
                    LEFT OUTER JOIN BillStates ON Bill.BillId = BillStates.BillId
                    WHERE   ( Bill.BillName = N'MiscDelivery' )
                  ) AS VendorDeliveryStatusTable ON VendorDelivery.VendorDeliveryStatus = VendorDeliveryStatusTable.BillStates
				
        WHERE   VendorDeliveryId = @I_PKId
        ORDER BY VendorDelivery.CreateDate DESC;
    END;
	
    IF @IsVendorUser = 1
    BEGIN
        SELECT  VendorDelivery.VendorDeliveryId, VendorDelivery.VendorDeliveryName AS MiscDeliveryName, BillsType,
                Vendor.VendorName + ' ' + Vendor.VendorAbbr AS VendorName,
                VendorDelivery.VendorDeliveryStatus + ' ' + VendorDeliveryStatusTable.BillStatesDescription AS MiscDeliveryStatus,
                VendorDelivery.CreateDate
        FROM    VendorDelivery
        LEFT JOIN Vendor ON VendorDelivery.VendorId = Vendor.VendorId
        LEFT JOIN Vendor_User ON Vendor.VendorId = Vendor_User.VendorId
        LEFT JOIN (
                    SELECT  BillStates.BillStates, BillStates.BillStatesDescription
                    FROM    Bill
                    LEFT OUTER JOIN BillStates ON Bill.BillId = BillStates.BillId
                    WHERE   ( Bill.BillName = N'MiscDelivery' )
                  ) AS VendorDeliveryStatusTable ON VendorDelivery.VendorDeliveryStatus = VendorDeliveryStatusTable.BillStates
        WHERE   ( Vendor_User.UserId = @I_OrBitUserId ) AND VendorDeliveryType IN ( 'MISC', 'DBRK', 'SHDR' )
        ORDER BY VendorDelivery.CreateDate DESC;

        RETURN 0;
    END;

    IF @I_PlugInCommand = 'MDLP'
    BEGIN
        SELECT  VendorDelivery.VendorDeliveryId, VendorDelivery.VendorDeliveryName AS MiscDeliveryName, BillsType,
                Vendor.VendorName + ' ' + Vendor.VendorAbbr AS VendorName,
                VendorDelivery.VendorDeliveryStatus + ' ' + ISNULL(VendorDeliveryStatusTable.BillStatesDescription, '')
                AS MiscDeliveryStatus, VendorDelivery.CreateDate
        FROM    VendorDelivery
        LEFT JOIN Vendor ON VendorDelivery.VendorId = Vendor.VendorId
        LEFT JOIN (
                    SELECT  BillStates.BillStates, BillStates.BillStatesDescription
                    FROM    Bill
                    LEFT OUTER JOIN BillStates ON Bill.BillId = BillStates.BillId
                    WHERE   ( Bill.BillName = N'MiscDelivery' )
                  ) AS VendorDeliveryStatusTable ON VendorDelivery.VendorDeliveryStatus = VendorDeliveryStatusTable.BillStates
        WHERE   --VendorDelivery.FactoryId=@UFactoryId
                VendorDeliveryType = 'MISP' AND VendorDelivery.CreateDate > GETDATE() - 160
        ORDER BY VendorDelivery.CreateDate DESC;


        RETURN 0;
    END;
	
    DECLARE @TempVendorDelivery TABLE
        (
          VendorDeliveryId CHAR(12)
        );

    INSERT  INTO @TempVendorDelivery ( VendorDeliveryId )
            SELECT DISTINCT
                    b.VendorDeliveryId
            FROM    dbo.VendorDeliveryItemPOItem a
            INNER JOIN dbo.VendorDeliveryItem b ON b.VendorDeliveryItemId = a.VendorDeliveryItemId;


    SELECT  VendorDelivery.VendorDeliveryId, VendorDelivery.VendorDeliveryName AS MiscDeliveryName, BillsType,SysUser.UserName AS createuser,dbo.SysUser.UserDescription,
            Vendor.VendorName + ' ' + Vendor.VendorAbbr AS VendorName,
            VendorDelivery.VendorDeliveryStatus + ' ' + ISNULL(VendorDeliveryStatusTable.BillStatesDescription, '') AS MiscDeliveryStatus, Truck,
            VendorDelivery.CreateDate
    FROM    VendorDelivery
    LEFT JOIN Vendor ON VendorDelivery.VendorId = Vendor.VendorId
    LEFT JOIN (
                SELECT  BillStates.BillStates, BillStates.BillStatesDescription
                FROM    Bill
                LEFT OUTER JOIN BillStates ON Bill.BillId = BillStates.BillId
                WHERE   ( Bill.BillName = N'MiscDelivery' )
              ) AS VendorDeliveryStatusTable ON VendorDelivery.VendorDeliveryStatus = VendorDeliveryStatusTable.BillStates
			  LEFT JOIN dbo.SysUser  ON SysUser.UserId=vendordelivery.CreateUserId --raoym
    WHERE   --VendorDelivery.FactoryId=@UFactoryId
            VendorDeliveryType IN ( 'MISC', 'DBRK', 'SHDR' ) AND VendorDelivery.CreateDate > GETDATE() - 380
    UNION ALL
    SELECT  b.VendorDeliveryId, b.VendorDeliveryName AS MiscDeliveryName, BillsType,e.UserName AS createuser,e.UserDescription, --raoym 2023-11-14
            c.VendorName + ' ' + c.VendorAbbr AS VendorName,
            b.VendorDeliveryStatus + ' ' + ISNULL(d.BillStatesDescription, '') AS MiscDeliveryStatus, b.Truck, b.CreateDate
    FROM    @TempVendorDelivery a
    INNER JOIN dbo.VendorDelivery b ON b.VendorDeliveryId = a.VendorDeliveryId
    LEFT JOIN Vendor c ON c.VendorId = b.VendorId
    LEFT JOIN (
                SELECT  BillStates.BillStates, BillStates.BillStatesDescription
                FROM    Bill
                LEFT OUTER JOIN BillStates ON Bill.BillId = BillStates.BillId
                WHERE   ( Bill.BillName = N'MiscDelivery' )
              ) AS d ON b.VendorDeliveryStatus = d.BillStates
	LEFT JOIN dbo.SysUser e ON e.UserId=b.CreateUserId --raoym
    ORDER BY VendorDelivery.CreateDate DESC;

    RETURN 0;
		
END;


