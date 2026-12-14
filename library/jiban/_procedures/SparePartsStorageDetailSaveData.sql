
-- =============================================
-- Author:		<administrator>
-- Create date: <11 27 2015  9:30AM>
-- Description:	为SparePartsStorageDetail创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SparePartsStorageDetailSaveData]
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
 

@Vendor  nvarchar(200)='',
@Qty  int=0,
@PartsName NVARCHAR( 20)='',
@PartsSpec nvarchar(20)='',
@PartsNO nvarchar(20)='',
@PartsUnit NVARCHAR(20)='',
@SparePartsCodeId CHAR(12)='',
@vendorid CHAR( 12)=''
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
	set @ModifyObject='SparePartsStorageDetail'   --这里必须要是当前操作的表名
	set @ModifyType =''
	
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end

	IF @PartsNO='' OR @PartsNO IS NULL
    BEGIN
	SET @I_ReturnMessage='ServerMessage:备件编号必须输入'
	set @I_ExceptionFieldName='PartsNO'
	RETURN -1
    END
 
	IF   @Qty IS NULL
    BEGIN
	SET @I_ReturnMessage='ServerMessage:入库数量必须输入'
	set @I_ExceptionFieldName='Qty'
	RETURN -1
    END
	IF   @Qty<=0
    BEGIN
	SET @I_ReturnMessage='ServerMessage:入库数量必须大于0'
	set @I_ExceptionFieldName='Qty'
	RETURN -1
    END
	IF   @Vendor IS NULL OR @Vendor=''
    BEGIN
	SET @I_ReturnMessage='ServerMessage:供应商必须输入'
	set @I_ExceptionFieldName='Vendor'
	RETURN -1
    END
	IF   @PartsUnit IS   NULL OR @PartsUnit=''
    BEGIN
	SET @I_ReturnMessage='ServerMessage:备件单位必须输入'
	set @I_ExceptionFieldName='PartsUnit'
	RETURN -1
    END
	
	DECLARE @SparePartsId  char(12),@workcenterid CHAR( 12)
	SELECT @workcenterid=WorkcenterId  FROM dbo.SparePartsStorage WHERE SparePartsStorageId=@I_ParentPKId 
	SELECT @SparePartsId=SparePartsId FROM dbo.SpareParts  ---判断同一个工作中心中是否存在这笔数据
	 WHERE SpareParts.SparePartsCodeId=@SparePartsCodeId AND spareparts.workcenterId =@workcenterid
	
	 IF @SparePartsId IS NULL OR @SparePartsId='' 
	  BEGIN
	    ---不存在这个编号则插入一笔新的
		 
		 EXEC dbo.SysGetObjectPKId  '','SpareParts' ,@SparePartsId output
		 INSERT INTO  SpareParts(SparePartsId,SparePartsCodeId, PartsQty,workcenterId) VALUES
         (@SparePartsId,@SparePartsCodeId, @Qty,@workcenterid )
      end
	 
	--各种规则检查段开始
	--判断是否有命名冲突
	-- if exists(select XXXXId from XXXX 
	--	where XXXXName=@XXXXName and XXXId  != @I_PKId)		
	--	begin
	--		set @I_ReturnMessage='NamingConflicts'
	--		set @I_ExceptionFieldName='XXXName'
	--		return -1
	--	end
		
    if not exists(SELECT SparePartsStorageDetailId FROM SparePartsStorageDetail WHERE SparePartsStorageDetailId=@I_PKId)
		begin
		Insert into SparePartsStorageDetail(
				 SparePartsStorageDetailId,
				 SparePartsStorageId,
				 SparePartsId,
				 productid,
				 VendorId,
				 Qty,
				 WorkcenterId 
      )Values(
				 @I_PKId,
				 @I_ParentPKId,
				 @SparePartsId,
				 @SparePartsCodeId,
				 @vendorid,
				 @Qty,
				 @workcenterid)

			set @I_IsNewRow=1		
			set @ModifyType='Insert'
			--获取刚刚插入的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output
	
		end
        else
		BEGIN
     
			--获更新前的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

				Update SparePartsStorageDetail set 
			   -- SparePartsId=@SparePartsId,
			    VendorId=@vendorid
			 WHERE SparePartsStorageDetailId=@I_PKId
				----读出该工作中心的部件总数
				---读出部件ID
				DECLARE @SUMQTY INT 
				---前面更新了数量，则接下来把该工作中心的该备件总数读出来，回写有备件表中
								 
				  ---汇总当前操作工作中心的该零件总数				 


                   
			 set @ModifyType='Update'
			--获更新后的记录,并进行比较
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueNew output
			EXEC	SysGetTableFieldsCompare @FieldsValueOld,@FieldsValueNew,@FieldsChanged OUTPUT

		end
		SELECT    @SUMQTY=SUM(SparePartsStorageDetail.Qty)
FROM      SparePartsStorageDetail  
				WHERE SparePartsId =@SparePartsId AND SparePartsStorageDetail.WorkcenterId=@workcenterid 
				 
				IF @SUMQTY IS NULL SET @SUMQTY=0

				---判断这个零件在这个工作中心对应的库出了多少数
				DECLARE @outqty INT 
				SELECT @outqty=SUM(OutQty ) FROM SparePartsTheLibraryDetail WHERE sparepartsid=@SparePartsId AND WorkcenterId =@workcenterid 
				--库存数
				IF @outqty IS NULL SET @outqty=0
				DECLARE @kcqty INT
                SET @kcqty =@SUMQTY-@outqty
				 ---更新到该工作中心的备件数量上去
				 			   				   	  
				   BEGIN TRAN
				     UPDATE SpareParts SET PartsQty =@kcqty WHERE SparePartsId =@SparePartsId  
                   COMMIT TRAN
	             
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