-- =============================================
-- Author:		<LZH>
-- Create date: <2023.08.01>
-- Description:	为KanBanItem创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[KanBanItem_DIP_Setting_SaveData]
@I_ReturnMessage NVARCHAR(MAX)='' OUTPUT,  --返回的信息,支持多语言
@I_IsNewRow BIT = 0 OUTPUT,				--向客户端报告是否是新行
@I_ExceptionFieldName NVARCHAR(100)='' OUTPUT, --向客户端报告引起冲突的字段
@I_LanguageId CHAR(1)='1',				--客户端传入的语言ID
@I_PlugInCommand VARCHAR(5)='',		--插件命令
@I_OrBitUserId CHAR(12)='',			--用户ID
@I_OrBitUserName NVARCHAR(100)='',	--用户名
@I_ResourceId	CHAR(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName NVARCHAR(100)='',	--资源名
@I_PKId CHAR(12) = '',				--主键
@I_SourcePKId CHAR(12)='',			--执行拷贝时传入的源主键  
@I_ParentPKId CHAR(12)='',			--父级主键
@I_Parameter NVARCHAR(100)='',		--插件参数
--以上变量为服务固定接口参数，必须在每一个Save过程中实现。

--以下参与必须与该元对象数据在MetadataField表中提供的字段一一对应。

--警告:	以下变量请一定要赋以默认值，否则前台程序会报错
--提示：元数据在MetadataField表中提供的所有字段必须全部包含在Save过程中
--      否则会导致因在更新时为参数不找到出前台程序报错。>
--提示：以下是用户变量定义段，如有用户变量定义段，请将上面@I_Parameter nvarchar(100)=''后面加上,号！
@ItemName  NVARCHAR(100)='',
@ItemTitle  NVARCHAR(1000)='',
@ItemType NVARCHAR(10)='',
@ItemUrl  NVARCHAR(200)='',
@PauseTime  INT=0,
@IsHeaderShow BIT=0, 
@IsHidden BIT=0,
@SQLDoMethod NVARCHAR(200)='',
@NoticeMesage VARCHAR(MAX)='',
@ExampleImage NVARCHAR(200)='',
@ExampleImageEx NVARCHAR(200)='',
@background NVARCHAR(200)='',
@BackgroundStyle NVARCHAR(1000)='',
@BackgroundImage NVARCHAR(200)=''

--用户变量结束
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行SaveData,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解SaveData过程如何编写，请参考我们提供的示例_SampleProjectSaveData

	DECLARE @ModifyObject NVARCHAR(50)
	DECLARE @ModifyType NVARCHAR(20)
	DECLARE	@return_value INT
	DECLARE @S_ReturnMessage NVARCHAR(100)

	DECLARE @FieldsValueOld NVARCHAR(MAX)
	DECLARE @FieldsValueNew NVARCHAR(MAX)
	DECLARE @FieldsChanged NVARCHAR(MAX)
	DECLARE @FileName NVARCHAR(200)
	DECLARE @KanBan_KanBanItemId CHAR(12)
	DECLARE @KanBanItemTypeId CHAR(12)

	SET @ExampleImage=REPLACE(REPLACE(@ExampleImage,'C:\Inetpub\wwwroot\',''),'\','/') --[Upload File Path]

	SET @I_ReturnMessage=''
	SET @I_IsNewRow = 0
	SET @I_ExceptionFieldName=''
	SET @ModifyObject='KanBanItem'   --这里必须要是当前操作的表名
	SET @ModifyType =''
	
	SET @ItemType = 'OECHARTS'
	
	--没有申请到主键就退出
	IF LTRIM(@I_PKId)=''
	BEGIN
		SET @I_ReturnMessage='No PKId applied'
		RETURN -1
	END 
	IF (@ItemType='MRZ' OR @ItemType='HTML') AND LEN(RTRIM(@ItemUrl))=0
	BEGIN
		SET @I_ReturnMessage='ItemUrl Can not be empty'
		RETURN -1
	END
	IF @ItemType='TABLE' AND LEN(RTRIM(@SQLDoMethod))=0
	BEGIN
		SET @I_ReturnMessage='SQLDoMethod Can not be empty'
		RETURN -1
	END
	
	IF EXISTS(SELECT 1 FROM dbo.KanBanItem WHERE ItemName=@ItemName AND KanBanItemId<>@I_PKId)
	BEGIN
		SET @I_ReturnMessage='ServerMessage:看板项目【'+@ItemName+'】重复！'
		RETURN -1
	END
	
	IF NOT EXISTS(SELECT KanBanItemId FROM dbo.KanBanItem WHERE KanBanItemId=@I_PKId)
	BEGIN
		/*SET @I_ReturnMessage='无法添加';
		RETURN -1*/
		
		INSERT INTO dbo.KanBanItem(
				 KanBanItemId,
				 ItemName,
				 ItemTitle,
				 ItemType,
				 ItemUrl,
				 PauseTime,
				 KanBanId,
				 IsHeaderShow,
				 IsHidden,
				 SQLDoMethod,
				 NoticeMesage,
				 ExampleImage,
				 background,
				 BackgroundStyle,
				 BackgroundImage
			 )VALUES(
				 @I_PKId,
				 @ItemName,
				 @ItemTitle,
				 @ItemType,
				 @ItemUrl,
				 @PauseTime,
				 @I_ParentPKId,
				 @IsHeaderShow,
				 @IsHidden,
				 @SQLDoMethod,
				 @NoticeMesage,
				 @ExampleImage,
				 @background,
				 @BackgroundStyle,
				 @BackgroundImage)

		SET @I_IsNewRow=1
		SET @ModifyType='Insert'
		
		--增加关联关系
		EXEC dbo.SysGetObjectPKId '','KanBan_KanBanItem',@KanBan_KanBanItemId OUTPUT
		INSERT INTO dbo.KanBan_KanBanItem(KanBan_KanBanItemId, KanBanId, KanBanItemId, KanBanSequence, IsActivity)
		VALUES (@KanBan_KanBanItemId, @I_ParentPKId, @I_PKId, 09, 1)
			
		/*IF @I_SourcePKId<>''
		BEGIN 
			
			EXEC	@return_value = [dbo].[KanBanItemCopyData]
				@I_ReturnMessage = @I_ReturnMessage OUTPUT,
				@I_PKId = @I_PKId,
				@I_SourcePKId = @I_SourcePKId 
				SET @ModifyType='Copy' 
				 
		END*/

		--OECHARTS项目;UPDATE/INSERT;orbchay,HH0102;2021/06/30 15:15:14:1698
		IF @ItemType='OECHARTS'
		BEGIN
			DECLARE @KanBanITEM_EchartId CHAR(12)=''
			--申请主键
			EXEC dbo.SysGetObjectPKId '','KanBanITEM_Echart',@KanBanITEM_EchartId OUTPUT
			INSERT INTO dbo.KanBanITEM_Echart
			     (
			         KanBanITEM_EchartId,
			         Kanban_KanBanItemId,
			         EchartDIVName,
			         EChartType,
			         CreateDate,
			         IsActive
			     )
			VALUES
			     (
			         @KanBanITEM_EchartId,
					 @I_PKId,
					 @ItemName,
					 'line', --随便
					 GETDATE(),
					 1
			     )
		END



		--编辑用户;UPDATE/INSERT;orbchay,HH0102;2021/06/30 15:15:14:1698
		DECLARE @KanBanItem_EditUserId CHAR(12)=''
		--申请主键
		EXEC dbo.SysGetObjectPKId '','KanBanItem_EditUser',@KanBanItem_EditUserId OUTPUT

		INSERT INTO dbo.KanBanItem_EditUser
				(
					KanBanItem_EditUserId,
					KanBanItemId,
					UserId,
					CreateDate
				)
		VALUES
				(
					@KanBanItem_EditUserId,
					@I_PKId,
					@I_OrBitUserId,
					GETDATE()
				)
			
		--获取刚刚插入的记录
		EXEC	dbo.SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged OUTPUT

	END
	ELSE
	BEGIN
		--获更新前的记录
		EXEC	dbo.SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld OUTPUT

		UPDATE dbo.KanBanItem SET 
			ItemName=@ItemName,
			ItemTitle=@ItemTitle,
			ItemUrl=@ItemUrl,
			ItemType=@ItemType,
			PauseTime=@PauseTime,IsHeaderShow=@IsHeaderShow,
			IsHidden=@IsHidden,SQLDoMethod=@SQLDoMethod,
			NoticeMesage=@NoticeMesage,
			ExampleImage=@ExampleImage,
			background=@background,
			BackgroundStyle=@BackgroundStyle,
			BackgroundImage=@BackgroundImage
		WHERE KanBanItemId=@I_PKId

		SET @ModifyType='Update'
		--获更新后的记录,并进行比较
		EXEC	dbo.SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueNew OUTPUT
		EXEC	dbo.SysGetTableFieldsCompare @FieldsValueOld,@FieldsValueNew,@FieldsChanged OUTPUT

	END
	
	IF @BackgroundImage <> '' --AND @ItemName LIKE '%炉温曲线%'
	BEGIN
		SELECT @FileName = FtpFileName FROM FtpFile WHERE FtpFileId = @BackgroundImage;
		--SET @BackgroundStyle = 'background:url(mtckb_image/LWQX/' + @FileName + ');background-position: center center;background-repeat: no-repeat;background-size: contain;background-color: #464646;height: calc(100% - 110px);'
		--UPDATE dbo.KanBanItem SET BackgroundStyle = @BackgroundStyle WHERE KanBanItemId = @I_PKId;
		SET @BackgroundStyle = 'propValue":"Upgrade/cloudkanban/' + @FileName;
	
		IF EXISTS (
			SELECT 1 FROM dbo.KanBanITEM_Echart 
			WHERE Kanban_KanBanItemId = @I_PKId AND EchartDIVName LIKE '%炉温曲线%'
		)
		BEGIN
			UPDATE dbo.KanBanITEM_Echart 
			SET EchartScript = '{
    "canvasStyleData":{
        "width":1200,
        "height":740,
        "preWidth":1200,
        "preHeight":740,
        "scale":100,
        "background":"rgba(76, 33, 109, 1)",
        "name":"炉温曲线",
        "dataSource":{
            "apiName":"",
            "apiParamer":"",
            "optionData":{

            }
        }
    },
    "componentData":[
        {
            "component":"v-picture",
            "label":"图片",
            "icon":"el-icon-picture",
            "' + @BackgroundStyle +  '",' +
            '"animations":[

            ],
            "events":{

            },
            "ChartType":1,
            "style":{
                "height": 740,
                "top":0,
                "left": 160
            },
            "isLock":false,
            "id":"d402e5f8-d8b3-4f80-a04a-300af580bee1"
        }
    ]
}'
			WHERE Kanban_KanBanItemId = @I_PKId AND EchartDIVName LIKE '%炉温曲线%';
		END
		/*ELSE 
		BEGIN
			EXEC dbo.SysGetObjectPKId '','KanBanItemType',@KanBanItemTypeId OUTPUT
			INSERT INTO dbo.KanBanItemType(KanBanItemTypeId, KanBanItemId, TypeName, StyleText)
			values(@KanBanItemTypeId, @I_PKId, 'page', @BackgroundStyle)
		END*/
		
		
		
	END
	ELSE
	BEGIN
		IF EXISTS (
			SELECT 1 FROM dbo.KanBanITEM_Echart 
			WHERE Kanban_KanBanItemId = @I_PKId AND EchartDIVName LIKE '%炉温曲线%'
		)
		BEGIN
			UPDATE dbo.KanBanITEM_Echart 
			SET EchartScript = ''
			WHERE Kanban_KanBanItemId = @I_PKId AND EchartDIVName LIKE '%炉温曲线%';
		END
	END
	
	

	--最后将所做的修改入修改历史中
	IF @FieldsChanged<>''
	EXEC	[dbo].[SysWriteInModifyHistory]
			@ObjectName = @ModifyObject,
			@TablePKId = @I_PKId ,
			@ModifyType = @ModifyType,
			@UserName = @I_OrBitUserName,
			@ModifyHistory =  @FieldsChanged




	RETURN 0

END
