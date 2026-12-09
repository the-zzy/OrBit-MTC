-- =============================================
-- Author:		<terry>
-- Create date: <02 28 2012  2:02PM>
-- Description:	为Cell创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[CellSaveData]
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
@CellName  nvarchar(30)='',
@CellDescription  nvarchar(50)='',
@IsSingleProduct  bit=0,
@IsActivity  bit=0,
@LightControlBarCode nvarchar(50) ='',
@LightControlItemId char(12)='',
@ItemNumber char(10)='',
@WHPerson NVARCHAR(20)='' ,
@IsSpiltBox NVARCHAR(30) ='',
@LightControlId CHAR(12) = '' ,
@IPAddress NVARCHAR(50) = '' ,
@Port CHAR(5) = '',
@CellType VARCHAR(10)=''
--, 
--@WorkcenterId  char(12)='',
--@WorkcenterName  nvarchar(30)='',

--@DivisionId  nchar(12)='',
--@DivisionNM  nvarchar(50)=''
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

	declare @DivisionId  nchar(12)

	 DECLARE @ItemNum TABLE(
		CellId CHAR(12) ,
		ItemNumber CHAR(8)
	 )

	 DECLARE @Table TABLE(
		LightControlItemId CHAR(12) ,
		CellId CHAR(12)
	 )

	Select @DivisionId=DivisionId from SysUser where UserId=@I_OrBitUserId

	set @I_ReturnMessage=''
	set @I_IsNewRow = 0
	set @I_ExceptionFieldName=''
	set @ModifyObject='Cell'   --这里必须要是当前操作的表名
	set @ModifyType =''
	
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end
	

	IF ISNULL(@LightControlId,'') = ''
	BEGIN
		SET @I_ReturnMessage = 'ServerMessage:灯控条码不允许为空.'
		RETURN -1
	END
    
	--SELECT
	--	@LightControlId= dbo.LightControl.LightControlId
	--FROM dbo.LightControl
	--WHERE LightControl.LightControlBarCode = @LightControlBarCode
	--AND dbo.LightControl.IPAddress = @IPAddress

	IF ISNULL(@LightControlItemId,'') = ''
	BEGIN
		SET @I_ReturnMessage = 'ServerMessage:未获取到灯控编号数据.'
		RETURN -1
	end
	
    if not exists(SELECT CellId FROM Cell WHERE CellId=@I_PKId)
	begin

		if exists(SELECT 1 from Cell where CellName=@CellName)
		begin 
			set @I_ReturnMessage='NamingConflicts'---确保参数的唯一性
			return -1 
		end
		
		Insert into Cell(
				 CellId,
				 --WorkcenterId,
				 CellName,
				 CellDescription,
				 IsActivity,
				 IsSingleProduct,
				 DivisionId,IsSpiltBox,
				 LightControlItemId,
				 WHPerson,CellType
      )Values(
				 @I_PKId,
				 --@WorkcenterId,
				 @CellName,
				 @CellDescription,
				 @IsActivity,
				 @IsSingleProduct,
				 @DivisionId,@IsSpiltBox ,
				 @LightControlItemId,
				 @WHPerson,@CellType)

			set @I_IsNewRow=1		
			set @ModifyType='Insert'
			--获取刚刚插入的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

	end
    else
	BEGIN
		--SET @I_ReturnMessage = 'ServerMessage:['+@LightControlId+']'
		--RETURN -1
			--获更新前的记录
		 if exists(SELECT 1 from Cell where CellName=@CellName and CellId<>@I_PKId)
		 begin 
			set @I_ReturnMessage='NamingConflicts'---确保参数的唯一性
			return -1 
		 end
			
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld OUTPUT
           
		--SELECT CHARINDEX('_','AAAAAA_1234')
		--SELECT * FROM CELL 
		---IIF(CHARINDEX('_',CellName) >=1,dbo.ConvertStrToClumn(CellName,'_',1),CellHeader)
		DECLARE @BeWHperson NVARCHAR(20)='';
		DECLARE @CellHeader NVARCHAR(50)='';
		SELECT @BeWHperson=WHPerson,@CellHeader= CellHeader  FROM dbo.Cell WHERE CellId=@I_PKId

		-- 查找所有货架编号数据
		INSERT INTO @ItemNum
		(
			CellId ,
			ItemNumber
		)
		SELECT
		dbo.Cell.CellId ,
		LightControlItem.ItemNumber
		FROM dbo.Cell
		inner JOIN dbo.LightControlItem ON LightControlItem.LightControlItemId = Cell.LightControlItemId
		WHERE dbo.Cell.CellHeader = @CellHeader

		-- 查找灯控明细数据
		INSERT INTO @Table
		(
			LightControlItemId,
			CellId
		)
		SELECT 
		LightControlItem.LightControlItemId ,
		TA.CellId
		FROM @ItemNum AS TA
		INNER JOIN dbo.LightControlItem ON LightControlItem.ItemNumber = TA.ItemNumber
		WHERE LightControlItem.LightControlId = @LightControlId
		
		
		SELECT  @I_PKId


		SELECT *FROM dbo.Cell  
				WHERE CellHeader  = @CellHeader


			Update
				Cell
			set
				--WorkcenterId=@WorkcenterId,
				CellName = @CellName ,WHPerson=@WHPerson,
				CellDescription = @CellDescription ,
				IsActivity = @IsActivity ,IsSpiltBox = @IsSpiltBox ,
				IsSingleProduct = @IsSingleProduct,
				LightControlItemId=@LightControlItemId
			WHERE
				CellId = @I_PKId
			
			--IF ISNULL(@BeWHperson,'')<>@WHPerson
			--BEGIN
				UPDATE dbo.Cell SET WHPerson=@WHPerson
				WHERE CellHeader  = @CellHeader
			--END

			UPDATE dbo.Cell SET
				Cell.LightControlItemId = TA.LightControlItemId
			FROM dbo.Cell
			INNER JOIN @Table AS TA ON TA.CellId = Cell.CellId
            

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








