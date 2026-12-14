
-- =============================================
-- Author:		<1001714>
-- Create date: <03  3 2020 11:01AM>
-- Description:	为MIPOProduct创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MIPOProductSaveData]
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
    @ProductId VARCHAR(12) = '' ,
    @ProductName VARCHAR(30) = '' ,
    @Vendor_ProductDesc NVARCHAR(200) = '' ,
    @Vendor_ProductKey VARCHAR(50) = ''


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

    SET @I_ReturnMessage = '';
    SET @I_IsNewRow = 0;
    SET @I_ExceptionFieldName = '';
    SET @ModifyObject = 'MIPOProduct';   --这里必须要是当前操作的表名
    SET @ModifyType = '';
	
	--没有申请到主键就退出
    IF LTRIM(@I_PKId) = ''
    BEGIN
        SET @I_ReturnMessage = 'No PKId applied';
        RETURN -1;
    END;

	--各种规则检查段开始
	--判断是否有命名冲突
	-- if exists(select XXXXId from XXXX 
	--	where XXXXName=@XXXXName and XXXId  != @I_PKId)		
	--	begin
	--		set @I_ReturnMessage='NamingConflicts'
	--		set @I_ExceptionFieldName='XXXName'
	--		return -1
	--	end
    DECLARE @txproductid CHAR(12) = '';
    DECLARE @smproductid CHAR(12) = '';

    IF NOT EXISTS ( SELECT  *
                    FROM    dbo.Product
                    WHERE   prdname = @ProductName )
    BEGIN 
        SET @I_ReturnMessage = '兆驰料号在系统中不存在！';
        RETURN -1;
    END; 

    SELECT  @ProductId = ProductId
    FROM    dbo.Product(NOLOCK)
    WHERE   prdname = @ProductName; 

    IF ISNULL(@ProductId, '') = ''
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:兆驰料号不存在，请检查！';
        RETURN -1;
    END;

    IF EXISTS ( SELECT  *
                FROM    MIPOProduct
                WHERE   ProductId = @ProductId AND MIPOProductId <> @I_PKId )
    BEGIN 
        SET @I_ReturnMessage = '兆驰料号在表中已存在！';
        RETURN -1;
    END; 


    IF EXISTS ( SELECT  *
                FROM    dbo.MIPOProduct
                WHERE   Vendor_ProductKey = @Vendor_ProductKey AND MIPOProductId <> @I_PKId ) AND @ProductName NOT LIKE '7%'
    BEGIN 
        SET @I_ReturnMessage = '小米料号在表中已存在！';
        RETURN -1;
    END; 


    IF NOT EXISTS ( SELECT  MIPOProductId
                    FROM    dbo.MIPOProduct
                    WHERE   MIPOProductId = @I_PKId )
    BEGIN
		
        IF CHARINDEX('小米', @Vendor_ProductDesc) > 0
        BEGIN
            INSERT  INTO dbo.MIPOProduct ( ProductId, CustomerId, MIPOProductId, Vendor_ProductDesc, Vendor_ProductKey,
                                           CreateDate )
            VALUES  ( @ProductId, 'CUS1000002PU', @I_PKId, @Vendor_ProductDesc, @Vendor_ProductKey, GETDATE() );

            IF EXISTS ( SELECT  1
                        FROM    [192.168.0.246].OrBitXICH.dbo.Product
                        WHERE   productname_ = @ProductName )
            BEGIN
				
                SELECT  @txproductid = ProductId
                FROM    [192.168.0.246].OrBitXICH.dbo.Product
                WHERE   productname_ = @ProductName;

                INSERT  INTO [192.168.0.246].OrBitXICH.dbo.MIPOProduct ( MIPOProductId, CustomerId, ProductId,
                                                                         Vendor_ProductKey, Vendor_ProductDesc, IsCancel,
                                                                         CreateDate )
                VALUES  ( @I_PKId, 'CUS1000002TV', @txproductid, @Vendor_ProductKey, @Vendor_ProductDesc, 0, GETDATE() );
            END;

            IF EXISTS ( SELECT  1
                        FROM    [172.16.8.111].OrBitXIZC.dbo.Product
                        WHERE   prdname = @ProductName )
            BEGIN
				
                SELECT  @smproductid = ProductId
                FROM    [172.16.8.111].OrBitXIZC.dbo.Product
                WHERE   prdname = @ProductName;

                INSERT  INTO [172.16.8.111].OrBitXIZC.dbo.MIPOProduct ( MIPOProductId, CustomerId, ProductId,
                                                                        Vendor_ProductKey, Vendor_ProductDesc, IsCancel,
                                                                        CreateDate )
                VALUES  ( @I_PKId, 'CUS10000043U', @smproductid, @Vendor_ProductKey, @Vendor_ProductDesc, 0, GETDATE() );
            END;


        END;
        ELSE
        BEGIN
            INSERT  INTO dbo.MIPOProduct ( ProductId, CustomerId, MIPOProductId, Vendor_ProductDesc, Vendor_ProductKey,
                                           CreateDate )
            VALUES  ( @ProductId, 'CUS1000004PA', @I_PKId, @Vendor_ProductDesc, @Vendor_ProductKey, GETDATE() );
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

			--获取更新前的料号信息
		--DECLARE @oldProductName NVARCHAR(20);
		--DECLARE @smPKID CHAR(12);  --数码主键ID
		--SELECT  @oldProductName = b.prdname FROM MIPOProduct a INNER JOIN product b ON b.ProductId = a.ProductId WHERE  MIPOProductId = @I_PKId;
		--SELECT @smPKID=a.MIPOProductId FROM [172.16.8.111].OrBitXIZC.dbo.MIPOProduct a INNER JOIN [172.16.8.111].OrBitXIZC.dbo.Product b ON b.ProductId = a.ProductId
		--WHERE b.prdname=@oldProductName

        UPDATE  dbo.MIPOProduct
        SET     ProductId = @ProductId, Vendor_ProductDesc = @Vendor_ProductDesc, Vendor_ProductKey = @Vendor_ProductKey,
                CreateDate = GETDATE()
        WHERE   MIPOProductId = @I_PKId;



        SELECT  @smproductid = ProductId
        FROM    [172.16.8.111].OrBitXIZC.dbo.Product
        WHERE   prdname = @ProductName;

		PRINT @ProductName
        IF ISNULL(@smproductid, '') <> ''
        BEGIN
			
    --        IF NOT EXISTS ( SELECT  1
    --                        FROM    [172.16.8.111].OrBitXIZC.dbo.MIPOProduct
    --                        WHERE   MIPOProductId=@I_PKId ) AND CHARINDEX('小米', @Vendor_ProductDesc) > 0
    --        BEGIN
				--PRINT @smproductid
    --            INSERT  INTO [172.16.8.111].OrBitXIZC.dbo.MIPOProduct ( MIPOProductId, CustomerId, ProductId,
    --                                                                    Vendor_ProductKey, Vendor_ProductDesc, IsCancel,
    --                                                                    CreateDate )
    --            VALUES  ( @I_PKId, 'CUS10000043U', @smproductid, @Vendor_ProductKey, @Vendor_ProductDesc, 0, GETDATE() );
    --        END;
    --        ELSE
            BEGIN
				PRINT '222'
                UPDATE  [172.16.8.111].OrBitXIZC.dbo.MIPOProduct
                SET     ProductId = @smproductid, Vendor_ProductDesc = @Vendor_ProductDesc,
                        Vendor_ProductKey = @Vendor_ProductKey, CreateDate = GETDATE()
                WHERE   MIPOProductId = @I_PKId;
            END;
        END;

        SELECT  @txproductid = ProductId
        FROM    [192.168.0.246].OrBitXICH.dbo.Product
        WHERE   productname_ = @ProductName;

        IF ISNULL(@txproductid, '') <> ''
        BEGIN
			
            --IF NOT EXISTS ( SELECT  1
            --                FROM    [192.168.0.246].OrBitXICH.dbo.MIPOProduct
            --                WHERE   ProductId = @txproductid ) AND CHARINDEX('小米', @Vendor_ProductDesc) > 0
            --BEGIN
            --    INSERT  INTO [192.168.0.246].OrBitXICH.dbo.MIPOProduct ( MIPOProductId, CustomerId, ProductId,
            --                                                             Vendor_ProductKey, Vendor_ProductDesc, IsCancel,
            --                                                             CreateDate )
            --    VALUES  ( @I_PKId, 'CUS1000002TV', @txproductid, @Vendor_ProductKey, @Vendor_ProductDesc, 0, GETDATE() );
            --END;
            --ELSE
            BEGIN
                UPDATE  [192.168.0.246].OrBitXICH.dbo.MIPOProduct
                SET     ProductId = @txproductid, Vendor_ProductDesc = @Vendor_ProductDesc,
                        Vendor_ProductKey = @Vendor_ProductKey, CreateDate = GETDATE()
                WHERE   MIPOProductId = @I_PKId;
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
        EXEC [dbo].[SysWriteInModifyHistory]
            @ObjectName = @ModifyObject ,
            @TablePKId = @I_PKId ,
            @ModifyType = @ModifyType ,
            @UserName = @I_OrBitUserName ,
            @ModifyHistory = @FieldsChanged;

    RETURN 0;

END;












