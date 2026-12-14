
-- =============================================
-- Author:		<1001942>
-- Create date: <08 10 2023  6:26PM>
-- Description:	为KDCraftBOMItem创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[KDCraftMOItemSaveData]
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
    @MOItemId CHAR(12) = '' ,
    @LineSequence NVARCHAR(30) = '' ,
    @MtcComponent NVARCHAR(50) = '' ,
    @ProductName NVARCHAR(50) = '' ,
    @UOMName NVARCHAR(50) = '' ,
    @ItemQtyRequired DECIMAL(18, 3) = 0 ,
    @BOMQtyRequired DECIMAL(18, 3) = 0 ,
    @SKDQty DECIMAL(18, 3) = 0 ,
    @AssembleQty DECIMAL(18, 3) = 0 ,
    @MainboardModuleQty DECIMAL(18, 3) = 0 ,
    @AccessoryModuleQty DECIMAL(18, 3) = 0 ,
    @KeypadModuleQty DECIMAL(18, 3) = 0 ,
    @RearCoverModuleQty DECIMAL(18, 3) = 0 ,
    @SKDPackMaterialsQty DECIMAL(18, 3) = 0 ,
    @MaterialLayering NVARCHAR(50) = '' ,
    @Remark NVARCHAR(200) = ''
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
    SET @ModifyObject = 'KDCraftMOItem';   --这里必须要是当前操作的表名
    SET @ModifyType = '';

    DECLARE @ProductId CHAR(12) = '';
    DECLARE @UOMId CHAR(12) = '';
	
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

    IF @SKDQty > @ItemQtyRequired
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:SKD用量不能高于工单总用量！';
        RETURN -1;
    END;

    SELECT  @ProductId = ProductId
    FROM    dbo.Product
    WHERE   prdname = @ProductName;

    SELECT  @UOMId = UOMId
    FROM    dbo.UOM
    WHERE   UOMName = @UOMName;

    IF NOT EXISTS ( SELECT  KDCraftMOItemId
                    FROM    dbo.KDCraftMOItem
                    WHERE   KDCraftMOItemId = @I_PKId )
    BEGIN
		
        SET @I_ReturnMessage = 'ServerMessage:不允许新增！';
        RETURN -1;

        INSERT  INTO dbo.KDCraftMOItem ( KDCraftMOItemId, KDCraftMOSettingId, MOItemId, ProductId, UOMId, LineSequence,
                                         MtcComponent, ItemQtyRequired, BOMQtyRequired, SKDQty, AssembleQty,
                                         MainboardModuleQty, AccessoryModuleQty, KeypadModuleQty, RearCoverModuleQty,
                                         SKDPackMaterialsQty, MaterialLayering, Remark, CreateUserId )
        VALUES  ( @I_PKId, @I_ParentPKId, @MOItemId, @ProductId, @ItemQtyRequired, @UOMId, @MtcComponent, @LineSequence,
                  @BOMQtyRequired, @SKDQty, @AssembleQty, @MainboardModuleQty, @AccessoryModuleQty, @KeypadModuleQty,
                  @RearCoverModuleQty, @SKDPackMaterialsQty, @MaterialLayering, @Remark, @I_OrBitUserId );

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

        UPDATE  dbo.KDCraftMOItem
        SET     ProductId = @ProductId, UOMId = @UOMId, LineSequence = @LineSequence, MtcComponent = @MtcComponent,
                ItemQtyRequired = @ItemQtyRequired, AssembleQty = @ItemQtyRequired - ISNULL(@SKDQty, 0),
                SKDQty = @SKDQty, MainboardModuleQty = @MainboardModuleQty, AccessoryModuleQty = @AccessoryModuleQty,
                KeypadModuleQty = @KeypadModuleQty, RearCoverModuleQty = @RearCoverModuleQty,
                SKDPackMaterialsQty = @SKDPackMaterialsQty, MaterialLayering = @MaterialLayering, Remark = @Remark
        WHERE   KDCraftMOItemId = @I_PKId;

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









