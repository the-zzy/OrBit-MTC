
-- =============================================
-- Author:		<yf1002>
-- Create date: <11 11 2017  4:56PM>
-- Description:	删除VendorDeliveryRes表的数据
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[VendorDeliveryResDeleteData]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,			--插件命令
    @I_OrBitUserId CHAR(12) = '' ,				--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,		--用户名
    @I_ResourceId CHAR(12) = '' ,			--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,		--资源名
    @I_FiltCondition NVARCHAR(MAX) = '' ,	--过滤条件表达式
    @I_PKId CHAR(12) = '' ,					--主键
    @I_ParentPKId CHAR(12) = '' ,				--用于过滤的上级主键
    @I_Parameter NVARCHAR(100) = ''			--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行Delete
	--如果您不了解Delete过程如何编写，请参考我们提供的示例_SampleProjectDeleteData
	--获取删除前的记录	
    DECLARE @FieldsChanged NVARCHAR(MAX);
    DECLARE @Vendordeliveryid VARCHAR(12)= '';
    IF EXISTS ( SELECT TOP 1
                        VendorDeliveryResID
                FROM    VendorDeliveryRes
                WHERE   VendorDeliveryResID = @I_PKId AND IQCMove = 1 ) AND 
		EXISTS(SELECT TOP 1 1 FROM dbo.Vendordeliveryresitem WHERE Vendordeliveryresid = @I_PKId)
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:该送货单已经移到IQC 不能删除!！';
        RETURN -1;
    END;

    IF EXISTS ( SELECT TOP 1
                        a.Vendordeliveryresid
                FROM    VendorDeliveryRes a
                INNER JOIN dbo.Vendordeliveryresitem b ON b.Vendordeliveryresid = a.VendorDeliveryResID
                WHERE   a.VendorDeliveryResID = @I_PKId AND ISNULL(b.IsQMS, 0) = 1 )
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:该送货单已经移到IQC 不能删除!！';
        RETURN -1;
    END;

    IF EXISTS ( SELECT TOP 1
                        VendorDeliveryresID
                FROM    IQCOrderLot
                WHERE   VendorDeliveryresID = @I_PKId )
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:该送货单已经有收检 不能删除!！' + @I_PKId;
        RETURN -1;
    END;

	--EXEC	SysGetTableFieldsCombine 'VendorDeliveryRes',@I_PKId,@FieldsChanged OUTPUT
    

    UPDATE  VendorDeliveryItem
    SET     vendordeliveryresid = '', QtyScan = 0, PostQty = 0, @Vendordeliveryid = VendorDeliveryId,
            ItemQtyReceived = 0, VendorDeliveryItemStatus = '00', VendordeliveryResitemid = ''
    WHERE   vendordeliveryresid = @I_PKId; 
    ---更新状态
    UPDATE  a
    SET     a.VendorDeliveryStatus = b.status2
    FROM    dbo.VendorDelivery a
    INNER JOIN (
                 SELECT VendorDeliveryId, MIN(VendorDeliveryItemStatus) AS status2
                 FROM   dbo.VendorDeliveryItem (NOLOCK)
                 WHERE  VendorDeliveryId = @Vendordeliveryid
                 GROUP BY VendorDeliveryId
               ) b ON b.VendorDeliveryId = a.VendorDeliveryId
    WHERE   a.VendorDeliveryId = @Vendordeliveryid;

    UPDATE  VendorDeliveryItemLot
    SET     VendorDeliveryResid = '', IsReceiveScan = 0, VendorDeliveryResItemid = ''
    WHERE   VendorDeliveryResid = @I_PKId;	
	
	DELETE FROM dbo.TmpDeliveryResItem WHERE VendordeliveryResid = @I_PKId

    DELETE  Vendordeliveryresitem
    WHERE   Vendordeliveryresid = @I_PKId; 

    DELETE  VendorDeliveryRes
    WHERE   VendorDeliveryResID = @I_PKId; 

	--将所做的删除写入修改历史中
	--EXEC	[dbo].[SysWriteInModifyHistory]
	--		@ObjectName = 'VendorDeliveryRes',
	--		@TablePKId = @I_PKId ,
	--		@ModifyType = 'Delete',
	--		@UserName = @I_OrBitUserName,
	--		@ModifyHistory =  @FieldsChanged

END;

