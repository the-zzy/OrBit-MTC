
-- =============================================
-- Author:		<1001815>
-- Create date: <2019.01.18>
-- Description:	商品检验扫描
-- =============================================
CREATE PROCEDURE [dbo].[PDA_CommodityInspectionRecordDoMethod]
@I_Sender nvarchar(200)='', --客户端执行按钮
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_ExceptionFieldName nvarchar(100)='' output, --向客户端报告引起冲突的字段
@I_LanguageId char(1)='1',			--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKid char(12) ='',				--主键
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)='',		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
@PersonNumber nvarchar(50)='',
@SerialNumber nvarchar(50)='',
@CommodityInspector nvarchar(50)=''

AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	-- 操作员工号为空报错
	IF ISNULL(@PersonNumber,'')=''
	BEGIN
		set @I_ReturnMessage='ServerMessage:商检员工号不允许为空，请扫描！'
		set @I_ExceptionFieldName='PersonNumber'
		return -1
	END
	
	-- 如果员工号不存在，则报错
	IF NOT EXISTS(SELECT 1 FROM PersonInfo WHERE PersonNumber =@PersonNumber)
	BEGIN
		set @I_ReturnMessage='ServerMessage:商检员工号['+ @PersonNumber +']在系统中不存在，请检查系统是否在维护中！'
		set @I_ExceptionFieldName='PersonNumber'
		return -1
	END

	-- 如果员工号存在，则显示员工姓名
	IF @I_Sender = 'PersonNameShow'
	BEGIN
        SELECT PersonName AS PersonName FROM dbo.PersonInfo WHERE PersonNumber = @PersonNumber
		SET @I_ExceptionFieldName = 'SerialNumber'	 
		return 0
	end

	
	-- 流水号为空报错
	IF ISNULL(@SerialNumber,'')=''
	BEGIN
		set @I_ReturnMessage='ServerMessage:流水号不允许为空，请扫描！'
		set @I_ExceptionFieldName = 'SerialNumber'
		return -1
	END

	-- 如果该流水号不存在，则报错
	IF NOT EXISTS(SELECT 1 FROM CommodityInspectionItem WHERE SerialNumber = @SerialNumber AND IsCancel = 0)
	BEGIN
		set @I_ReturnMessage='ServerMessage:流水号['+ @SerialNumber +']在系统中不存在，请检查系统是否在维护中！'
		set @I_ExceptionFieldName='SerialNumber'
		return -1
	END

	IF @I_Sender = 'SerialNumberShow'
	begin
		-- 如果流水号已存在于记录表中，则提示
		IF EXISTS(SELECT 1 FROM CommodityInspectionRecord WHERE SerialNumber = @SerialNumber)
		BEGIN
			select @CommodityInspector = PersonNumber FROM CommodityInspectionRecord WHERE SerialNumber = @SerialNumber
			set @I_ReturnMessage='ServerMessage:流水号[' + @SerialNumber + ']已由员工['+ @CommodityInspector +']负责，是否继续？'
			return 0
		END
	end



	-- 执行提交按钮
	IF @I_Sender = 'CommodityInspectionRecord'
	BEGIN
		IF EXISTS(SELECT 1 FROM CommodityInspectionRecord WHERE SerialNumber = @SerialNumber)
		BEGIN
			IF @I_OrBitUserName='SH2007'
			BEGIN
				update CommodityInspectionRecord
				set PersonNumber = @PersonNumber
				where SerialNumber = @SerialNumber

				set @I_ReturnMessage='ServerMessage:提交成功！流水号[' + @SerialNumber + ']已绑定商检员['+ @PersonNumber +']'
				return 0
			END
			ELSE
			BEGIN
				set @I_ReturnMessage='ServerMessage:无修改权限！'
				return -1
			END
		END
		ELSE 
		BEGIN
			INSERT INTO CommodityInspectionRecord(PersonNumber,SerialNumber)
			VALUES (@PersonNumber,@SerialNumber)

			set @I_ReturnMessage='ServerMessage:提交成功！流水号[' + @SerialNumber + ']已绑定商检员['+ @PersonNumber +']'
			return 0
		END
	END
	return 0
	
END