
-- =============================================
-- Author:		<1002873>
-- Create date: <02 23 2024 11:58AM>
-- Description:	为LwqxManageItem创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[LwqxManageItemSaveData]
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
@OAStatus  int=0,
@LwqxManageId  char(12)='',
@Url  varchar(200)='',
@IsCancel  bit=0,
@FTPId  char(12)='',
@CreateUser  varchar(50)='',
@FileName  varchar(200)='',
@OAID  varchar(50)='',
@CreateDate DATETIME = NULL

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

	declare @FieldsValueOld nvarchar(max);
	declare @FieldsValueNew nvarchar(max);
	declare @FieldsChanged nvarchar(max);
	DECLARE @BaseUrl VARCHAR(100) = 'http://172.16.9.118/OrBitPluginServiceR15/Upgrade/cloudkanban/';
	DECLARE @OAJSON NVARCHAR(MAX) = '';
	DECLARE @OAUser VARCHAR(50) = '2000314';  --1002764
	DECLARE @KanBanName NVARCHAR(50);
    DECLARE @OATitle NVARCHAR(100);
	
	SELECT @KanBanName = b.KanbanGroupTypeName
	FROM LwqxManage a
	INNER JOIN KanbanGroupType b ON a.KanBanGroupTypeId = b.KanbanGroupTypeId
	WHERE a.LwqxManageId = @I_ParentPKId;
	
	SET @KanBanName = SUBSTRING(@KanBanName, 1, LEN(@KanBanName) - 2);
	SET @OATitle = 'DIP 炉温曲线流程-' + ISNULL(@KanBanName, '') + '-' + CONVERT(varchar, GETDATE(), 120);

	set @I_ReturnMessage=''
	set @I_IsNewRow = 0
	set @I_ExceptionFieldName=''
	set @ModifyObject='LwqxManageItem'   --这里必须要是当前操作的表名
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
	SELECT @FileName = FtpFileName FROM FtpFile WHERE FtpFileId = @FTPId;
	SET @Url = @BaseUrl + @FileName;

	IF ISNULL(@FileName, '') = ''
	BEGIN
		SET @I_ReturnMessage = 'ServerMessage:请上传图片!';
		RETURN -1;
	END
	

    if not exists(SELECT LwqxManageItemId FROM LwqxManageItem WHERE LwqxManageItemId=@I_PKId)
	BEGIN
		Insert into LwqxManageItem(
			 LwqxManageId,
			 Url,
			 FTPId,
			 LwqxManageItemId,
			 CreateUser,
			 FileName,
			 OAStatus
	  	)Values(
			 @I_ParentPKId,
			 @Url,
			 @FTPId,
			 @I_PKId,
			 @I_OrBitUserName,
			 @FileName,
			 50
		 )

		set @I_IsNewRow=1		
		set @ModifyType='Insert'
		--获取刚刚插入的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged OUTPUT
		
		--自动提交OA审批
		SELECT @OAJSON = (
			SELECT @OAUser AS creator,
				'42573' AS workflowid,
				'1' AS isNextFlow,
				'1' AS ifhead,
				@OATitle AS title,
				(
					SELECT 
						--@OAUser AS 'config_shenqr',
						'1' AS 'sqlx',
						@FileName AS 'file_xanggfj.filename',
						@Url AS 'file_xanggfj.url'
						FOR JSON PATH
				) AS main
			FOR JSON PATH, WITHOUT_ARRAY_WRAPPER	
		)
		
		EXEC dbo.API_CreateOAWorkflow 
        	@Data = @OAJSON,
        	@WorkflowId = @OAID OUTPUT;
        
        IF ISNULL(@OAID, '') <> ''
        BEGIN
        	UPDATE LwqxManageItem SET OAID = @OAID, OAStatus = 20 WHERE LwqxManageItemId = @I_PKId;
        END
        ELSE
        BEGIN
        	SET @I_ReturnMessage = 'ServerMessage:提交OA流程失败，请联系IT!'
        	RETURN -1;
        END
	end
    else
	BEGIN
		SELECT @OAStatus = OAStatus FROM LwqxManageItem WHERE LwqxManageItemId = @I_PKId;
		IF @OAStatus <> 10
		BEGIN
			SET @I_ReturnMessage = 'ServerMessage:OA流程已提交，禁止修改!';
			RETURN -1;
		END
		
		--获更新前的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

		Update LwqxManageItem set 
		    Url=@Url,
		    FTPId=@FTPId,
		    CreateUser=@I_OrBitUserName,
		    FileName=@FileName
	    WHERE LwqxManageItemId=@I_PKId

		 set @ModifyType='Update'
		--获更新后的记录,并进行比较
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueNew output
		EXEC	SysGetTableFieldsCompare @FieldsValueOld,@FieldsValueNew,@FieldsChanged OUTPUT
		
		IF @OAStatus = 10
		BEGIN
			--自动提交OA审批
			SELECT @OAJSON = (
				SELECT @OAUser AS creator,
				'42573' AS workflowid,
				'1' AS isNextFlow,
				'1' AS ifhead,
				@OATitle AS title,
				(
					SELECT 
						--@OAUser AS 'config_shenqr',
						'1' AS 'sqlx',
						@FileName AS 'file_xanggfj.filename',
						@Url AS 'file_xanggfj.url'
						FOR JSON PATH
				) AS main
			FOR JSON PATH, WITHOUT_ARRAY_WRAPPER	
			)
			
			EXEC dbo.API_CreateOAWorkflow 
	        	@Data = @OAJSON,
	        	@WorkflowId = @OAID OUTPUT;
	        
	        IF ISNULL(@OAID, '') <> ''
	        BEGIN
	        	UPDATE LwqxManageItem SET OAID = @OAID, OAStatus = 20 WHERE LwqxManageItemId = @I_PKId;
	        END
	        ELSE
	        BEGIN
	        	SET @I_ReturnMessage = 'ServerMessage:提交OA流程失败，请联系IT!'
	        	RETURN -1;
	        END
		END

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