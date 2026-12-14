-- =============================================
-- Author:		<Phoenix>
-- Create date: <12 10 2016  9:58AM>
-- Description:	为ToolManage创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE dbo.ToolManageSaveData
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
    @ToolNumber NVARCHAR(50) = '' ,
    @ToolDescription NVARCHAR(200) = '' ,
    @ToolStatus NVARCHAR(10) = '1' ,
    @ToolTypeId CHAR(12) = '' ,
    @ToolType NVARCHAR(50) = '' ,
    @ToolModel NVARCHAR(100) = '' ,
    @WorkcenterId CHAR(12) = '' ,
    @WorkcenterName NVARCHAR(50) = '' ,
    @Side CHAR(10) = '' ,
    @InStorage BIT = 1 ,
    @AssetNumber NVARCHAR(50) = '' ,
    @StorageLocation NVARCHAR(50) = '' ,
    @CustomerId CHAR(12) = '' ,
    @CustomerName NVARCHAR(100) = '' ,
    @ProductId CHAR(12) = '' ,
    @ProductName NVARCHAR(100) = '' ,
    @PurchaseDate DATETIME = NULL ,
    @Manufacturer NVARCHAR(50) = '' ,
    @CanuseNumber INT = 0 ,
    @WarningNumber INT = 0 ,
    @Size NVARCHAR(50) = '' ,
    @Ply NVARCHAR(50) = '' ,
    @Remark NVARCHAR(100) = '' ,
    @LefttopTension DECIMAL = 0 ,
    @LeftdownTension DECIMAL = 0 ,
    @RighttopTension DECIMAL = 0 ,
    @RightdownTension DECIMAL = 0 ,
    @MiddleTension DECIMAL = 0 ,
    @ModifyUserId CHAR(12) = '' ,
    @CreateUserId CHAR(12) = '' ,
    @ModifyDate DATETIME = '' ,
    @DeleteFlag CHAR(1) = '' ,
    @qty DECIMAL(18, 4) = 0 ,
    @SteelArk VARCHAR(3) = '' ,
    @SteelRack VARCHAR(3) = '' ,
    @PersonNumber NVARCHAR(50) = '' ,
    @PersonName NVARCHAR(50) = '' ,
    @TProductId CHAR(12) = '' ,
    @ProductName_ NVARCHAR(50) = ''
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
    DECLARE @workcnterid VARCHAR(12)= '';

    DECLARE @FieldsValueOld NVARCHAR(MAX);
    DECLARE @FieldsValueNew NVARCHAR(MAX);
    DECLARE @FieldsChanged NVARCHAR(MAX);

    SET @I_ReturnMessage = '';
    SET @I_IsNewRow = 0;
    SET @I_ExceptionFieldName = '';
    SET @ModifyObject = 'ToolManage';   --这里必须要是当前操作的表名
    SET @ModifyType = '';
    DECLARE @ToolManageRecordId CHAR(12) = '';

    DECLARE @OLDLefttopTension DECIMAL= 0;
    DECLARE @OLDLeftdownTension DECIMAL= 0;
    DECLARE @OLDRighttopTension DECIMAL= 0; 
    DECLARE @OLDRightdownTension DECIMAL= 0; 
    DECLARE @OLDMiddleTension DECIMAL= 0;
   
	--SET @WarningNumber = CONVERT(INT, @WarningNumber);
   
	--没有申请到主键就退出
    IF LTRIM(@I_PKId) = ''
    BEGIN
        SET @I_ReturnMessage = 'No PKId applied';
        RETURN -1;
    END;
    IF ISNULL(@WorkcenterId, '') = ''
    BEGIN
        SELECT TOP 1
                @WorkcenterId = a.WorkcenterId
        FROM    Workcenter a WITH ( NOLOCK )
        INNER JOIN SysUser b WITH ( NOLOCK ) ON b.UserId = @I_OrBitUserId AND b.DivisionId = a.Divisionid
        WHERE   a.IsActivity = 1; 
    END;
--    IF ISNULL(@WorkcenterId, '') = ''
--    BEGIN
--    SET @I_ReturnMessage = 'ServerMessage:请先定义有效的部门别！';
--        RETURN -1;
--    END;

	--各种规则检查段开始
	--判断是否有命名冲突
    IF EXISTS ( SELECT  [ToolManageId]
                FROM    [dbo].[ToolManage]
                WHERE   [ToolNumber] = @ToolNumber AND [ToolManageId] != @I_PKId )
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:工具编号已存在！';
        SET @I_ExceptionFieldName = 'ToolNumber';
        RETURN -1;
    END;

    IF @ToolTypeId IN ( 'URC1000000T8', 'URC1000000O9' )
    BEGIN
	    --信息必填校验 alter by LZH 2023.07.04
        IF ISNULL(@ToolNumber, '') = ''
            SET @I_ReturnMessage = 'ServerMessage:夹具编号不能为空！';
        IF ISNULL(@ToolTypeId, '') = ''
            SET @I_ReturnMessage = 'ServerMessage:工具类型描述不能为空！';		    	
        IF ISNULL(@ToolModel, '') = ''
            SET @I_ReturnMessage = 'ServerMessage:工具型号不能为空！';	
        IF ISNULL(@Side, '') = ''
            SET @I_ReturnMessage = 'ServerMessage:A/B面不能为空！';	
        IF ISNULL(@ProductId, '') = ''
            SET @I_ReturnMessage = 'ServerMessage:料号不能为空！';	
        IF ISNULL(@PurchaseDate, '') = ''
            SET @I_ReturnMessage = 'ServerMessage:购买日期不能为空！';	
        IF ISNULL(@Manufacturer, '') = ''
            SET @I_ReturnMessage = 'ServerMessage:制造商不能为空！';	
        IF ISNULL(@SteelArk, '') = ''
            SET @I_ReturnMessage = 'ServerMessage:钢网柜不能为空！';	
        IF ISNULL(@SteelRack, '') = ''
            SET @I_ReturnMessage = 'ServerMessage:钢网架不能为空！';	
	    /*IF ISNULL(@WarningNumber, 0) = 0
	    	SET @I_ReturnMessage = '预警次数不能为空！'*/	
        IF ISNULL(@LefttopTension, 0) = 0
            SET @I_ReturnMessage = 'ServerMessage:左上角张力不能为空！';	
        IF ISNULL(@LeftdownTension, 0) = 0
            SET @I_ReturnMessage = 'ServerMessage:左下角张力不能为空！';	
        IF ISNULL(@RightdownTension, 0) = 0
            SET @I_ReturnMessage = 'ServerMessage:右下角张力不能为空！';	
        IF ISNULL(@RighttopTension, 0) = 0
            SET @I_ReturnMessage = 'ServerMessage:右上角张力不能为空！';	
        IF ISNULL(@MiddleTension, 0) = 0
            SET @I_ReturnMessage = 'ServerMessage:中间张力不能为空！';
        IF ISNULL(@PersonNumber, '') = ''
            SET @I_ReturnMessage = 'ServerMessage:检验员不能为空！';
        IF ISNULL(@TProductId, '') = ''
            SET @I_ReturnMessage = 'ServerMessage:品号不能为空！';	    	
	    
        IF ISNULL(@I_ReturnMessage, '') <> ''
            RETURN -1;
	    
        IF @SteelArk <> '' AND @SteelRack <> ''
            SET @StorageLocation = '1#2FGW/' + @SteelArk + '_' + @SteelRack;

        IF @SteelArk = '' AND @SteelRack = ''
            SET @StorageLocation = '';
           
                  
    END

	IF ISNULL(@ToolTypeId,'') = ''
	BEGIN
	    SET @I_ReturnMessage = 'ServerMessage:工具类型不能为空！';	  
		RETURN -1;
	END
   
    IF ISNULL(@PersonNumber, '') <> ''
    BEGIN
        IF NOT EXISTS ( SELECT  1
                        FROM    dbo.PersonInfo
                        WHERE   PersonNumber = @PersonNumber )
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:检验员工号无效，请检查！';
            SET @I_ExceptionFieldName = 'QCOperator';
            RETURN -1;
        END;   	
    END;
	
    IF NOT EXISTS ( SELECT  ToolManageId
                    FROM    ToolManage
                    WHERE   ToolManageId = @I_PKId )
    BEGIN
	    --新钢网首次测试张力小于35时是否可以判定NG（正常使用标准是大于30），系统自动判定   
        IF @LefttopTension < 35 OR @LeftdownTension < 35 OR @RighttopTension < 35 OR @RightdownTension < 35 OR @MiddleTension < 35 OR @LefttopTension > 50 OR @LeftdownTension > 50 OR @RighttopTension > 50 OR @RightdownTension > 50 OR @MiddleTension > 50
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:钢网张力只能在35-50之间！';
            RETURN -1;
        END;	
		
        IF ISNULL(@WarningNumber, 0) = 0
        BEGIN
            SET @WarningNumber = CASE WHEN @ToolType = '钢网' THEN 100000
                                      WHEN @ToolType = '钢网' THEN 100000
                                      WHEN @ToolType = '刮刀' THEN 300000
                                      WHEN @ToolType = '测试工具' THEN 500000
									  WHEN @ToolType = '套模' THEN 10000
                                      ELSE 5000000
                                 END;
									  
        END;
	    	    
        INSERT  INTO ToolManage ( ToolManageId, ToolNumber, ToolDescription, ToolStatus, ToolTypeId, ToolModel, Side,
                                  InStorage, AssetNumber, StorageLocation, CustomerId, ProductId, WorkcenterId,
                                  PurchaseDate, Manufacturer, CanuseNumber, WarningNumber, Size, Ply, Remark,
                                  LefttopTension, LeftdownTension, RighttopTension, RightdownTension, MiddleTension,
                                  CreateUserId, CreateDate, qty, QCOperator, TProductId )
        VALUES  ( @I_PKId, @ToolNumber, @ToolDescription, CASE WHEN @ToolStatus = '可用' THEN '1'
                                                               WHEN @ToolStatus = '停用' THEN '2'
                                                               WHEN @ToolStatus = '报废' THEN '3'
                                                               ELSE '1'
                                                          END, @ToolTypeId, @ToolModel, @Side, @InStorage, @AssetNumber,
                  @StorageLocation, @CustomerId, @ProductId, @WorkcenterId, @PurchaseDate, @Manufacturer, @CanuseNumber,
                  @WarningNumber, @Size, @Ply, @Remark, @LefttopTension, @LeftdownTension, @RighttopTension,
                  @RightdownTension, @MiddleTension, @I_OrBitUserId, GETDATE(), @qty, @PersonNumber, @TProductId );

        IF @ToolTypeId IN ( 'URC1000000T8', 'URC1000000O9' )
        BEGIN
			
            EXEC [dbo].[SysGetObjectPKId]
                '' ,
                'ToolManageRecord' ,
                @ToolManageRecordId OUTPUT;
            INSERT  INTO dbo.ToolManageRecord ( ToolManageRecordId, ToolManageId, ActionType, LefttopTension,
                                                LeftdownTension, RighttopTension, RightdownTension, MiddleTension,
                                                CreateUserId, CreateDate )
            VALUES  ( @ToolManageRecordId, @I_PKId, 'INSERT', @LefttopTension, @LeftdownTension, @RighttopTension,
                      @RightdownTension, @MiddleTension, @I_OrBitUserId, GETDATE() );
	
        END;

        SET @I_IsNewRow = 1;		
        SET @ModifyType = 'Insert';
		--获取刚刚插入的记录
        EXEC SysGetTableFieldsCombine
            @ModifyObject ,
            @I_PKId ,
            @FieldsChanged OUTPUT;

    END
    ELSE
    BEGIN
		--获更新前的记录
        EXEC SysGetTableFieldsCombine
            @ModifyObject ,
            @I_PKId ,
            @FieldsValueOld OUTPUT;

        IF @ToolTypeId IN ( 'URC1000000T8', 'URC1000000O9' )
        BEGIN

            SELECT  @OLDLefttopTension = ISNULL(LefttopTension, 0), @OLDLeftdownTension = ISNULL(LeftdownTension, 0),
                    @OLDRighttopTension = ISNULL(RighttopTension, 0), @OLDRightdownTension = ISNULL(RightdownTension, 0),
                    @OLDMiddleTension = ISNULL(MiddleTension, 0)
            FROM    dbo.ToolManage
            WHERE   ToolManageId = @I_PKId;

            IF @OLDLefttopTension <> ISNULL(@LefttopTension, 0) OR @OLDLeftdownTension <> ISNULL(@LeftdownTension, 0) OR @OLDRighttopTension <> ISNULL(@RighttopTension,
                                                                                                        0) OR @OLDRightdownTension <> ISNULL(@RightdownTension,
                                                                                                        0) OR @OLDMiddleTension <> ISNULL(@MiddleTension,
                                                                                                        0)
            BEGIN

                EXEC [dbo].[SysGetObjectPKId]
                    '' ,
                    'ToolManageRecord' ,
                    @ToolManageRecordId OUTPUT;
                INSERT  INTO dbo.ToolManageRecord ( ToolManageRecordId, ToolManageId, ActionType, LefttopTension,
                                                    LeftdownTension, RighttopTension, RightdownTension, MiddleTension,
                                                    CreateUserId, CreateDate )
                VALUES  ( @ToolManageRecordId, @I_PKId, 'UPDATE', @LefttopTension, @LeftdownTension, @RighttopTension,
                          @RightdownTension, @MiddleTension, @I_OrBitUserId, GETDATE() );
            END;
        END;

		IF @ToolTypeId='URC1000000OC'
		BEGIN 
			IF EXISTS (SELECT 1 FROM SMTPalletFixtureAccept WHERE FixtureName=@ToolNumber AND IsCancel=0 )
			BEGIN  
				UPDATE SMTPalletFixtureAccept SET AcceptQty=@qty  WHERE FixtureName=@ToolNumber AND IsCancel=0 
			END  
		END 

        UPDATE  ToolManage
        SET     ToolNumber = @ToolNumber, ToolDescription = @ToolDescription,
                ToolStatus = CASE WHEN @ToolStatus = '可用' THEN '1'
                                  WHEN @ToolStatus = '停用' THEN '2'
                                  WHEN @ToolStatus = '报废' THEN '3'
                                  ELSE '1'
                             END, ToolTypeId = @ToolTypeId, ToolModel = @ToolModel, Side = @Side, InStorage = @InStorage,
                AssetNumber = @AssetNumber, StorageLocation = @StorageLocation, CustomerId = @CustomerId,
                ProductId = @ProductId, WorkcenterId = @WorkcenterId, PurchaseDate = @PurchaseDate,
                Manufacturer = @Manufacturer, CanuseNumber = @CanuseNumber, WarningNumber = @WarningNumber, Size = @Size,
                Ply = @Ply, Remark = @Remark,--CONVERT(NVARCHAR(100),@LefttopTension)+','+CONVERT(NVARCHAR(100),@LeftdownTension) +','+CONVERT(NVARCHAR(100),@RighttopTension) +','+CONVERT(NVARCHAR(100),@RightdownTension) ,
                LefttopTension = @LefttopTension, LeftdownTension = @LeftdownTension, RighttopTension = @RighttopTension,
                RightdownTension = @RightdownTension, MiddleTension = @MiddleTension, ModifyUserId = @I_OrBitUserId,
                ModifyDate = GETDATE(), qty = @qty, QCOperator = @PersonNumber, TProductId = @TProductId
        WHERE   ToolManageId = @I_PKId;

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

    END

	IF NOT EXISTS(SELECT 1 FROM dbo.ToolManageItem WHERE ToolManageID = @I_PKId AND Productid = @ProductId) AND ISNULL(@ProductId,'') !=''
	BEGIN
		
		DECLARE @ToolManageItemId CHAR(12) = ''

		EXEC [dbo].[SysGetObjectPKId]
                    '' ,
                    'ToolManageItem' ,
                    @ToolManageItemId OUTPUT;

	    INSERT dbo.ToolManageItem(ToolManageItemID, ToolManageID, Productid, CreateUserid, CreateDate)
	    VALUES
	    (   @ToolManageItemId,       -- ToolManageItemID - char(12)
	        @I_PKId,       -- ToolManageID - char(12)
	        @ProductId,       -- Productid - char(12)
	        @I_OrBitUserId,       -- CreateUserid - char(12)
	        GETDATE() -- CreateDate - datetime
	        )
	END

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









