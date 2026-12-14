-- =============================================
-- Author:		<LZH>
-- Create date: <2024.01.11>
-- Description:	删除DeliveryOrder表的数据
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MESDeliveryOrderDeleteDataFor484]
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
    IF ISNULL(@I_PKId, '') <> ''
    BEGIN
        IF EXISTS (
        	SELECT 1 FROM DeliveryOrder WHERE DeliveryOrderId = @I_PKId AND DeliveryOrderStatus NOT IN ( '10')
        )
        BEGIN
        	SET @I_ReturnMessage = 'ServerMessage: 交货单已创建，无法删除!'
        	RETURN -1;
        END
        
        /*IF EXISTS (
        	SELECT 1 
        	FROM DeliveryOrder a
        	INNER JOIN DeliveryOrderItem b ON a.DeliveryOrderId = b.DeliveryOrderId
        	WHERE a.DeliveryOrderId = @I_PKId
        	AND ISNULL(b.DonQty, 0) <> 0
        )
        BEGIN
        	SET @I_ReturnMessage = 'ServerMessage: 该单据已有扫描记录，无法删除!'
        	RETURN -1;
        END*/
        
        DELETE DeliveryOrder WHERE DeliveryOrderId = @I_PKId; 
        DELETE DeliveryOrderItem WHERE DeliveryOrderId = @I_PKId;
       
        DELETE b
        FROM DeliveryOrderItem a
        INNER JOIN DeliveryOrderItemlot b ON a.DeliveryOrderItemId = b.DeliveryOrderItemid
        WHERE a.DeliveryOrderId = @I_PKId;
        
        SET @I_ReturnMessage = 'ServerMessage: 删除成功!'
        

	----将所做的删除写入修改历史中
        DECLARE @FieldsChanged NVARCHAR(MAX);
        EXEC SysGetTableFieldsCombine
            'DeliveryOrder' ,
            @I_PKId ,
            @FieldsChanged OUTPUT;
           
        EXEC [dbo].[SysWriteInModifyHistory]
            @ObjectName = 'DeliveryOrder' ,
            @TablePKId = @I_PKId ,
            @ModifyType = 'Delete' ,
            @UserName = @I_OrBitUserName ,
            @ModifyHistory = @FieldsChanged;
    END;

   	RETURN 0;
END;


