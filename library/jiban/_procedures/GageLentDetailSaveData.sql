
-- =============================================
-- Author:		<administrator>
-- Create date: <01  4 2016  3:29PM>
-- Description:	为GageLentDetail创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[GageLentDetailSaveData]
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
@GageCodeId  char(12)='',
@GageLentId  char(12)='',
@GageCode NVARCHAR(20)='',
@GageFixa NVARCHAR(20)='',
@GageMode NVARCHAR( 20)='',
@GageName NVARCHAR( 20)='',
@unit NVARCHAR( 20)=''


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
	set @ModifyObject='GageLentDetail'   --这里必须要是当前操作的表名
	set @ModifyType =''
	
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end

	--各种规则检查段开始
	--判断是否有命名冲突
	 if exists(select GageLentDetailId from GageLentDetail 
		where EquipmentId=@GageCodeId and GageLentDetailId  != @I_PKId AND GageLentId =@I_ParentPKId )		
		begin
			set @I_ReturnMessage='ServerMessage:已经存在于列表中'
			set @I_ExceptionFieldName='GageCode'
			return -1
		END
        ---再判断这个量具在没在库中
		DECLARE @workcentid CHAR( 12)
		SELECT @workcentid=workcenterId  FROM equipment WHERE EquipmentNumber =@GageCode
		IF @workcentid IS NULL OR @workcentid =''
		BEGIN
			set @I_ReturnMessage='ServerMessage:该量具或仪器不在库房中.'
			set @I_ExceptionFieldName='GageCode'
			return -1
        END
        

    if not exists(SELECT GageLentDetailId FROM GageLentDetail WHERE GageLentDetailId=@I_PKId)
		begin
		Insert into GageLentDetail(
				 EquipmentId,
				 GageLentDetailId,
				 GageLentId
      )Values(
				 @GageCodeId,
				 @I_PKId,
				 @I_ParentPKId)

			set @I_IsNewRow=1		
			set @ModifyType='Insert'
			--获取刚刚插入的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged OUTPUT
			DECLARE @LeadingPersonId CHAR( 12),@LeadingPerson NVARCHAR( 20),@LeadingPersonName NVARCHAR( 30)
			DECLARE @opreator NVARCHAR(20),@opreatorNO NVARCHAR(20)
			 SELECT @LeadingPersonId=GageLentUserId,
			 @opreator=opreator,@opreatorNO=opreatorNO  FROM dbo.GageLent WHERE GageLentId =@I_ParentPKId 
			 SELECT @LeadingPerson=USERDescription,@LeadingPersonName=UserName   FROM dbo.SysUser WHERE userid=@LeadingPersonId

            --更新equipment
			BEGIN TRAN
			 UPDATE dbo.Equipment
			 SET workcenterId ='',LeadingPerson =@LeadingPerson,LeadingPersonId =@LeadingPersonId,
			 LentDate =GETDATE(),GageStatusId ='URC1000000MZ' WHERE EquipmentId =@GageCodeId 
            COMMIT TRAN 
			---插入历史
			 DECLARE @GageLentReturnHistoryId CHAR( 12)
			 EXEC dbo.SysGetObjectPKId  '','GageLentReturnHistory',@GageLentReturnHistoryId output
			  INSERT INTO GageLentReturnHistory(GageLentReturnHistoryId,EquipmentId ,EventUserNO ,EventuserName ,EventType ,
			  EventStr ,brokerageNO ,brokerageName ,EventDate ,ResourceId ,ResourceName ) VALUES 
			  (@GageLentReturnHistoryId,@GageCodeId,@LeadingPersonName,@LeadingPerson,'0',
			  '领出',@opreatorNO,@opreator,GETDATE(),@I_ResourceId ,@I_ResourceName)
		 
			  
				--最后将所做的修改入修改历史中
		if @FieldsChanged<>''
		EXEC	[dbo].[SysWriteInModifyHistory]
				@ObjectName = @ModifyObject,
				@TablePKId = @I_PKId ,
				@ModifyType = @ModifyType,
				@UserName = @I_OrBitUserName,
				@ModifyHistory =  @FieldsChanged
		end
        else
		begin
			 

		  set @I_ReturnMessage='ServerMessage:条目清单已经生成，不能更改。只有做退还处理!'
			set @I_ExceptionFieldName='GageCode'
		 
		  RETURN -1

		end

    

		return 0

END