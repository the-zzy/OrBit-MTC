
-- =============================================
-- Author:		<OrBit benson>
-- Create date: <2016-04-05>
-- Description:	为MiscDeliveryItem创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MiscDeliveryItemSaveData]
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
    @VendorDeliveryItemId VARCHAR(12) = '' ,
    @vendordeliveryid VARCHAR(12) = '' ,
    @ProductId CHAR(12) = '' ,
    @ProductName NVARCHAR(30) = '' ,
    @ProductDescription NVARCHAR(200) = '' ,
    @ItemQtyDelivery DECIMAL(18, 4) = 0 ,
    @ItemQtyReceived DECIMAL(18, 4) = 0 ,
    @ItemQtyRejected DECIMAL(18, 4) = 0 ,
    @NStartedQty DECIMAL(18, 4) = 0 ,
    @ItemQtyPrinted DECIMAL(18, 4) = 0 ,
    @StandardQtyOfLot DECIMAL(18, 4) = 0 ,
    @StandardLotQtyOfBox INT = 0 ,
    @sappostcode VARCHAR(10) = '' ,
    @poid VARCHAR(12) = '' ,
    @poitemid VARCHAR(12) = '' ,
    @poname VARCHAR(20) = '' ,
    @LGORT NVARCHAR(50) = '',
	@Vendor_Productkey VARCHAR(50)=''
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

    DECLARE @FieldsValueOld NVARCHAR(MAX);
    DECLARE @FieldsValueNew NVARCHAR(MAX);
    DECLARE @FieldsChanged NVARCHAR(MAX);
    DECLARE @ponum VARCHAR(10)= '';
    DECLARE @poline VARCHAR(10)= '';


    SET @I_ReturnMessage = '';
    SET @I_IsNewRow = 0;
    SET @I_ExceptionFieldName = '';
    SET @ModifyObject = 'VendorDeliveryItem';   --这里必须要是当前操作的表名
    SET @ModifyType = '';

    DECLARE @VendorId CHAR(12);
    SET @VendorId = '';

	IF ISNULL(@ProductId,'') =''
	   SELECT @ProductId = productid,@ProductDescription = ProductDescription 
	   FROM product WHERE prdname = @ProductName
   

    IF ISNULL(@ProductId,'') =''
	 BEGIN
       SET @I_ReturnMessage = '请输入正确的料号'+ @ProductName + ISNULL(@ProductId,'');
        RETURN -1;
	 end

	--没有申请到主键就退出
    IF LTRIM(@I_PKId) = ''
    BEGIN
        SET @I_ReturnMessage = 'No PKId applied';
        RETURN -1;
    END;

	
    SELECT  @VendorId = VendorId
    FROM    VendorDelivery
    WHERE   VendorDeliveryId = @I_ParentPKId;

	IF EXISTS ( SELECT 1 FROM dbo.VendorDeliveryItem WHERE VendorDeliveryItemId = @I_PKId AND ISNULL(VendordeliveryResitemid,'') <> '' )
	BEGIN
		SET @I_ReturnMessage = 'ServerMessage:该行已点收，不允许修改！'
		RETURN -1;
	END

    IF NOT EXISTS ( SELECT  1
                    FROM    VendorDelivery
                    WHERE   VendorDeliveryStatus IN ( '00', '10' ) AND VendorDeliveryId = @I_ParentPKId )
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:送货单已经审核，不允许新增或修改送货项目!';
        RETURN -1;
    END;

    IF EXISTS ( SELECT  1
                FROM    VendorDeliveryItemLot
                WHERE   VendorDeliveryItemId = @I_PKId )
    BEGIN 
        IF EXISTS ( SELECT  1
                    FROM    VendorDeliveryItem
                    WHERE   VendorDeliveryItemId = @I_PKId AND ProductId <> @ProductId )
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:已启动批号，不能修改【产品编码】！';
            RETURN -1;
        END; 
    END;
	
    IF EXISTS ( SELECT  1
                FROM    (
                          SELECT    SUM(LotQty) AS Itemqty, VendorDeliveryItemId
                          FROM      dbo.VendorDeliveryItemLot
                          WHERE     ( VendorDeliveryItemId = @I_PKId )
                          GROUP BY  VendorDeliveryItemId
                        ) AS t1
                WHERE   ( Itemqty > @ItemQtyDelivery ) )
    BEGIN 
        SET @I_ReturnMessage = 'ServerMessage:[本次送货数量]不能小于[项目已启动标签总数量]';
        RETURN -1;
    END;
  

    IF EXISTS ( SELECT  *
                FROM    dbo.MIPOProduct
                WHERE   ProductId = @ProductId ) AND @I_OrBitUserName <> '1001942'
    BEGIN 
        SET @I_ReturnMessage = 'ServerMessage:小米料号，不能使用物料申请单！';
        RETURN -1;
    END; 


	
    IF NOT EXISTS ( SELECT  VendorDeliveryItemId
                    FROM    VendorDeliveryItem
                    WHERE   VendorDeliveryItemId = @I_PKId )
    BEGIN
        INSERT  INTO VendorDeliveryItem ( VendorDeliveryItemId, VendorDeliveryId, VendorId, ProductId, ItemQtyDelivery,
                                          SapPostCode, Lgort )
        VALUES  ( @I_PKId, @I_ParentPKId, @VendorId, @ProductId, @ItemQtyDelivery, @sappostcode, @LGORT );
				  
        SET @I_IsNewRow = 1;		
        SET @ModifyType = 'Insert';
		--获取刚刚插入的记录
        EXEC SysGetTableFieldsCombine
            @ModifyObject ,
            @I_PKId ,
            @FieldsChanged OUTPUT;

    END;
    ELSE
    BEGIN	
        EXEC SysGetTableFieldsCombine
            @ModifyObject ,
            @I_PKId ,
            @FieldsValueOld OUTPUT;

        UPDATE  VendorDeliveryItem
        SET     ProductId = @ProductId, ItemQtyDelivery = @ItemQtyDelivery, SapPostCode = @sappostcode, Lgort = @LGORT
        WHERE   ( dbo.VendorDeliveryItem.VendorDeliveryItemId = @I_PKId ); 
  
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
        EXEC [dbo].[SysWriteInModifyHistory]
            @ObjectName = @ModifyObject ,
            @TablePKId = @I_PKId ,
            @ModifyType = @ModifyType ,
            @UserName = @I_OrBitUserName ,
            @ModifyHistory = @FieldsChanged;

    RETURN 0;

END;




--SELECT * FROM product WHERE prdname ='307122R1AF1'