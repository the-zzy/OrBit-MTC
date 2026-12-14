
-- =============================================
-- Author:		<1001714>
-- Create date: <03  3 2020 11:01AM>
-- Description:	为MIPOProduct创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE  PROCEDURE dbo.MIPODeliverySaveData
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_IsNewRow BIT = 0 OUTPUT ,				--向客户端报告是否是新行
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT , --向客户端报告引起冲突的字段
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKId CHAR(12) = '' ,				--主键
    @I_SourcePKId CHAR(12) = '' ,			--执行拷贝时传入的源主键  
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(100) = '' ,		--插件参数
--以上变量为服务固定接口参数，必须在每一个Save过程中实现。

--以下参与必须与该元对象数据在MetadataField表中提供的字段一一对应。

--警告:	以下变量请一定要赋以默认值，否则前台程序会报错
--提示：元数据在MetadataField表中提供的所有字段必须全部包含在Save过程中
--      否则会导致因在更新时为参数不找到出前台程序报错。>
--提示：以下是用户变量定义段，如有用户变量定义段，请将上面@I_Parameter nvarchar(100)=''后面加上,号！
    @VendorDeliveryItemId CHAR(12) = '' ,
    @VendorDeliveryName NVARCHAR(50) = '' ,
    @LineSequence VARCHAR(20) = '' ,
    @POName NVARCHAR(50) = '' ,
    @ItemSequence VARCHAR(20) = '' ,
    @productname NVARCHAR(50) = '' ,
    @ItemQtyDelivery DECIMAL(18, 4) = '' ,
    @ItemQtyReceived DECIMAL(18, 4) = '' ,
    @ItemQtyRejected DECIMAL(18, 4) = '' ,
    @deliveryqty INT = 0 ,
    @NStartedQty NUMERIC(18, 4) = 0 ,
    @ProductDescription NVARCHAR(500) = '' ,
    @XMDeliveryName VARCHAR(20) = '' ,
    @XMDeliveryLine VARCHAR(20) = '' ,
    @ItemQtyRequired NUMERIC(18, 4) = 0 ,
    @ItemSpareQty NUMERIC(18, 4) = 0 ,
    @POItemStatus NVARCHAR(50) = ''


--用户变量结束
AS
BEGIN
		
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行SaveData,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解SaveData过程如何编写，请参考我们提供的示例_SampleProjectSaveData

    DECLARE @ModifyObject NVARCHAR(50);
    DECLARE @ModifyType NVARCHAR(20);
    DECLARE @return_value INT;
    DECLARE @S_ReturnMessage NVARCHAR(100);
    DECLARE @IsCost INT = 0; 

    DECLARE @FieldsValueOld NVARCHAR(MAX);
    DECLARE @FieldsValueNew NVARCHAR(MAX);
    DECLARE @FieldsChanged NVARCHAR(MAX);
    DECLARE @IQCCheckinLotId CHAR(12)= '';
    DECLARE @XMStockMoveDetailId CHAR(12)= '';
    DECLARE @XMStockMoveMasterId CHAR(12)= '';

    SET @I_ReturnMessage = '';
    SET @I_IsNewRow = 0;
    SET @I_ExceptionFieldName = '';
    SET @ModifyObject = 'VendorDeliveryItem';   --这里必须要是当前操作的表名
    SET @ModifyType = '';
	
	--没有申请到主键就退出
    IF LTRIM(@I_PKId) = ''
    BEGIN
        SET @I_ReturnMessage = 'No PKId applied';
        RETURN -1;
    END;


    IF ISNULL(@XMDeliveryName, '') <> ''
    BEGIN 
		
        IF LEFT(@XMDeliveryName, 2) = '93' AND NOT EXISTS ( SELECT  *
                                                            FROM    dbo.VendorDeliveryItem
                                                            WHERE   MVendorDeliveryName = 'XM' + @XMDeliveryName AND LineSequence = @XMDeliveryLine )
        BEGIN 
            SET @I_ReturnMessage = 'ServerMessage: 送货单号[' + ISNULL(@XMDeliveryName, '') + ']在系统中不存在！';
            RETURN -1;
        END;
        
        IF LEFT(@XMDeliveryName, 2) = '45' AND NOT EXISTS ( SELECT  *
                                                            FROM    dbo.POItem
                                                            WHERE   MPOName = 'XM' + @XMDeliveryName AND ItemSequence = @XMDeliveryLine )
        BEGIN 
            SET @I_ReturnMessage = 'ServerMessage: 采购订单[' + ISNULL(@XMDeliveryName, '') + ']在系统中不存在！';
            RETURN -1;

        END;
        IF LEFT(@XMDeliveryName, 2) NOT IN ( '45', '93' )
        BEGIN 
            SET @I_ReturnMessage = 'ServerMessage: 单号[' + ISNULL(@XMDeliveryName, '') + ']在系统中不存在！';
            RETURN -1;
        END; 
		
    
    END; 

    IF EXISTS ( SELECT  *
                FROM    dbo.VendorDeliveryItem
                WHERE   VendorDeliveryItemId = @I_PKId )
    BEGIN
			--获更新前的记录
        EXEC SysGetTableFieldsCombine
            @ModifyObject ,
            @I_PKId ,
            @FieldsValueOld OUTPUT;

        SET @XMDeliveryName = 'XM' + @XMDeliveryName; 

        UPDATE  dbo.VendorDeliveryItem
        SET     SrmHeadid = @XMDeliveryName, SrmLineID = @XMDeliveryLine
        WHERE   VendorDeliveryItemId = @I_PKId;

        IF EXISTS ( SELECT  *
                    FROM    IQCCheckinLot
                    WHERE   Vendordeliveryitemid = @I_PKId AND ISNULL(IsCost, 0) = 0 )
        BEGIN 

            SELECT  @IsCost = IsCost
            FROM    IQCCheckinLot
            WHERE   Vendordeliveryitemid = @I_PKId; 

            IF ISNULL(@IsCost, 0) = 0
            BEGIN 

                UPDATE  dbo.IQCCheckinLot
                SET     CostDocNo = @XMDeliveryName, SrmpostMsg = @XMDeliveryLine, busi_date = GETDATE(),
                        busi_type = 'CGRK'
                WHERE   Vendordeliveryitemid = @I_PKId AND ISNULL(IsCost, 0) = 0;

                EXEC dbo.XM107_Common_BM_DoMethod
                    @I_Sender = '' , -- varchar(30)
                    @I_ReturnMessage = N'' , -- nvarchar(max)
                    @I_LanguageId = '' , -- char(1)
                    @I_PlugInCommand = '' , -- varchar(5)
                    @I_FiltCondition = N'' , -- nvarchar(max)
                    @I_OrBitUserId = '' , -- char(12)
                    @I_OrBitUserName = N'' , -- nvarchar(100)
                    @I_ResourceId = '' , -- char(12)
                    @I_ResourceName = N'' , -- nvarchar(100)
                    @I_PKId = '' , -- char(12)
                    @I_ParentPKId = '' , -- char(12)
                    @I_Parameter = N'' , -- nvarchar(100)
                    @VendorDeliveryName = @XMDeliveryName , -- varchar(30)
                    @busi_type = 'CGRK'; -- varchar(10)

            END; 
        END;
		
        IF EXISTS ( SELECT  *
                    FROM    IQCCheckinLot
                    WHERE   Vendordeliveryitemid = @I_PKId AND ISNULL(IsCost, 0) = 1 )
        BEGIN 

            SELECT  @IQCCheckinLotId = IQCCheckinLotId
            FROM    IQCCheckinLot
            WHERE   Vendordeliveryitemid = @I_PKId AND ISNULL(IsCost, 0) = 1;

            SELECT  @XMStockMoveDetailId = XMStockMoveDetailId, @XMStockMoveMasterId = XMStockMoveMasterId
            FROM    dbo.XMStockMoveDetail
            WHERE   FromTableId = @IQCCheckinLotId;

            IF EXISTS ( SELECT  *
                        FROM    [172.16.9.164].MID.dbo.XMStockMoveDetail a
                        INNER JOIN [172.16.9.164].MID.dbo.XMStockMoveMaster b ON b.XMStockMoveMasterId = a.XMStockMoveMasterId
                        WHERE   a.XMStockMoveDetailId = @XMStockMoveDetailId AND b.IsUpload = 1 )
            BEGIN 
                SET @I_ReturnMessage = '该单已经上传小米，不能修改';
                RETURN -1; 
            END;

			-- 修改中间库的单号为小米的457采购单号
            IF EXISTS ( SELECT  *
                        FROM    [172.16.9.164].MID.dbo.XMStockMoveDetail a
                        INNER JOIN [172.16.9.164].MID.dbo.XMStockMoveMaster b ON b.XMStockMoveMasterId = a.XMStockMoveMasterId
                        WHERE   a.XMStockMoveDetailId = @XMStockMoveDetailId AND b.IsUpload = 0 )
            BEGIN 
                UPDATE  dbo.IQCCheckinLot
                SET     CostDocNo = @XMDeliveryName, SrmpostMsg = @XMDeliveryLine, busi_date = GETDATE(),
                        busi_type = 'CGRK'
                WHERE   Vendordeliveryitemid = @I_PKId; 

                UPDATE  [172.16.9.164].MID.dbo.XMStockMoveMaster
                SET     remark2 = '原有单号:' + midoc_num, midoc_num = RIGHT(@XMDeliveryName,10), FailNum = 0
                WHERE   XMStockMoveMasterId = @XMStockMoveMasterId AND IsUpload = 0;

                UPDATE  [172.16.9.164].MID.dbo.XMStockMoveDetail
                SET     remark2 = '原有单号:' + midoc_num + '/' + midoc_row, midoc_num = RIGHT(@XMDeliveryName,10),
                        midoc_row = @XMDeliveryLine
                WHERE   XMStockMoveDetailId = @XMStockMoveDetailId;

                UPDATE  XMStockMoveDetail
                SET     remark2 = '原有单号:' + midoc_num + '/' + midoc_row, midoc_num = RIGHT(@XMDeliveryName,10),
                        midoc_row = @XMDeliveryLine
                WHERE   XMStockMoveDetailId = @XMStockMoveDetailId;

                UPDATE  dbo.XMStockMoveMaster
                SET     remark2 = '原有单号:' + midoc_num, midoc_num = RIGHT(@XMDeliveryName,10)
                WHERE   XMStockMoveMasterId = @XMStockMoveMasterId;
				
            END;
      
        END; 


        SET @ModifyType = 'Update';
			--获更新后的记录,并进行比较
        EXEC SysGetTableFieldsCombine
            @ModifyObject ,
            @I_PKId ,
            @FieldsValueNew OUTPUT;
        EXEC SysGetTableFieldsCompare
            @FieldsValueOld ,
            @FieldsValueNew ,
            @FieldsChanged OUTPUT;

    END;

    	--最后将所做的修改入修改历史中
    IF @FieldsChanged <> ''
        EXEC dbo.SysWriteInModifyHistory
            @ObjectName = @ModifyObject ,
            @TablePKId = @I_PKId ,
            @ModifyType = @ModifyType ,
            @UserName = @I_OrBitUserName ,
            @ModifyHistory = @FieldsChanged;

    RETURN 0;

END;
















