
-- =============================================
-- Author:		<1001714>
-- Create date: <01  6 2020  8:07PM>
-- Description:	为BrazilMatIssueItem创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[BrazilMatIssueItemSaveData]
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
    @MOId CHAR(12) = '' ,
    @MOName VARCHAR(30) = '' ,
    @ProductName VARCHAR(50) = ''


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
    DECLARE @CustomerId VARCHAR(20)= '';
    DECLARE @GoodsRuleId VARCHAR(20)= '';
	DECLARE @MaterialIssuanceID VARCHAR(12)=''

    DECLARE @FieldsValueOld NVARCHAR(MAX);
    DECLARE @FieldsValueNew NVARCHAR(MAX);
    DECLARE @FieldsChanged NVARCHAR(MAX);

    SET @I_ReturnMessage = '';
    SET @I_IsNewRow = 0;
    SET @I_ExceptionFieldName = '';
    SET @ModifyObject = 'BrazilMatIssueItem';   --这里必须要是当前操作的表名
    SET @ModifyType = '';
	
	--没有申请到主键就退出
    IF LTRIM(@I_PKId) = ''
    BEGIN
        SET @I_ReturnMessage = 'No PKId applied';
        RETURN -1;
    END;
   
    IF ISNULL(@MOId, '') <> ''
    	SELECT @MOName = RIGHT(MOName, 10) FROM MO WHERE MOId = @MOId;

    IF LTRIM(@MOName) = ''
    BEGIN
        SET @I_ReturnMessage = '工单号必须输入';
        RETURN -1;
    END;

    IF NOT EXISTS ( SELECT  *
                    FROM    dbo.MO(NOLOCK)
                    WHERE   MOName = '00' + @MOName )
    BEGIN 
        SET @I_ReturnMessage = '工单号在系统中不存在！';
        RETURN -1;
    END; 
    ELSE
    BEGIN 
        SELECT  @MOId = MOId
        FROM    dbo.MO(NOLOCK)
        WHERE   MOName = '00' + @MOName;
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

    SELECT  @CustomerId = CustomerId
    FROM    dbo.BrazilMatIssue (NOLOCK)
    WHERE   BrazilMatIssueId = @I_ParentPKId;

    IF EXISTS ( SELECT  *
                FROM    dbo.MOItem a ( NOLOCK )
                LEFT JOIN dbo.GoodsRule b ( NOLOCK ) ON b.ProductId = a.ProductId AND b.CustomerId = @CustomerId
                WHERE   a.MOId = @MOId AND b.ProductId IS NULL )
    BEGIN 
		
        DECLARE @InsQty INT= 0;
		-- 未设置安全库存和最小包装的物料
        DECLARE @TempGoodsRuleIns TABLE
        (
          Seq INT IDENTITY(1, 1) ,
          GoodsRuleId VARCHAR(20) DEFAULT '' ,
          CustomerId VARCHAR(20) ,
          ProductId VARCHAR(20),
		  Packingqty DECIMAL(18,4),
		  INDEX IDX_TempGoodsRuleIns_ProductId NONCLUSTERED ( ProductId )
        );

		-- 配置表ID
        DECLARE @TempGoodsRuleId TABLE
            (
              Seq INT ,
              GoodsRuleId VARCHAR(20)
            );

        
        INSERT  INTO @TempGoodsRuleIns ( CustomerId, ProductId )
                SELECT DISTINCT
                        @CustomerId AS CustomerId, a.ProductId
                FROM    dbo.MOItem a ( NOLOCK )
                LEFT JOIN dbo.GoodsRule b ( NOLOCK ) ON b.ProductId = a.ProductId AND b.CustomerId = @CustomerId
                WHERE   a.MOId = @MOId AND b.ProductId IS NULL;
               
        UPDATE a 
        SET a.Packingqty = b.StandardQtyOfLot 
        FROM @TempGoodsRuleIns a
		INNER JOIN (
			SELECT TOP 1 t1.productid,t1.StandardQtyOfLot   
			FROM vendordeliveryitemlot t1
			INNER JOIN @TempGoodsRuleIns t2 ON t2.ProductId = t1.Productid
		) b ON b.Productid = a.ProductId;
			      
	   

        SELECT  @InsQty = MAX(Seq)
        FROM    @TempGoodsRuleIns;

        INSERT  INTO @TempGoodsRuleId ( Seq, GoodsRuleId )
                EXEC dbo.SysGetObjectPKIdBatch
                    @ObjectId = '' ,
                    @ObjectName = N'GoodsRule' ,
                    @RowCount = @InsQty;

        UPDATE  a
        SET     a.GoodsRuleId = b.GoodsRuleId
        FROM    @TempGoodsRuleIns a
        INNER JOIN @TempGoodsRuleId b ON b.Seq = a.Seq;		
		
        INSERT  INTO dbo.GoodsRule ( GoodsRuleId, FactoryId, CustomerId, ProductId, ProductName, LGORT, PackingQty,
                                     SafeStockQty, IsCancel, CreateUserId, ModifyUserId, ModifyDate, CreateDate )
                SELECT  a.GoodsRuleId, 'FAC10000000L', a.CustomerId, a.ProductId, b.prdname, '' AS LGORT,
                        a.Packingqty AS PackingQty, 0 AS SafeStockQty, 0 AS IsCancel, @I_OrBitUserId AS CreateUserId,
                        '' AS ModifyUserId, '' AS ModifyDate, GETDATE() AS CreateDate
                FROM    @TempGoodsRuleIns a
                LEFT JOIN dbo.Product b ( NOLOCK ) ON b.ProductId = a.ProductId
                LEFT JOIN dbo.GoodsRule t ( NOLOCK ) ON t.ProductId = a.ProductId AND t.CustomerId = a.CustomerId
                WHERE   t.ProductId IS NULL;
				--SELECT productid MAX(lotqty) FROM dbo.VendorDeliveryItemLot 
		    UPDATE a SET a.Packingqty = b.packingqty FROM GoodsRule a
		      INNER JOIN (SELECT  t1.productid,MAX(lotqty) packingqty  FROM vendordeliveryitemlot t1
			                  INNER JOIN GoodsRule t2 ON t2.ProductId = t1.Productid GROUP BY t1.Productid) b ON b.Productid = a.ProductId
              WHERE a.PackingQty = 0

       --- SET @I_ReturnMessage = '该工单有物料未设置最小包装和安全库存，请前往设置！';
        ---RETURN -1;

    END; 
   
    IF NOT EXISTS ( SELECT  BrazilMatIssueItemId
                    FROM    BrazilMatIssueItem
                    WHERE   BrazilMatIssueItemId = @I_PKId )
    BEGIN
        INSERT  INTO BrazilMatIssueItem ( BrazilMatIssueItemId, BrazilMatIssueId, MOId )
        VALUES  ( @I_PKId, @I_ParentPKId, @MOId );

		IF EXISTS(SELECT TOP 1 1 FROM dbo.MaterialIssuanceMO a
		    INNER JOIN dbo.MaterialIssuance b ON b.MaterialIssuanceID = a.MaterialIssuanceId AND b.ToWorkcenterId = 'WKC1000001L1'
			 WHERE a.moid = @moid)
	    BEGIN
            SELECT TOP 1 @MaterialIssuanceID = b.MaterialIssuanceid FROM   dbo.MaterialIssuanceMO a
		     INNER JOIN dbo.MaterialIssuance b ON b.MaterialIssuanceID = a.MaterialIssuanceId AND b.ToWorkcenterId = 'WKC1000001L1'
			 WHERE a.moid = @moid ORDER BY a.CreateDate DESC
             UPDATE dbo.BrazilMatIssue SET MaterialIssuanceID = @MaterialIssuanceID
			    WHERE BrazilMatIssueId = @I_ParentPKId AND ISNULL(MaterialIssuanceID,'') =''
		end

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

        UPDATE  BrazilMatIssueItem
        SET     MOId = @MOId
        WHERE   BrazilMatIssueItemId = @I_PKId;

		IF EXISTS(SELECT TOP 1 1 FROM dbo.MaterialIssuanceMO a
		    INNER JOIN dbo.MaterialIssuance b ON b.MaterialIssuanceID = a.MaterialIssuanceId AND b.ToWorkcenterId = 'WKC1000001L1'
			 WHERE a.moid = @moid)
	    BEGIN
            SELECT TOP 1 @MaterialIssuanceID = b.MaterialIssuanceid FROM   dbo.MaterialIssuanceMO a
		     INNER JOIN dbo.MaterialIssuance b ON b.MaterialIssuanceID = a.MaterialIssuanceId AND b.ToWorkcenterId = 'WKC1000001L1'
			 WHERE a.moid = @moid ORDER BY a.CreateDate DESC
             UPDATE dbo.BrazilMatIssue SET MaterialIssuanceID = @MaterialIssuanceID
			    WHERE BrazilMatIssueId = @I_ParentPKId AND ISNULL(MaterialIssuanceID,'') =''
		end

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


SELECT * FROM BrazilMatIssue