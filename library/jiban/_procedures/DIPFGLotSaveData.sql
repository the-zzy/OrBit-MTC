
-- =============================================
-- Author:		<liaodm>
-- Create date: <05 20 2019 11:49AM>
-- Description:	为DIPFGLot创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[DIPFGLotSaveData]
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
@DIPFGLotSN  varchar(20)='',
@MOId  char(12)='',
@SOName  varchar(50)='',
@LotQty  int=0,
@InQty  int=0,
@InDate  datetime=null,
@InUser  varchar(20)='',
@OutQty  int=0,
@OutDate  datetime=null,
@OutUser  varchar(20)='',
@IsCancel  bit=0,
@ProductName  nvarchar(200)='',
@SyncStatus  int=0,
@MBLNR  nvarchar(50)='',
@MBLNR2 nvarchar(50)='',
@VBELN  nvarchar(50)='',
@SyncMsg  nvarchar(Max)='',
@Operator  varchar(20)='',
@MOName  varchar(20)='',
@LotStatus  varchar(20)='',
@ProductId  char(12)='',
@DateCode  varchar(20)='',
@LGORT VARCHAR(10) = '',
@Factoryid VARCHAR(12)=''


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

	declare @FieldsValueOld nvarchar(max)
	declare @FieldsValueNew nvarchar(max)
	declare @FieldsChanged nvarchar(max)

	set @I_ReturnMessage=''
	set @I_IsNewRow = 0
	set @I_ExceptionFieldName=''
	set @ModifyObject='DIPFGLot'   --这里必须要是当前操作的表名
	set @ModifyType =''
	
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end

	IF EXISTS ( SELECT TOP 1 1 FROM dbo.DIPFGLot WHERE DIPFGLotId = @I_PKId AND ( ISNULL(LGORT,'') = '' OR SyncStatus = 0 ) )
	BEGIN
		UPDATE dbo.DIPFGLot
		SET LGORT = @LGORT,Factoryid = @Factoryid
		WHERE DIPFGLotId = @I_PKId --AND ISNULL(LGORT,'') = ''

		RETURN 0;
	END

	set @I_ReturnMessage='该单据为PDA提交数据，不允许修改!'
	return -1


	--各种规则检查段开始
	--判断是否有命名冲突
	-- if exists(select XXXXId from XXXX 
	--	where XXXXName=@XXXXName and XXXId  != @I_PKId)		
	--	begin
	--		set @I_ReturnMessage='NamingConflicts'
	--		set @I_ExceptionFieldName='XXXName'
	--		return -1
	--	end

    if not exists(SELECT DIPFGLotId FROM DIPFGLot WHERE DIPFGLotId=@I_PKId)
		begin
		Insert into DIPFGLot(
				 DIPFGLotSN,
				 MOId,
				 SOName,
				 LotQty,
				 InQty,
				 InDate,
				 InUser,
				 OutQty,
				 OutDate,
				 OutUser,
				 IsCancel,
				 ProductName,
				 SyncStatus,
				 MBLNR,
				 MBLNR2,
				 VBELN,
				 SyncMsg,
				 Operator,
				 MOName,
				 DIPFGLotId,
				 LotStatus,
				 ProductId,
				 DateCode,Factoryid
      )Values(
				 @DIPFGLotSN,
				 @MOId,
				 @SOName,
				 @LotQty,
				 @InQty,
				 @InDate,
				 @InUser,
				 @OutQty,
				 @OutDate,
				 @OutUser,
				 @IsCancel,
				 @ProductName,
				 @SyncStatus,
				 @MBLNR,
				 @MBLNR2,
				 @VBELN,
				 @SyncMsg,
				 @Operator,
				 @MOName,
				 @I_PKId,
				 @LotStatus,
				 @ProductId,
				 @DateCode,@Factoryid)

			set @I_IsNewRow=1		
			set @ModifyType='Insert'
			--获取刚刚插入的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

		end
        else
		begin
			--获更新前的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

				Update DIPFGLot set 
			    DIPFGLotSN=@DIPFGLotSN,
			    MOId=@MOId,
			    SOName=@SOName,
			    LotQty=@LotQty,
			    InQty=@InQty,
			    InDate=@InDate,
			    InUser=@InUser,
			    OutQty=@OutQty,
			    OutDate=@OutDate,
			    OutUser=@OutUser,
			    IsCancel=@IsCancel,
			    ProductName=@ProductName,
			    SyncStatus=@SyncStatus,
			    MBLNR=@MBLNR,
			    VBELN=@VBELN,
			    SyncMsg=@SyncMsg,
			    Operator=@Operator,
			    MOName=@MOName,
			    LotStatus=@LotStatus,
			    ProductId=@ProductId,Factoryid = @Factoryid,
			    DateCode=@DateCode WHERE DIPFGLotId=@I_PKId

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

