-- =============================================
-- Author:		<Zheng Wb>
-- Create date: <2008.8.8>
-- Description:	保存WorkCenterHoursFile，支持Insert以
-- 及Update以及规则检查
-- =============================================
CREATE PROCEDURE [dbo].[WorkCenterHoursFileSaveData] 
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

@ProjectName	nvarchar(50)='',
@ProjectDescription	nvarchar(200)='',
@ProjectLeaderId	char(12)='',
@ProjectDateFrom	datetime=null,
@ProjectDateTo	datetime=null,
@MembeSex nvarchar(2)='',
@MemberName nvarchar(50)='',
@WCHFileId VARCHAR(12)='',
@Factory VARCHAR(20) = '',					--工厂
@DFactory VARCHAR(20) = '',					--工厂
@ProductName VARCHAR(50) = '',				--料号
@WorkingCenter NVARCHAR(10)='',				--工作中心
@WorkingSection NVARCHAR(100)='',           --工序段
@WorkingHours 	DECIMAL(5,3),			--人工工时
@StandardProduction decimal(18, 3)=0,		--标产 
@WorkingSectionNum  DECIMAL(5,1),   	    --工序总人数
@ControlKey VARCHAR(20)='',					--SAP控制码
@CommUsedTo VARCHAR(10)='',					--SAP用途
@CommStatus VARCHAR(10)='',					--SAP状态
@CKSELKZ	VARCHAR(10)='',					--SAP成本核算标识
@State NVARCHAR(10)='',						--状态 启用。。
@IsUploadSAP BIT = 0,						--是否上传SAP
@Operator VARCHAR(12)='',		--创建人
@CreateDate DATETIME,			--创建时间
@ProcessFileMaintenanceId  VARCHAR(12)

AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
		--初始化一些变量


	--SET @I_ReturnMessage = 'ServerMessage:'+CAST(@WorkingHours AS VARCHAR(20))
	--RETURN -1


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
	set @ModifyObject='WorkCenterHoursFile'   --这里必须要是当前操作的表名
	set @ModifyType =''


	SET @WorkingCenter='1000SC11'

	IF ISNULL(@WorkingSection,'')=''
	BEGIN
		set @I_ReturnMessage='请选择工序段！'
		RETURN -1 
	END
	
	
	--没有申请到主键就退出
	IF ltrim(@I_PKId)=''
	BEGIN
		set @I_ReturnMessage='No PKId applied'
		return -1
	END

	IF ISNULL(@Factory,'')=''
	BEGIN
	    set @I_ReturnMessage='请选择工厂！'
		RETURN -1 
	END

	IF ISNULL(@ProductName,'')=''
	BEGIN
		SET @I_ReturnMessage='请输入物料号！'
		RETURN -1 
	END


	IF NOT EXISTS(SELECT 1 FROM dbo.ProductRoot WHERE ProductName =@ProductName)
	BEGIN
	    SET @I_ReturnMessage='输入的料号有误，请重新输入！'
		RETURN -1 
	END

	


	--IF LEFT(@ProductName,3)='575'
	--BEGIN
	--    SELECT @WorkingSectionNum = SUM(EmployeeNum) 
	--	FROM dbo.ProcessFileMaintenance WHERE WorkingSection IN ('纯箱体组件', '辅助人员')
	--END

	--IF LEFT(@ProductName,3)='759'
	--BEGIN
	--    SELECT @WorkingSectionNum = SUM(EmployeeNum) 
	--	FROM dbo.ProcessFileMaintenance WHERE WorkingSection ='成品箱体'
	--END

	--IF LEFT(@ProductName,3)='539'
	--BEGIN
	--    SELECT @WorkingSectionNum = SUM(EmployeeNum) 
	--	FROM dbo.ProcessFileMaintenance WHERE WorkingSection ='线外'
	--END
	--ELSE
	--BEGIN
	--    SELECT @WorkingSectionNum = SUM(EmployeeNum) 
	--	FROM dbo.ProcessFileMaintenance WHERE WorkingSection=@WorkingSection
	--END


	 SELECT @WorkingSectionNum = SUM(b.EmployeeNum) 
	 FROM dbo.ProcessFileMaintenance a
	 INNER JOIN dbo.ProcessFileMaintenanceItem b ON b.ProcessFileMaintenanceId = a.ProcessFileMaintenanceId
	 WHERE a.ProcessFileMaintenanceId=@ProcessFileMaintenanceId


	IF ISNULL(@StandardProduction,0)=0
	BEGIN
		SET @I_ReturnMessage='请输入标产！'
		RETURN -1 
	END
	
	SET @WorkingHours =  @WorkingSectionNum/@StandardProduction
	--判断是否是新增的记录
	IF NOT EXISTS(SELECT  WorkCenterHoursFileId FROM WorkCenterHoursFile WHERE WorkCenterHoursFileId = @I_PKId)
	BEGIN 		

		IF EXISTS(SELECT TOP 1 1 FROM dbo.WorkCenterHoursFile WHERE ProductName = @ProductName AND DFactory = @DFactory AND WorkingSection=@WorkingSection)
		BEGIN
			SET @I_ReturnMessage='当前同料号+代工厂+工序段已存在，请勿重复创建！'
			RETURN -1 
		END 
	
		INSERT INTO dbo.WorkCenterHoursFile ( WorkCenterHoursFileId, Factory, ProductName, WorkCenter, WorkingHours, StandardProduction,
		                                       WorkingSectionNum, ControlKey, CommUsedTo, CommStatus, CKSELKZ, State,
		                                       IsUploadSAP, Operator, CreateDate, WorkingSection,ProcessFileMaintenanceId,DFactory )
		VALUES  ( @I_PKId, -- WCHFileId - varchar(12)
		          @Factory, -- Factory - varchar(10)  下拉框选择
		          @ProductName, -- ProductName - varchar(12)   手输
		          @WorkingCenter, -- WorkCenter - nvarchar(10)	 手输或者默认
		          @WorkingHours, -- WorkingHours - nvarchar(100)  根据人数/标产
		          @StandardProduction, -- StandardProduction - decimal  手输
		          @WorkingSectionNum, -- WorkingSectionNum - decimal   带出
		          'ZP03', -- ControlKey - varchar(20)
		          '1', -- CommUsedTo - varchar(10)
		          '4', -- CommStatus - varchar(10)
		          'X', -- CKSELKZ - varchar(10)
		          N'待启用', -- State - nvarchar(10)
		          0, -- IsUploadSAP - bit
		          @I_OrBitUserName, -- Operator - varchar(12)
		          GETDATE(), -- CreateDate - datetime
		          @WorkingSection,  -- WorkingSection - nvarchar(100)  带出
				  @ProcessFileMaintenanceId,@DFactory
		          ) 
		SET @I_IsNewRow=1		
		SET @ModifyType='Insert'

		--获取刚刚插入的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged OUTPUT 
	END 
    ELSE 
	BEGIN 

--	--检查记录是否受到保护
--		declare @Protected bit	
--		select @Protected=Protected from _SampleProjectMember 
--			where ObjectId = @I_PKId 
--		if @Protected=1
--		begin
--			set @I_ReturnMessage='Data has been protected'			
--			return -1
--		end


		IF EXISTS(SELECT TOP 1 1 FROM dbo.WorkCenterHoursFile WHERE ProductName = @ProductName AND DFactory = @DFactory AND WorkingSection=@WorkingSection)
		AND NOT EXISTS(SELECT TOP 1 1 FROM dbo.WorkCenterHoursFile WHERE ProductName = @ProductName AND DFactory = @DFactory AND WorkingSection=@WorkingSection AND WorkCenterHoursFileId=@I_PKId)
		BEGIN
			SET @I_ReturnMessage='当前同料号+代工厂+工序段已存在，请重新输入！'
			RETURN -1 
		END 

		--获更新前的记录
		EXEC SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

			UPDATE  WorkCenterHoursFile SET
					Factory = @Factory,
					ProductName = @ProductName,
					WorkCenter = @WorkingCenter,
					WorkingSection = @WorkingSection,
					WorkingSectionNum = @WorkingSectionNum,
					StandardProduction = @StandardProduction,ControlKey=@ControlKey,
					CreateDate = GETDATE(),ProcessFileMaintenanceId=@ProcessFileMaintenanceId,
					WorkingHours = @WorkingHours,DFactory=@DFactory
			WHERE WorkCenterHoursFileId = @I_PKId

		 SET @ModifyType='Update'

		--获更新后的记录,并进行比较
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueNew output
		EXEC	SysGetTableFieldsCompare @FieldsValueOld,@FieldsValueNew,@FieldsChanged OUTPUT

	end

    	--最后将所做的修改入修改历史中

		IF @FieldsChanged<>''
		EXEC	[dbo].[SysWriteInModifyHistory]
				@ObjectName = @ModifyObject,
				@TablePKId = @I_PKId ,
				@ModifyType = @ModifyType,
				@UserName = @I_OrBitUserName,
				@ModifyHistory =  @FieldsChanged

	--set @I_ReturnMessage='[Refresh All]'
	return 0
END



