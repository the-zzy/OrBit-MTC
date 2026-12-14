
-- =============================================
-- Author:		<1001942>
-- Create date: <08 12 2021  4:50PM>
-- Description:	为AutoReadingCodeSettingItem创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[AutoReadingCodeSettingItemSaveData]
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
    @AutoReadingCodeSettingId CHAR(12) = '' ,
    @VendorProductNameHead VARCHAR(50) = '' ,
    @VendorProductNameTailer VARCHAR(50) = '' ,
    @VendorProductNameInclude VARCHAR(50) = '' ,
    @VendorProductNameLength INT = NULL ,
    @VendorProductNameSubstring VARCHAR(10) = '' ,
    @ProductionDateCodeHead VARCHAR(50) = '' ,
    @ProductionDateCodeTailer VARCHAR(50) = '' ,
    @ProductionDateCodeInclude VARCHAR(50) = '' ,
    @ProductionDateCodeLength INT = NULL ,
    @ProductionDateCodeSubstring VARCHAR(10) = '' ,
    @ProductionLotNOHead VARCHAR(50) = '' ,
    @ProductionLotNOTailer VARCHAR(50) = '' ,
    @ProductionLotNOInclude VARCHAR(50) = '' ,
    @ProductionLotNOLength INT = NULL ,
    @ProductionLotNOSubstring VARCHAR(10) = '' ,
    @QuantityHead VARCHAR(50) = '' ,
    @QuantityTailer VARCHAR(50) = '' ,
    @QuantityInclude VARCHAR(50) = '' ,
    @QuantityLength INT = NULL ,
    @QuantitySubstring VARCHAR(10) = '' ,
    @CreateUserId CHAR(12) = '' ,
    @Createdate DATETIME = NULL 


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
    SET @ModifyObject = 'AutoReadingCodeSettingItem';   --这里必须要是当前操作的表名
    SET @ModifyType = '';
	
	--没有申请到主键就退出
    IF LTRIM(@I_PKId) = ''
    BEGIN
        SET @I_ReturnMessage = 'No PKId applied';
        RETURN -1;
    END;

	DECLARE @VendorId CHAR(12) = '';

	--各种规则检查段开始
	--判断是否有命名冲突
	-- if exists(select XXXXId from XXXX 
	--	where XXXXName=@XXXXName and XXXId  != @I_PKId)		
	--	begin
	--		set @I_ReturnMessage='NamingConflicts'
	--		set @I_ExceptionFieldName='XXXName'
	--		return -1
	--	end

	IF @VendorProductNameSubstring <> '' AND CHARINDEX('|',@VendorProductNameSubstring) = 0
	BEGIN
		SET @I_ReturnMessage = 'ServerMessage:料号截取必须包含|'
		RETURN -1;
	END

	IF @ProductionDateCodeSubstring <> '' AND CHARINDEX('|',@ProductionDateCodeSubstring) = 0
	BEGIN
		SET @I_ReturnMessage = 'ServerMessage:周期截取必须包含|'
		RETURN -1;
	END

	IF @ProductionLotNOSubstring <> '' AND CHARINDEX('|',@ProductionLotNOSubstring) = 0
	BEGIN
		SET @I_ReturnMessage = 'ServerMessage:批次截取必须包含|'
		RETURN -1;
	END

	IF @QuantitySubstring <> '' AND CHARINDEX('|',@QuantitySubstring) = 0
	BEGIN
		SET @I_ReturnMessage = 'ServerMessage:数量截取必须包含|'
		RETURN -1;
	END


    IF NOT EXISTS ( SELECT  AutoReadingCodeSettingItemId
                    FROM    AutoReadingCodeSettingItem
                    WHERE   AutoReadingCodeSettingItemId = @I_PKId )
    BEGIN
		
		SELECT @VendorId = VendorId FROM dbo.AutoReadingCodeSetting WHERE AutoReadingCodeSettingId = @I_ParentPKId

        INSERT  INTO dbo.AutoReadingCodeSettingItem ( AutoReadingCodeSettingItemId, AutoReadingCodeSettingId, VendorId,
                                                      VendorProductNameHead, VendorProductNameTailer,
                                                      VendorProductNameInclude, VendorProductNameSubstring,
                                                      VendorProductNameLength, ProductionDateCodeHead,
                                                      ProductionDateCodeTailer, ProductionDateCodeInclude,
                                                      ProductionDateCodeSubstring, ProductionDateCodeLength,
                                                      ProductionLotNOHead, ProductionLotNOTailer, ProductionLotNOInclude,
                                                      ProductionLotNOSubstring, ProductionLotNOLength, QuantityHead,
                                                      QuantityTailer, QuantityInclude, QuantitySubstring, QuantityLength,
                                                      CreateUserId, CreateDate )
        VALUES  ( @I_PKId, @I_ParentPKId, @VendorId,@VendorProductNameHead, @VendorProductNameTailer, @VendorProductNameInclude,
                  @VendorProductNameSubstring, @VendorProductNameLength, @ProductionDateCodeHead,
                  @ProductionDateCodeTailer, @ProductionDateCodeInclude, @ProductionDateCodeSubstring,
                  @ProductionDateCodeLength, @ProductionLotNOHead, @ProductionLotNOTailer, @ProductionLotNOInclude,
                  @ProductionLotNOSubstring, @ProductionLotNOLength, @QuantityHead, @QuantityTailer, @QuantityInclude,
                  @QuantitySubstring, @QuantityLength, @I_OrBitUserId, GETDATE() );
       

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

        UPDATE  AutoReadingCodeSettingItem
        SET     VendorProductNameHead = @VendorProductNameHead, VendorProductNameTailer = @VendorProductNameTailer,
                VendorProductNameInclude = @VendorProductNameInclude,
                VendorProductNameSubstring = @VendorProductNameSubstring,
                VendorProductNameLength = @VendorProductNameLength, ProductionDateCodeHead = @ProductionDateCodeHead,
                ProductionDateCodeTailer = @ProductionDateCodeTailer,
                ProductionDateCodeInclude = @ProductionDateCodeInclude,
                ProductionDateCodeSubstring = @ProductionDateCodeSubstring,
                ProductionDateCodeLength = @ProductionDateCodeLength, ProductionLotNOHead = @ProductionLotNOHead,
                ProductionLotNOTailer = @ProductionLotNOTailer, ProductionLotNOInclude = @ProductionLotNOInclude,
                ProductionLotNOSubstring = @ProductionLotNOSubstring, ProductionLotNOLength = @ProductionLotNOLength,
                QuantityHead = @QuantityHead, QuantityTailer = @QuantityTailer, QuantityInclude = @QuantityInclude,
                QuantitySubstring = @QuantitySubstring, QuantityLength = @QuantityLength
        WHERE   AutoReadingCodeSettingItemId = @I_PKId;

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











