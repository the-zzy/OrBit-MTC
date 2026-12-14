
-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2009.4.20>
-- Description:	<保存Customer，支持Insert以
-- 及Update以及规则检查>
-- =============================================
CREATE PROCEDURE [dbo].[MESDeliveryOrderSaveData]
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
--以上12个变量为服务固定接口参数，必须在每一个Save过程中实现。

--以下参与必须与该元对象数据在MetadataField表中提供的字段一一对应。
--警告:	以下变量请一定要赋以默认值，否则前台程序会报错
--提示：元数据在MetadataField表中提供的所有字段必须全部包含在Save过程中
--      否则会导致因在更新时为参数不找到出前台程序报错。>
    @AffirmDate DATETIME = NULL ,
    @AffirmUserName NVARCHAR(50) = '' ,
    @ContainerNumber NVARCHAR(50) = '' ,
    @CreateDate DATETIME = NULL ,
    @CreateUserName NVARCHAR(50) = '' ,
    @CustomerName NVARCHAR(100) = '' ,
    @DeliveryDriver NVARCHAR(200) = '' ,
    @DeliveryNote NVARCHAR(200) = '' ,
    @DeliveryOrderId CHAR(12) = '' ,
    @DeliveryOrderType NVARCHAR(50) = '' ,
    @DeliveryPlannedDate DATETIME = NULL ,
    @FactoryName NVARCHAR(100) = '' ,
    @LicensePlate NVARCHAR(200) = '' ,
    @MESDOName NVARCHAR(200) = '' ,
    @MESStatus NVARCHAR(100) = '' ,
    @ModifyDate DATETIME = NULL ,
    @SAPDOName NVARCHAR(500) = '' ,
    @SAPMessage NVARCHAR(800) = '' ,
    @SAPStatus NVARCHAR(500) = '' ,
    @UpNumber INT = 0 ,
    @ShippingAddress NVARCHAR(100)= ''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    SET NOCOUNT ON;
		--初始化一些变量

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
    SET @ModifyObject = 'DeliveryOrder';   --这里必须要是当前操作的表名
    SET @ModifyType = '';

	--没有申请到主键就退出
    IF LTRIM(@I_PKId) = ''
    BEGIN
        SET @I_ReturnMessage = 'No PKId applied';
        RETURN -1;
    END;

		--if ISNULL(@DeliveryDriver,'')=''
		--begin
		--	set @I_ReturnMessage ='ServerMessage:请输入司机!'
		--	return -1
		--end

		--if ISNULL(@LicensePlate,'')=''
		--begin
		--	set @I_ReturnMessage ='ServerMessage:请输入车牌号!'
		--	return -1
		--end

		--if ISNULL(@ContainerNumber,'')=''
		--begin
		--	set @I_ReturnMessage ='ServerMessage:请输入柜号!'
		--	return -1
		--end


		--获更新前的记录
    EXEC SysGetTableFieldsCombine
        @ModifyObject ,
        @I_PKId ,
        @FieldsValueOld OUTPUT;

		--更新
    UPDATE  DeliveryOrder
    SET     DeliveryDriver = @DeliveryDriver, LicensePlate = @LicensePlate, ContainerNumber = @ContainerNumber,
            UpNumber = @UpNumber
    WHERE   DeliveryOrderId = @I_PKId; 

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

	--最后将所做的修改写入修改历史中
    IF @FieldsChanged <> ''
        EXEC [dbo].[SysWriteInModifyHistory]
            @ObjectName = @ModifyObject ,
            @TablePKId = @I_PKId ,
            @ModifyType = @ModifyType ,
            @UserName = @I_OrBitUserName ,
            @ModifyHistory = @FieldsChanged;

    RETURN 0;

END;






