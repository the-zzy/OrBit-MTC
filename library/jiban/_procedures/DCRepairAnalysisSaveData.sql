
-- =============================================
-- Author:		<1003153>
-- Create date: <06 30 2025  9:05PM>
-- Description:	为DCRepairAnalysis创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[DCRepairAnalysisSaveData]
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
@LotSN  nvarchar(50)='',
@PEAnalysis  nvarchar(200)='',
@AnalysisBy  nvarchar(50)='',
@AnalysisTime  datetime=null,
@IQCPropose  nvarchar(200)='',
@ProposedBy  nvarchar(50)='',
@ProposedTime  datetime=null,
@ConfirmationResult  NVARCHAR(50)='',
@ConfirmedBy  nvarchar(50)='',
@ConfirmComments  nvarchar(200)='',
@CreateUser  nvarchar(50)='',
@ConfirmationTime  datetime=null,
@NG_ReturnTo  int=0,
@CurrentStatus  NVARCHAR(50)='',
@CreateTime  datetime=null,
@CompleteTime  datetime=null 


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
	set @ModifyObject='DCRepairAnalysis'   --这里必须要是当前操作的表名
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

    if not exists(SELECT DCRepairAnalysisId FROM DCRepairAnalysis WHERE DCRepairAnalysisId=@I_PKId)
		BEGIN
        set @I_ReturnMessage='ServerMessage:不允许新建' 
		return -1
		--Insert into DCRepairAnalysis(
		--		 DCRepairAnalysisId,
		--		 DCRepairRecordId,
		--		 LotSN,
		--		 PEAnalysis,
		--		 AnalysisBy,
		--		 AnalysisTime,
		--		 IQCPropose,
		--		 ProposedBy,
		--		 ProposedTime,
		--		 ConfirmationResult,
		--		 ConfirmedBy,
		--		 ConfirmationTime,
		--		 NG_ReturnTo,
		--		 CurrentStatus,
		--		 CreateTime,
		--		 CompleteTime,
		--		 CreateUserId
  --    )Values(
		--		 @I_PKId,
		--		 @DCRepairRecordId,
		--		 @LotSN,
		--		 @PEAnalysis,
		--		 @AnalysisBy,
		--		 @AnalysisTime,
		--		 @IQCPropose,
		--		 @ProposedBy,
		--		 @ProposedTime,
		--		 @ConfirmationResult,
		--		 @ConfirmedBy,
		--		 @ConfirmationTime,
		--		 @NG_ReturnTo,
		--		 @CurrentStatus,
		--		 @CreateTime,
		--		 @CompleteTime,
		--		 @CreateUserId)

			set @I_IsNewRow=1		
			set @ModifyType='Insert'
			--获取刚刚插入的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

		end
        else
		BEGIN
			DECLARE @RecordComments NVARCHAR(50)=''
			DECLARE @CreateUserName NVARCHAR(50)=''
			DECLARE @NowTime DATETIME=GETDATE()
			DECLARE @StatusComment INT=0

			SELECT @StatusComment=CurrentStatus FROM DCRepairAnalysis  WITH(nolock)  WHERE DCRepairAnalysisId=@I_PKId    
			IF  @StatusComment<>0
			BEGIN
				set @I_ReturnMessage='ServerMessage:当前状态在【'+@CurrentStatus+'】，已经提供原因分析无需重复操作' 
				RETURN -1
			END  
			 
			IF NOT  EXISTS(SELECT 1 FROM dbo.personinfo s WITH(nolock) WHERE s.PersonNumber=@AnalysisBy AND s.IsActivity=1)
			BEGIN  
				set @I_ReturnMessage='ServerMessage:输入工号【'+@AnalysisBy+'】不存在或者无效，请检查' 
				RETURN -1 
			END  

			--获更新前的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output
			IF @StatusComment=0 
			BEGIN 
				SET @RecordComments=@PEAnalysis 

				Update DCRepairAnalysis set  
			    PEAnalysis=@RecordComments,
			    AnalysisBy=@AnalysisBy,
			    AnalysisTime=@NowTime, 
			    CurrentStatus=1  WHERE DCRepairAnalysisId=@I_PKId
			END 
			--ELSE IF @CurrentStatus=1 
   --         BEGIN	
			--	SET @RecordComments=@IQCPropose 

			--	Update DCRepairAnalysis set  
			--    IQCPropose=@RecordComments,
			--    ProposedBy=@CreateUserName,
			--    ProposedTime=@NowTime, 
			--    CurrentStatus=@StatusComment  WHERE DCRepairAnalysisId=@I_PKId
			--END 
			--ELSE IF @CurrentStatus=2
   --         BEGIN	
			--	SET @RecordComments=IIF(@ConfirmationResult=0,'OK','NG') 
				  
			--	Update DCRepairAnalysis set  
			--    ConfirmationResult=@ConfirmationResult,
			--    ConfirmedBy=@CreateUserName,
			--    ConfirmationTime=@NowTime, 
			--    CurrentStatus=@StatusComment,
			--	NG_ReturnTo=@NG_ReturnTo,  
			--	CompleteTime=CASE WHEN @ConfirmationResult=0 THEN @NowTime ELSE NULL END 
			--	WHERE DCRepairAnalysisId=@I_PKId
			--END 
 
			  DECLARE @PKID CHAR(12);
			  EXEC dbo.SysGetObjectPKId @ObjectId = '',      -- char(12)
			                            @ObjectName = N'DCRepairAnalysis',   -- nvarchar(100)
			                            @PKID = @PKID OUTPUT -- char(12) 

				INSERT INTO DCRepairAnalysisHis
				(
				DCRepairAnalysisHisId
				,DCRepairAnalysisId
				,RecordComments
				,StatusComment
				,CreateUserName
				,CreateDate
				)
				VALUES (@PKID,@I_PKId,@RecordComments,1,@AnalysisBy,GETDATE())

			--提醒IQC维护改善对策
			
			DECLARE @JsonData NVARCHAR(MAX) = N'';
			DECLARE @title NVARCHAR(50) = N'请IQC及时提供改善对策';
			DECLARE @Key1 NVARCHAR(50) = N'ac0f5aee-777a-4b6c-be2d-abdc51a0de8f';

		 
			SELECT @JsonData =
			(
				SELECT @LotSN AS '批号' FOR JSON PATH
			);
			EXEC API_SendWXGroupImage @Key = @Key1,                               --群机器人Key  
									  @title = @title,
									  @JsonData = @JsonData,                      --消息内容,换行使用char(10)   
									  @I_ReturnMessage = @I_ReturnMessage OUTPUT; --需要@的用户工号,以逗号分开   
  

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
