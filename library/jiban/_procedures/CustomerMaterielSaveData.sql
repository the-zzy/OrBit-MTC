-- =============================================
-- Author:		<1001815>
-- Create date: <01  7 2019  2:53PM>
-- Description:	为CustomerMateriel创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE dbo.CustomerMaterielSaveData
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
    @CustomerName NVARCHAR(50) = '' ,
    @ProductId CHAR(12) = '' ,
    @CustomerId CHAR(12) = '' ,
    @ProductName NVARCHAR(50) = '' ,
    @CustomerProductName NVARCHAR(50) = '' ,
	@FirstProject NVARCHAR(60) = '',
    @project NVARCHAR(50) = '' ,
    @CustomerProductNameDescribe NVARCHAR(200) = '' ,
    @Sku NVARCHAR(50) = '' ,
    @SkuDescribe NVARCHAR(200) = '' ,
    @CreateDate DATETIME = '' ,
    @IsCancel BIT = 0 ,
    @Extend1 NVARCHAR(50) = '' ,
    @Extend2 NVARCHAR(50) = '' ,
    @Extend3 NVARCHAR(50) = '' ,
    @Extend4 NVARCHAR(50) = '' ,
    @Extend5 NVARCHAR(50) = '' ,
    @PowerBoard VARCHAR(50) = '' ,
    @MESPowerBoard VARCHAR(50) = '' ,
    @MainBoard VARCHAR(50) = '' ,
    @MESMainBoard VARCHAR(50) = '' ,
    @TconBoard VARCHAR(100) = '' ,
    @MESTconBoard VARCHAR(50) = '' ,
    @OCBoard VARCHAR(100) = '' ,
    @MESOCBoard VARCHAR(50) = '' ,
    @StockQty INT = 0 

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

    DECLARE @FieldsValueOld NVARCHAR(MAX);
    DECLARE @FieldsValueNew NVARCHAR(MAX);
    DECLARE @FieldsChanged NVARCHAR(MAX);

    DECLARE @TxProductId CHAR(12) = '';
    DECLARE @SmProductId CHAR(12) = '';

    SET @I_ReturnMessage = '';
    SET @I_IsNewRow = 0;
    SET @I_ExceptionFieldName = '';
    SET @ModifyObject = 'CustomerMateriel';   --这里必须要是当前操作的表名
    SET @ModifyType = '';
	
	--没有申请到主键就退出
    IF LTRIM(@I_PKId) = ''
    BEGIN
        SET @I_ReturnMessage = 'No PKId applied';
        RETURN -1;
    END;

	--各种规则检查段开始
	--判断是否有命名冲突
    /*IF EXISTS ( SELECT  1
                FROM    CustomerMateriel
                WHERE   ProductName = @ProductName AND CustomerProductName = @CustomerProductName AND CustomerMaterielId <> @I_PKId AND IsCancel = 0 )
    BEGIN
        SET @I_ReturnMessage = '已存在此客户物料对应关系';
        SET @I_ExceptionFieldName = 'CustomerName';
        RETURN -1;
    END;*/


    /*SET @CustomerName = '小米通讯技术有限公司';

    SELECT  @CustomerId = CustomerId
    FROM    Customer
    WHERE   CustomerAbbr = @CustomerName;*/

    SELECT  @ProductId = ProductId
    FROM    Product
    WHERE   prdname = @ProductName;

    IF NOT EXISTS ( SELECT  CustomerMaterielId
                    FROM    CustomerMateriel
                    WHERE   CustomerMaterielId = @I_PKId )
    BEGIN

        IF EXISTS ( SELECT  *
                    FROM    dbo.CustomerMateriel
    WHERE   ProductName = @ProductName )
        BEGIN 
            SET @I_ReturnMessage = '该料号已有对应的客户料号，不能维护成多对一关系！';
            SET @I_ExceptionFieldName = 'CustomerName';
            RETURN -1;
        END; 

        --IF EXISTS ( SELECT  *
        --            FROM    dbo.CustomerMateriel
        --            WHERE   CustomerProductName = @CustomerProductName )
        --BEGIN 
        --    SET @I_ReturnMessage = '该料号已有对应的客户料号，不能维护成多对一关系！';
        --    SET @I_ExceptionFieldName = 'CustomerName';
        --    RETURN -1;
        --END; 


        INSERT  INTO CustomerMateriel ( CustomerMaterielId, ProductId, CustomerId, CustomerName, ProductName,
                                        CustomerProductName,FirstProject, project, CustomerProductNameDescribe, Sku, SkuDescribe,
                                        PowerBoard, MainBoard, TconBoard, OCBoard, MESPowerBoard, MESMainBoard,
                                        MESTconBoard, MESOCBoard, CreateDate, IsCancel, Extend1, Extend2, Extend3,
                                        Extend4, Extend5, StockQty, CreateUserId )
        VALUES  ( @I_PKId, @ProductId, @CustomerId, @CustomerName, @ProductName, @CustomerProductName,@FirstProject, @project,
                  @CustomerProductNameDescribe, @Sku, @SkuDescribe, @PowerBoard, @MainBoard, @TconBoard, @OCBoard,
                  @MESPowerBoard, @MESMainBoard, @MESTconBoard, @MESOCBoard, GETDATE(), @IsCancel, @Extend1, @Extend2,
                  @Extend3, @Extend4, @Extend5, ISNULL(@StockQty, 0), @I_OrBitUserId );

        SELECT  @TxProductId = ProductId
        FROM    [192.168.0.246].OrBitXICH.dbo.Product
        WHERE   productname_ = @ProductName;

        IF ISNULL(@TxProductId, '') <> '' AND NOT EXISTS ( SELECT   1
                                                           FROM     [192.168.0.246].OrBitXICH.dbo.CustomerMateriel
                                                           WHERE    ProductName = @ProductName AND CustomerProductName = @CustomerProductName )
        BEGIN
            INSERT  INTO [192.168.0.246].OrBitXICH.dbo.CustomerMateriel ( CustomerMaterielId, ProductId, CustomerId,
                                                                          CustomerName, ProductName, CustomerProductName,
                                                                          FirstProject,project, CustomerProductNameDescribe, Sku,
                                                                          SkuDescribe, PowerBoard, MainBoard, TconBoard,
                                                                          OCBoard, MESPowerBoard, MESMainBoard,
                                                                          MESTconBoard, MESOCBoard, CreateDate, IsCancel,
                                                                          Extend1, Extend2, Extend3, Extend4, Extend5,
                                                                          StockQty )
            VALUES  ( @I_PKId, @TxProductId, 'CUS1000002TV', '小米通讯技术有限公司', @ProductName, @CustomerProductName,@FirstProject, @project,
                      @CustomerProductNameDescribe, @Sku, @SkuDescribe, @PowerBoard, @MainBoard, @TconBoard, @OCBoard,
                      @MESPowerBoard, @MESMainBoard, @MESTconBoard, @MESOCBoard, GETDATE(), @IsCancel, @Extend1,
                      @Extend2, @Extend3, @Extend4, @Extend5, ISNULL(@StockQty, 0) );
        END;

        SELECT  @SmProductId = ProductId
        FROM    [172.16.8.111].OrBitXIZC.dbo.Product
        WHERE   prdname = @ProductName;

        IF ISNULL(@SmProductId, '') <> '' AND NOT EXISTS ( SELECT   1
                                                           FROM     [172.16.8.111].OrBitXIZC.dbo.CustomerMateriel
                                                           WHERE    ProductName = @ProductName AND CustomerProductName = @CustomerProductName )
        BEGIN
            INSERT  INTO [172.16.8.111].OrBitXIZC.dbo.CustomerMateriel ( CustomerMaterielId, ProductId, CustomerId,
                                                                         CustomerName, ProductName, CustomerProductName,
                                                                         FirstProject,project, CustomerProductNameDescribe, Sku,
                                                                         SkuDescribe, PowerBoard, MainBoard, TconBoard,
                                                                         OCBoard, MESPowerBoard, MESMainBoard,
                                                                         MESTconBoard, MESOCBoard, CreateDate, IsCancel,
                                                                         Extend1, Extend2, Extend3, Extend4, Extend5,
                                                                         StockQty )
            VALUES  ( @I_PKId, @SmProductId, 'CUS10000043U', '小米通讯技术有限公司', @ProductName, @CustomerProductName,@FirstProject, @project,
                      @CustomerProductNameDescribe, @Sku, @SkuDescribe, @PowerBoard, @MainBoard, @TconBoard, @OCBoard,
                      @MESPowerBoard, @MESMainBoard, @MESTconBoard, @MESOCBoard, GETDATE(), @IsCancel, @Extend1,
                      @Extend2, @Extend3, @Extend4, @Extend5, ISNULL(@StockQty, 0) );
        END;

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
			--获更新前的记录
        EXEC SysGetTableFieldsCombine
            @ModifyObject ,
            @I_PKId ,
            @FieldsValueOld OUTPUT;

			PRINT @ProductId

        UPDATE  CustomerMateriel
        SET     CustomerName = @CustomerName, ProductId = @ProductId, CustomerId = @CustomerId,
                ProductName = @ProductName, CustomerProductName = @CustomerProductName,FirstProject = @FirstProject, project = @project,
                CustomerProductNameDescribe = @CustomerProductNameDescribe, Sku = @Sku, SkuDescribe = @SkuDescribe,
                PowerBoard = @PowerBoard, MainBoard = @MainBoard, TconBoard = @TconBoard, OCBoard = @OCBoard,
                Extend1 = @Extend1, Extend2 = @Extend2, Extend3 = @Extend3, Extend4 = @Extend4, Extend5 = @Extend5,
                MESPowerBoard = @MESPowerBoard, MESMainBoard = @MESMainBoard, MESTconBoard = @MESTconBoard,
                MESOCBoard = @MESOCBoard, StockQty = @StockQty, CreateUserId=@I_OrBitUserId
        WHERE   CustomerMaterielId = @I_PKId;

        SELECT  @TxProductId = ProductId
        FROM    [192.168.0.246].OrBitXICH.dbo.Product
        WHERE   productname_ = @ProductName;

        IF ISNULL(@TxProductId, '') <> '' AND EXISTS ( SELECT   1
                                                       FROM     [192.168.0.246].OrBitXICH.dbo.CustomerMateriel
                                                       WHERE    ProductName = @ProductName AND CustomerProductName = @CustomerProductName )
        BEGIN
            UPDATE  [192.168.0.246].OrBitXICH.dbo.CustomerMateriel
            SET     ProductId = @TxProductId, ProductName = @ProductName, CustomerProductName = @CustomerProductName,FirstProject = @FirstProject,
                    project = @project, CustomerProductNameDescribe = @CustomerProductNameDescribe, Sku = @Sku,
                    SkuDescribe = @SkuDescribe, PowerBoard = @PowerBoard, MainBoard = @MainBoard, TconBoard = @TconBoard,
                    OCBoard = @OCBoard, Extend1 = @Extend1, Extend2 = @Extend2, Extend3 = @Extend3, Extend4 = @Extend4,
                    Extend5 = @Extend5, MESPowerBoard = @MESPowerBoard, MESMainBoard = @MESMainBoard,
                    MESTconBoard = @MESTconBoard, MESOCBoard = @MESOCBoard, StockQty = @StockQty
            WHERE   ProductName = @ProductName AND CustomerProductName = @CustomerProductName;
        END;

        IF ISNULL(@TxProductId, '') <> '' AND NOT EXISTS ( SELECT   1
  FROM     [192.168.0.246].OrBitXICH.dbo.CustomerMateriel
                                                           WHERE    ProductName = @ProductName AND CustomerProductName = @CustomerProductName )
        BEGIN
            INSERT  INTO [192.168.0.246].OrBitXICH.dbo.CustomerMateriel ( CustomerMaterielId, ProductId, CustomerId,
                                                                          CustomerName, ProductName, CustomerProductName,
                                                                          FirstProject,project, CustomerProductNameDescribe, Sku,
                                                                          SkuDescribe, PowerBoard, MainBoard, TconBoard,
                                                                          OCBoard, MESPowerBoard, MESMainBoard,
                                                                          MESTconBoard, MESOCBoard, CreateDate, IsCancel,
                                                                          Extend1, Extend2, Extend3, Extend4, Extend5,
                                                                          StockQty )
            VALUES  ( @I_PKId, @TxProductId, 'CUS1000002TV', '小米通讯技术有限公司', @ProductName, @CustomerProductName,@FirstProject, @project,
                      @CustomerProductNameDescribe, @Sku, @SkuDescribe, @PowerBoard, @MainBoard, @TconBoard, @OCBoard,
                      @MESPowerBoard, @MESMainBoard, @MESTconBoard, @MESOCBoard, GETDATE(), @IsCancel, @Extend1,
                      @Extend2, @Extend3, @Extend4, @Extend5, ISNULL(@StockQty, 0) );
        END;

        SELECT  @SmProductId = ProductId
        FROM    [172.16.8.111].OrBitXIZC.dbo.Product
        WHERE   prdname = @ProductName;

        IF ISNULL(@SmProductId, '') <> '' AND EXISTS ( SELECT   1
                                                       FROM     [172.16.8.111].OrBitXIZC.dbo.CustomerMateriel
                                                       WHERE    ProductName = @ProductName AND CustomerProductName = @CustomerProductName )
        BEGIN
            UPDATE  [172.16.8.111].OrBitXIZC.dbo.CustomerMateriel
            SET     ProductId = @SmProductId, ProductName = @ProductName, CustomerProductName = @CustomerProductName,
                    FirstProject = @FirstProject,project = @project, CustomerProductNameDescribe = @CustomerProductNameDescribe, Sku = @Sku,
                    SkuDescribe = @SkuDescribe, PowerBoard = @PowerBoard, MainBoard = @MainBoard, TconBoard = @TconBoard,
                    OCBoard = @OCBoard, Extend1 = @Extend1, Extend2 = @Extend2, Extend3 = @Extend3, Extend4 = @Extend4,
                    Extend5 = @Extend5, MESPowerBoard = @MESPowerBoard, MESMainBoard = @MESMainBoard,
                    MESTconBoard = @MESTconBoard, MESOCBoard = @MESOCBoard, StockQty = @StockQty
            WHERE   ProductName = @ProductName AND CustomerProductName = @CustomerProductName
        END;

        IF ISNULL(@SmProductId, '') <> '' AND NOT EXISTS ( SELECT   1
                                                           FROM     [172.16.8.111].OrBitXIZC.dbo.CustomerMateriel
                                                           WHERE    ProductName = @ProductName AND CustomerProductName = @CustomerProductName )
        BEGIN
            INSERT  INTO [172.16.8.111].OrBitXIZC.dbo.CustomerMateriel ( CustomerMaterielId, ProductId, CustomerId,
                                                                         CustomerName, ProductName, CustomerProductName,
                                                                         FirstProject,project, CustomerProductNameDescribe, Sku,
                                                                         SkuDescribe, PowerBoard, MainBoard, TconBoard,
                                                                         OCBoard, MESPowerBoard, MESMainBoard,
                                                                         MESTconBoard, MESOCBoard, CreateDate, IsCancel,
                            Extend1, Extend2, Extend3, Extend4, Extend5,
                                                                         StockQty )
            VALUES  ( @I_PKId, @SmProductId, 'CUS10000043U', '小米通讯技术有限公司', @ProductName, @CustomerProductName,@FirstProject, @project,
                      @CustomerProductNameDescribe, @Sku, @SkuDescribe, @PowerBoard, @MainBoard, @TconBoard, @OCBoard,
                      @MESPowerBoard, @MESMainBoard, @MESTconBoard, @MESOCBoard, GETDATE(), @IsCancel, @Extend1,
                      @Extend2, @Extend3, @Extend4, @Extend5, ISNULL(@StockQty, 0) );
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
        EXEC [dbo].[SysWriteInModifyHistory]
            @ObjectName = @ModifyObject ,
            @TablePKId = @I_PKId ,
            @ModifyType = @ModifyType ,
            @UserName = @I_OrBitUserName ,
            @ModifyHistory = @FieldsChanged;

    RETURN 0;

END;













