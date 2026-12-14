
-- =============================================
-- Author:		<1001714>
-- Create date: <06 22 2021 10:33AM>
-- Description:	删除FeedBack表的数据
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE  PROCEDURE [dbo].[FeedBackDeleteData]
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


    DECLARE @XMStockMoveMasterId VARCHAR(12)= '';

    SELECT  @XMStockMoveMasterId = b.XMStockMoveMasterId
    FROM    FeedBack a WITH ( NOLOCK )
    INNER JOIN dbo.XMStockMoveMaster b WITH ( NOLOCK ) ON b.FromTableId = a.FeedBackId
    WHERE   FeedBackId = @I_PKId;


    IF ISNULL(@XMStockMoveMasterId, '') <> '' AND EXISTS ( SELECT   *
                                                           FROM     [172.16.9.164].MID.dbo.XMStockMoveMaster
                                                           WHERE    XMStockMoveMasterId = @XMStockMoveMasterId AND ISNULL(IsUpload,
                                                                                                        0) IN ( 1 ) )
    BEGIN 
        SET @I_ReturnMessage = '该单已经上传小米系统， 不能删除！';
        RETURN -1; 
    END;


    IF ISNULL(@XMStockMoveMasterId, '') <> '' AND EXISTS ( SELECT   *
                                                           FROM     [172.16.9.164].MID.dbo.XMStockMoveMaster
                                                           WHERE    XMStockMoveMasterId = @XMStockMoveMasterId AND ISNULL(IsUpload,
                                                                                                        0) = 0 AND FailNum = 0 )
    BEGIN 
        SET @I_ReturnMessage = '该单正在上传小米系统， 不能删除！';
        RETURN -1; 
    END;
	
	
	
    IF ISNULL(@XMStockMoveMasterId, '') <> '' AND EXISTS ( SELECT   *
                                                           FROM     [172.16.9.164].MID.dbo.XMStockMoveMaster
                                                           WHERE    XMStockMoveMasterId = @XMStockMoveMasterId AND ISNULL(IsUpload,
                                                                                                        0) <> 1 )
    BEGIN 
        UPDATE  [172.16.9.164].MID.dbo.XMStockMoveMaster
        SET     IsUpload = 9, Remarks = '手工取消，物料少获取'
        WHERE   XMStockMoveMasterId = @XMStockMoveMasterId AND ISNULL(IsUpload, 0) <> 1;
    END;


    INSERT  INTO dbo.FeedBackItemLog ( FeedBackItemId, FeedBackId, batch_id, FeedBackBatch, BatchRow, MOId, MOName,
                                       MOQtyRequired, MOItemId, RouteType, ProductId, SMTProductName, DIPProductName,
                                       MIDOC_NUM, MIDOC_ROW, VNDOC_NUM, VNDOC_ROW, MATERIAL1, MAT_DESC1, QUANTITY1,
                                       MI_PROJ1, MATERIAL2, MAT_DESC2, QUANTITY2, WARE_TYPE, GOOD_BAD, WO_CONSUM,
                                       COMM_ITM, EXT_QUAN, BOMQty, ERPIssuedQty, CreateDate )
            SELECT  FeedBackItemId, FeedBackId, batch_id, FeedBackBatch, BatchRow, MOId, MOName, MOQtyRequired, MOItemId,
                    RouteType, ProductId, SMTProductName, DIPProductName, MIDOC_NUM, MIDOC_ROW, VNDOC_NUM, VNDOC_ROW,
                    MATERIAL1, MAT_DESC1, QUANTITY1, MI_PROJ1, MATERIAL2, MAT_DESC2, QUANTITY2, WARE_TYPE, GOOD_BAD,
                    WO_CONSUM, COMM_ITM, EXT_QUAN, BOMQty, ERPIssuedQty, CreateDate
            FROM    dbo.FeedBackItem
            WHERE   FeedBackId = @I_PKId;


    INSERT  INTO dbo.FeedBackLog ( FeedBackId, busi_type, FeedBackBatch, ProductId, ProductName, PrdDate, SOName,
                                   XMApplyName, MOQtyRequired, MOList, ModelName, CustomerId, CustomerAbbr, CreateDate,
                                   FeedBackQty, IsFeedBack, FeedBackDate, FeedBackUserId, Customer_KEY, CustomerPN,
                                   CustProductName, Remarks )
            SELECT  FeedBackId, busi_type, FeedBackBatch, ProductId, ProductName, PrdDate, SOName, XMApplyName,
                    MOQtyRequired, MOList, ModelName, CustomerId, CustomerAbbr, CreateDate, FeedBackQty, IsFeedBack,
                    FeedBackDate, FeedBackUserId, Customer_KEY, CustomerPN, CustProductName, Remarks
            FROM    FeedBack
            WHERE   FeedBackId = @I_PKId; 

    DELETE  dbo.FeedBackItem
    WHERE   FeedBackId = @I_PKId;

    DELETE  FeedBack
    WHERE   FeedBackId = @I_PKId; 

    DECLARE @FieldsChanged NVARCHAR(MAX);
    EXEC SysGetTableFieldsCombine
        'FeedBack' ,
        @I_PKId ,
        @FieldsChanged OUTPUT;


	--将所做的删除写入修改历史中
    EXEC [dbo].[SysWriteInModifyHistory]
        @ObjectName = 'FeedBack' ,
        @TablePKId = @I_PKId ,
        @ModifyType = 'Delete' ,
        @UserName = @I_OrBitUserName ,
        @ModifyHistory = @FieldsChanged;

END;







