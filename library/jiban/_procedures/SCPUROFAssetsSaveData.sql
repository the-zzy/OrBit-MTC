
-- =============================================
-- Author:		<administrator>
-- Create date: <11  8 2015 11:20AM>
-- Description:	为PUROFAssets创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SCPUROFAssetsSaveData]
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
@ApplySN  nvarchar(30)='',
 @ApplyEquipment NVARCHAR(10)='' ,---请购的设备编码
 @ApplyEquipmentId CHAR( 12)='',
 @ApplyEquipmentName NVARCHAR( 20)='',--设备名称,
 @ApplyEquipmentType NVARCHAR(20)='',---型号
 @Configure NVARCHAR(500)='',---配置说明
 @UseInfo  NVARCHAR( 500)='',--用途说明
 @ApplyQty INT =0,--申购数量
@AboutPrice  decimal(18,2)=0,
@UOMName NVARCHAR( 20)='',
@DivisionCondition NVARCHAR( 100)='',
@DivisionManagerContent NVARCHAR( 200)='',
@SumPrice INT=0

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
	set @ModifyObject='PUROFAssets'   --这里必须要是当前操作的表名
	set @ModifyType =''
	
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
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

    if not exists(SELECT PUROFAssetsId FROM PUROFAssets WHERE PUROFAssetsId=@I_PKId)
		BEGIN
          IF @ApplyEquipment='' OR @ApplyEquipment IS NULL 
		   BEGIN
		   SET @I_ReturnMessage='ServerMessage:请购设备必须填写!'
		   SET @I_ExceptionFieldName='ApplyEquipment'
		   RETURN -1
           END
           
            IF @UseInfo='' OR @UseInfo IS NULL 
		   BEGIN
		   SET @I_ReturnMessage='ServerMessage:用途必须填写!'
		   SET @I_ExceptionFieldName='UseInfo'
		   RETURN -1
           END
		    IF @ApplyQty='' OR @ApplyQty IS NULL 
		   BEGIN
		   SET @I_ReturnMessage='ServerMessage:数量必须填写!'
		   SET @I_ExceptionFieldName='ApplyQty'
		   RETURN -1
           END
		    DECLARE @NewSN NVARCHAR(10),@divisionstr NVARCHAR( 20)
        EXEC SignSN @NewSN output
           DECLARE @UserName NVARCHAR(30) ,@divisionId CHAR (12),@divisionstr1 NVARCHAR( 30)
		   SELECT @UserName=UserDescription,@divisionId=DivisionId   FROM sysuser WHERE userid=@I_OrBitUserId 
		   SELECT @divisionstr=DivisionName FROM dbo.Division WHERE DivisionId =@divisionId 
		Insert into PUROFAssets(
				 PUROFAssetsId,
				 ApplySN,
				 UserId,
				 UserName,
				 Division,
				 ApplyType,
				 ApplyEquipmentId,
				 UseInfo,
				 ApplyQty,
				 AboutPrice 
      )Values(
				 @I_PKId,
				 @NewSN,
				 @I_OrBitUserId,
				 @UserName,
				 @divisionstr,
				 '2',---生产设备
				 @ApplyEquipmentId,
				 @UseInfo,
				 @ApplyQty,
				 @AboutPrice
)

			set @I_IsNewRow=1		
			set @ModifyType='Insert'
			--获取刚刚插入的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

		end
        else
		begin
			--获更新前的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output
			    DECLARE @workflowstepid CHAR( 12)
				SELECT @workflowstepid=WorkflowStepId  FROM dbo.PUROFAssets WHERE PUROFAssetsId =@I_PKId 
				IF UPPER(@workflowstepid)='WFS1000000ZS'  ---第一个节点时，允许修改
				BEGIN
                   
				  BEGIN tran
				Update PUROFAssets set 
			    ApplyEquipmentId=@ApplyEquipmentId,
			    AboutPrice=@AboutPrice,
				UseInfo=@UseInfo,
				ApplyQty=@ApplyQty
                WHERE PUROFAssetsId=@I_PKId
				 COMMIT tran
	           END
			    IF UPPER(@workflowstepid)='WFS1000000ZT'  ---第二个节点时，允许修改
				BEGIN
                   IF @DivisionCondition='' OR @DivisionCondition IS NULL
                   BEGIN
				 SET @I_ReturnMessage='ServerMessage:请给出意见'
				   SET @I_ExceptionFieldName='DivisionCondition'
				   RETURN -1
                   END
                   IF @DivisionManagerContent='' OR @DivisionManagerContent IS NULL
                   BEGIN
				 SET @I_ReturnMessage='ServerMessage:请填写内容'
				   SET @I_ExceptionFieldName='DivisionManagerContent'
				   RETURN -1
                   END
                   
				  BEGIN tran
				Update PUROFAssets set 
				DivisionManagerId=@I_OrBitUserId,
				DivisionManager=@UserName,
				DivisionCondition=@DivisionCondition,
			     DivisionManagerContent=@DivisionManagerContent
                WHERE PUROFAssetsId=@I_PKId
				 COMMIT tran
	           END
				 
				 
                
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