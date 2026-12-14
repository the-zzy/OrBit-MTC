
-- =============================================
-- Author:		<mhy.amtc>
-- Create date: <2018-12-18>
-- Description:	为DeliveryOrderItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[DeliveryOrderItemFor484TreeView]
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKId char(12) ='',				--主键
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)=''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
	SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
    
    IF @I_ParentPKId <> ''
    BEGIN
    	SELECT b.DeliveryOrderItemId, b.LineSequence, c.prdname, c.ProductDescription, b.DeliveryQty, b.DonQty, b.LGORT, b.CustomerOrder, b.CustomerOrderItem, b.CreateDate
	    FROM DeliveryOrder a
	    INNER JOIN DeliveryOrderItem b ON a.DeliveryOrderId = b.DeliveryOrderId
	    INNER JOIN Product c WITH (NOLOCK) ON b.ProductId = c.ProductId
		WHERE a.DeliveryOrderId = @I_ParentPKId
    END
    
	
    IF @I_PKId <> ''
    BEGIN
    	SELECT b.DeliveryOrderItemId, b.LineSequence, c.prdname, c.ProductDescription, b.DeliveryQty, b.DonQty, b.LGORT, b.CustomerOrder, b.CustomerOrderItem, b.CreateDate
	    FROM DeliveryOrder a
	    INNER JOIN DeliveryOrderItem b ON a.DeliveryOrderId = b.DeliveryOrderId
	    INNER JOIN Product c WITH (NOLOCK) ON b.ProductId = c.ProductId
		WHERE b.DeliveryOrderItemId = @I_PKId
    END

	RETURN 0;
    
END
