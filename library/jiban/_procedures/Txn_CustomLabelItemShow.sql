
-- =============================================
-- Author:		<Orbit Team benson>
-- Create date: <2016.05.04>
-- Description:	自定义标签打印—显示明细
 
-- =============================================
CREATE PROCEDURE  [dbo].[Txn_CustomLabelItemShow]
@I_Sender nvarchar(200)='', --客户端执行按钮
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_ExceptionFieldName nvarchar(100)='' output, --向客户端报告引起冲突的字段
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId char(12)='',			--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKid char(12) ='',				--主键
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(max)='',  		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
 
@LabelName nvarchar(50)='',
@LabelFile nvarchar(100)='',
@Operator nvarchar(50)=''

AS
BEGIN
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	declare @return_value int
	declare @LabelId char(12)
	declare @WorkcenterId char(12)
	declare @WorkcenterName nvarchar(50)
	declare @NextParameterName nvarchar(50)
	declare @Sequence int

	set @return_value=-1
	set @I_ExceptionFieldName='LabelName'
	set @LabelId=''
	set @WorkcenterId=''
	set @NextParameterName=''
	set @Sequence=0

	--获取线别ID
	select @WorkcenterId=WorkcenterId from Resource where ResourceId=@I_ResourceId

	if ISNULL(@WorkcenterId,'')=''
	begin
		select '' as Info
		select '' as LabelName,'' as LabelFile,'' as Operator,'' as LotSN

		set @I_ReturnMessage='ServerMessage:Say{AudioFiles\UserNOLine.wav}用户 ['+@I_OrBitUserName+'] 未维护线别!'
		return -1
	end

	select @WorkcenterName=WorkcenterName from Workcenter where WorkcenterId=@WorkcenterId

	if ISNULL(@LabelName,'')='' or ISNULL(@LabelFile,'')=''
	begin
		select '' as Info
		select '' as LabelName,'' as LabelFile,'' as Operator,'' as LotSN

		set @I_ReturnMessage='ServerMessage:Say{AudioFiles\SelectEnableLabel.wav}请选择有效的标签模板!'
		return -1
	end

	--检查标签模板是否存在
	if not exists(select LabelId from Label where LabelName=@LabelName)
	begin
		select '' as Info
		select '' as LabelName,'' as LabelFile,'' as Operator,'' as LotSN

		set @I_ReturnMessage='ServerMessage:Say{AudioFiles\LabelItemNOExists.wav}标签模板 ['+@LabelName+'] 不存在!'
		return -1
	end

	--检查操作员是否存在
	if not exists(select top 1 PersonInfoId from PersonInfo where PersonNumber=@Operator and IsActivity=1)
	begin
		select '' as Info
		select '' as Operator,'' as LotSN

		set @I_ReturnMessage='ServerMessage:Say{AudioFiles\OperatorPersonNOExists.wav}操作员 ['+@Operator+'] 不存在或已离职!'
		return -1
	end

	--获取标签明细
	select @LabelId=LabelId from Label where LabelName=@LabelName

	--清空当前用户，线别的扫描数据
	begin tran
		delete CustomPrintTemp where Operator=@Operator and UserId=@I_OrBitUserId
	commit tran

	--获取第一个扫描项
	select top 1 @NextParameterName=ParameterName,@Sequence=Sequence from LabelItem where LabelId=@LabelId order by Sequence


	--获取返回网格明细
	select 
		LabelItem.ParameterName,
		LabelItem.ParameterDesc, 
		'' as ParameterValue
	from LabelItem
	where LabelItem.LabelId=@LabelId 

	select @NextParameterName as NextParameterName,@Sequence as Sequence,'' as LotSN,'0' as IsPrint

	set @I_ReturnMessage='ServerMessage:Say{AudioFiles\PleaseScanLotSN.wav}请扫描参数SN!'
	set @I_ExceptionFieldName='LotSN'

	return 0

END
 

