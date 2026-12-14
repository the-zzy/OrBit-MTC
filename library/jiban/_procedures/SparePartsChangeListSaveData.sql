
-- =============================================
-- Author:		<administrator>
-- Create date: <12  4 2015 11:11AM>
-- Description:	为SparePartsChangeList创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SparePartsChangeListSaveData]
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
 
@SparePartsId  char(12)='',
@ChangQty  int=0,
@Remarks  nvarchar(100)='',
@SparePartsChang NVARCHAR(20)=''


--用户变量结束
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行SaveData,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解SaveData过程如何编写，请参考我们提供的示例_SampleProjectSaveData
	DECLARE @workcenterid CHAR( 12),@count int

		 SELECT    @count=COUNT(WorkCenterUser.WorkCenterId)
FROM      Workcenter INNER JOIN
                WorkCenterUser ON Workcenter.WorkcenterId = WorkCenterUser.WorkCenterId
				WHERE Workcenter.WorkCenterTypeId='URC1000000M7' AND Workcenteruser.sysuserid=@I_OrBitUserId
IF @count>1
BEGIN
   SET @I_ReturnMessage='ServerMessage:你的帐号不能出现在多个工作中心中!'
   RETURN -1
end
	 SELECT     @workcenterid=WorkCenterUser.WorkCenterId
FROM      Workcenter INNER JOIN
                WorkCenterUser ON Workcenter.WorkcenterId = WorkCenterUser.WorkCenterId
				WHERE Workcenter.WorkCenterTypeId='URC1000000M7' AND Workcenteruser.sysuserid=@I_OrBitUserId
			 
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
	set @ModifyObject='SparePartsChangeList'   --这里必须要是当前操作的表名
	set @ModifyType =''
	
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end
	IF @ChangQty=0 OR @ChangQty IS NULL
	BEGIN
			set @I_ReturnMessage='ServerMessage:请输入数量'
			set @I_ExceptionFieldName='ChangQty'
			return -1
	END
	--各种规则检查段开始
	--判断是否有命名冲突
	-- if exists(select XXXXId from XXXX 
	--	where XXXXName=@XXXXName and XXXId  != @I_PKId)		
	--	begin
	--		set @I_ReturnMessage='NamingConflicts'
	--		set @I_ExceptionFieldName='XXXName'
	--		return -1
	--	end
	 ---判断该维修室有没有可以扣出的备件数
	    DECLARE @Readkcqty INT,@SparePartsProductId CHAR( 12)
       
	   SELECT @Readkcqty=partoutqty,@SparePartsProductId=SparePartsOutCodeId FROM SparePartsOut WHERE SparePartsOutId=@SparePartsId
	   	
	   IF @Readkcqty IS NULL SET @Readkcqty=0
	     IF @Readkcqty<@ChangQty
		  BEGIN
		  		set @I_ReturnMessage='ServerMessage:库存小于需求数!'
			set @I_ExceptionFieldName='ChangQty'
			return -1
          END          
    if not exists(SELECT SparePartsChangeListId FROM SparePartsChangeList WHERE SparePartsChangeListId=@I_PKId)
		begin
		Insert into SparePartsChangeList(
				 SparePartsChangeListId,
				 EquipmentRepairOrderId,
				 SparePartsId,
				 ChangQty,
				 Remarks
      )Values(
				 @I_PKId,
				 @I_ParentPKId,
				 @SparePartsId,
				 @ChangQty,
				 @Remarks)

			set @I_IsNewRow=1		
			set @ModifyType='Insert'
			--获取刚刚插入的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output
			DECLARE @SparePartsUseId CHAR( 12)
			---把数据插入到备件在维修室中使用的表中
			  DECLARE @equipmentid CHAR(12)
			 SELECT   @equipmentid= EquipmentRepairOrder.EquipmentId
FROM      SparePartsChangeList INNER JOIN
                EquipmentRepairOrder ON 
                SparePartsChangeList.EquipmentRepairOrderId = EquipmentRepairOrder.EquipmentRepairOrderId WHERE 
    SparePartsChangeList.EquipmentRepairOrderId=@I_ParentPKId 
			EXEC dbo.SysGetObjectPKId  '','SparePartsUse',@SparePartsUseId output
		     INSERT INTO SparePartsUse(SparePartsUseId,SparePartsOutId,partuseqty,workcenterid,equipmentid,SparePartsProductId)VALUES
             (@SparePartsUseId,@SparePartsId,@ChangQty,@workcenterid,@equipmentid,@SparePartsProductId)
			 ----修改维修室的库存量
			  ---读出发给维修室的该备件的总数
			  DECLARE @SparePartsOut_SparePartsId CHAR( 12)
			  SELECT @SparePartsOut_SparePartsId=SparePartsId FROM SparePartsOut WHERE SparePartsOutId=@SparePartsId
			  DECLARE @wxsumqty INT
			  SELECT @wxsumqty=SUM(OutQty ) FROM SparePartsTheLibraryDetail WHERE SparePartsId =@SparePartsOut_SparePartsId AND ToWorkcenterId  =@workcenterid 

			  IF @wxsumqty IS NULL SET @wxsumqty=0
              ---读出维修室的该备件的用过的总数
			  DECLARE @useqty INT,@kcqty INT 
              SELECT @useqty=SUM(partuseqty) FROM SparePartsUse WHERE sparepartsoutid=@SparePartsId AND Workcenterid=@workcenterid
			   IF @useqty IS NULL SET @useqty=0
			   SET @kcqty=@wxsumqty-@useqty
			   BEGIN TRAN
                UPDATE SparePartsOut SET partoutqty =@kcqty WHERE SparePartsOutId=@SparePartsId
			 
            COMMIT tran
			 
		end
  --      else
		--begin
		--	--获更新前的记录
		--	EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

		--		Update SparePartsChangeList set 
		--	    ChangQty=@ChangQty,
		--	    Remarks=@Remarks WHERE SparePartsChangeListId=@I_PKId

		--	 set @ModifyType='Update'
		--	--获更新后的记录,并进行比较
		--	EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueNew output
		--	EXEC	SysGetTableFieldsCompare @FieldsValueOld,@FieldsValueNew,@FieldsChanged OUTPUT

		--end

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