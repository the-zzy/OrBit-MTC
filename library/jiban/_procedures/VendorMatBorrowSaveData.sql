
-- =============================================
-- Author:		<1001714>
-- Create date: <06 29 2020  7:28PM>
-- Description:	为VendorMatBorrow创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[VendorMatBorrowSaveData]
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_IsNewRow bit = 0 output,				--向客户端报告是否是新行
@I_ExceptionFieldName nvarchar(100)='' output, --向客户端报告引起冲突的字段
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKId char(12) = '',				--主键
@I_SourcePKId char(12)='',			--执行拷贝时传入的源主键  
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)='',		--插件参数
--以上变量为服务固定接口参数，必须在每一个Save过程中实现。

--以下参与必须与该元对象数据在MetadataField表中提供的字段一一对应。

--警告:	以下变量请一定要赋以默认值，否则前台程序会报错
--提示：元数据在MetadataField表中提供的所有字段必须全部包含在Save过程中
--      否则会导致因在更新时为参数不找到出前台程序报错。>
--提示：以下是用户变量定义段，如有用户变量定义段，请将上面@I_Parameter nvarchar(100)=''后面加上,号！
@VendorId  char(12)='',
@CreateUserId  char(12)='',
@BorrowType  NVARCHAR(10)='',
@MatBorrowName  varchar(20)='',
@LGORT  varchar(10)='',
@Operator  varchar(10)='',
@RMDocNo  varchar(20)='',
@VendorName VARCHAR(20)=''


--用户变量结束
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行SaveData,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解SaveData过程如何编写，请参考我们提供的示例_SampleProjectSaveData

	declare @ModifyObject nvarchar(50)
	declare @ModifyType nvarchar(20)
	declare	@return_value int
	declare @S_ReturnMessage nvarchar(100)

	

    DECLARE @SNCounter BIGINT; 
    DECLARE @CurrYear VARCHAR(10);
    DECLARE @CurrMonth VARCHAR(10);
    DECLARE @CurrDay VARCHAR(10);

    DECLARE @VendorMatBorrowid CHAR(12);


	declare @FieldsValueOld nvarchar(max)
	declare @FieldsValueNew nvarchar(max)
	declare @FieldsChanged nvarchar(max)


	SELECT  @CurrDay = CONVERT(VARCHAR(10), GETDATE(), 120), @CurrYear = LEFT(@CurrDay, 4),
            @CurrMonth = SUBSTRING(@CurrDay, 6, 2);

	set @I_ReturnMessage=''
	set @I_IsNewRow = 0
	set @I_ExceptionFieldName=''
	set @ModifyObject='VendorMatBorrow'   --这里必须要是当前操作的表名
	set @ModifyType =''
	
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end


	--各种规则检查段开始
	--判断是否有命名冲突
    IF NOT EXISTS ( SELECT  1
                    FROM    dbo.PersonInfo
                    WHERE   PersonNumber = @Operator AND IsActivity = 1 )
    BEGIN
        SET @I_ReturnMessage = '工号不存在或非法，请重新输入！';
		RETURN -1;
    END;

    IF NOT EXISTS ( SELECT  1
                    FROM    Workcenter
                    WHERE   WorkcenterName = @LGORT )
    BEGIN
        SET @I_ReturnMessage = '库位不存在或非法，请重新输入！';
        RETURN -1; 
    END;

    IF ISNULL(@VendorId, '') = ''
    BEGIN
        SET @I_ReturnMessage = '供应商代码不存在或非法，请重新输入！';
		RETURN -1;
    END;

	SELECT  @VendorId = VendorId
    FROM    dbo.Vendor
    WHERE   VendorName = @VendorName;

    if not exists(SELECT VendorMatBorrowId FROM VendorMatBorrow WHERE VendorMatBorrowId=@I_PKId)
		BEGIN
        
		EXEC dbo.TxnBase_GetSNCounter_New
        @SNCounterName = N'借机单号' , -- nvarchar(50)
        @CounterType = N'JJDH' , -- nvarchar(50)
        @OwnerId = N'JJDH' , -- nvarchar(30)
        @Year = @CurrYear , -- char(4)
        @Month = @CurrMonth , -- char(2)
        @Week = '' , -- char(2)
        @Day = '' , -- char(2)
        @SNCounter = @SNCounter OUTPUT;
		SELECT  @MatBorrowName = 'JJDH' + @CurrYear + @CurrMonth + RIGHT('00000' + CAST(@SNCounter AS VARCHAR(50)), 5);

		Insert into VendorMatBorrow(
				 VendorId,
				 CreateUserId,
				 BorrowType,
				 MatBorrowName,
				 LGORT,
				 Operator,
				 VendorMatBorrowId,
				 RMDocNo,
				 CreateDate
      )Values(
				 @VendorId,
				 @I_OrBitUserId,
				 CASE @BorrowType when '借出' THEN 1 WHEN '归还' THEN 2 end,
				 @MatBorrowName,
				 @LGORT,
				 @Operator,
				 @I_PKId,
				 @RMDocNo,
				 GETDATE())

			set @I_IsNewRow=1		
			set @ModifyType='Insert'
			--获取刚刚插入的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

		end
        else
		begin
			--获更新前的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

				Update VendorMatBorrow set 
			    VendorId=@VendorId,
			    CreateUserId=@CreateUserId,
			  BorrowType  =CASE @BorrowType when '借出' THEN 1 WHEN '归还' THEN 2 end,
			    --MatBorrowName=@MatBorrowName,
			    LGORT=@LGORT,
			    Operator=@Operator,
			    RMDocNo=@RMDocNo WHERE VendorMatBorrowId=@I_PKId

			 set @ModifyType='Update'
			--获更新后的记录,并进行比较
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueNew output
			EXEC	SysGetTableFieldsCompare @FieldsValueOld,@FieldsValueNew,@FieldsChanged OUTPUT

		end

    	--最后将所做的修改入修改历史中
		if @FieldsChanged<>''
		EXEC	[dbo].[SysWriteInModifyHistory]
				@ObjectName = @ModifyObject,
				@TablePKId = @I_PKId ,
				@ModifyType = @ModifyType,
				@UserName = @I_OrBitUserName,
				@ModifyHistory =  @FieldsChanged

		return 0

END
