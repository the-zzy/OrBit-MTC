
-- =============================================
-- Author:		<1002731>
-- Create date: <03  2 2022  6:05PM>
-- Description:	为TypeCodeItem创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[TypeCodeItemSaveData]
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
@TypeCodeIteme005  nvarchar(100)='',
@TypeCodeId  char(12)='',
@TypeCodeIteme001  nvarchar(100)='',
@TypeCodeIteme002  nvarchar(100)='',
@TypeCodeIteme003  nvarchar(100)='',
@IsStart  bit=0,
@TypeCodeItemeType  nvarchar(100)='',
@TypeCodeIteme101  nvarchar(100)='',
@TypeCodeIteme102  nvarchar(100)='',
@TypeCodeIteme103  nvarchar(100)='',
@CreateCodeUser  nvarchar(50)='',
@TypeCodeIteme004  nvarchar(100)='',
@TypeCodeDate DATETIME=NULL,
@CreateDate DATETIME=null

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
	set @ModifyObject='TypeCodeItem'   --这里必须要是当前操作的表名
	set @ModifyType =''
	
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	END
	
	if NOT EXISTS (
		SELECT 1
		FROM TypeCodeUser
		WHERE TypeCodeId = @I_ParentPKId
		AND UserName = @I_OrBitUserName
		AND IsCancel = 0
	) AND @I_OrBitUserName NOT IN('2061399')
	begin
		set @I_ReturnMessage='非管理人员，不允许此操作'+ @I_OrBitUserName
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

	IF ISNULL(@I_ParentPKId,'') = 'TPCX00000002'   -- 工种插件
	BEGIN
		IF @TypeCodeItemeType NOT IN ('正式工','小时工','临时工','农民工','学生工','代理招聘')
		BEGIN
			SET @I_ReturnMessage = 'ServerMessage:工种维护类型必须为：【正式工/小时工/临时工/农民工/学生工/代理招聘】！'
			RETURN -1
		END
		
	END



	IF ISNULL(@I_ParentPKId,'') = 'TPCX00000003'   -- 工种插件
	BEGIN
		IF ISNULL(@TypeCodeDate,'') = ''
		BEGIN
			SET @I_ReturnMessage = 'ServerMessage:当前字段【日期】为必输项，必须为！'
			RETURN -1
		END
		IF @TypeCodeItemeType NOT IN ('DIP','SMT')
		BEGIN
			SET @I_ReturnMessage = 'ServerMessage:当前字段【维护类型】为车间类型，必须为：【DIP/SMT】！'
			RETURN -1
		END

		SET @IsStart=1
	END

	IF ISNULL(@I_ParentPKId,'') = 'TPCX00000005'   -- 目标单点成本插件
	BEGIN
		IF @TypeCodeItemeType NOT IN ('日级别','月级别')
		BEGIN
			SET @I_ReturnMessage = 'ServerMessage:当前字段【维护类型】为级别，必须为：【日级别/月级别】！'
			RETURN -1
		END

		IF @TypeCodeIteme003 NOT IN ('DIP','SMT','基板')
		BEGIN
			SET @I_ReturnMessage = 'ServerMessage:当前字段【描述003】为车间类型，必须为：【DIP/SMT/基板】！'
			RETURN -1
		END

		
	END


	IF ISNULL(@I_ParentPKId,'') = 'TPCX0000000A'     -- 直通率机型配置
	BEGIN
		
		IF ISNULL(@TypeCodeIteme003,'') =''
		BEGIN
			SET @I_ReturnMessage = 'ServerMessage:型号不能为空'
			RETURN -1
		END

		IF NOT EXISTS(SELECT * FROM dbo.ProductRoot WHERE ProductName=@TypeCodeItemeType )
		BEGIN
			SET @I_ReturnMessage = 'ServerMessage:当前输入料号不存在，请检查：'+@TypeCodeItemeType
			RETURN -1
		END
	END

		IF ISNULL(@I_ParentPKId,'') = 'TPCX0000001P'   -- PCN插件
		BEGIN
       


	     DECLARE @PKID CHAR(12);
	     EXEC dbo.SysGetObjectPKId @ObjectId = '',      -- char(12)
	                               @ObjectName = N'TypeCodeItem',   -- nvarchar(100)
	                               @PKID = @PKID OUTPUT -- char(12)
	     
		
		IF  NOT  EXISTS(SELECT 1 FROM  [192.168.0.246].OrBitXICH.dbo.TypeCodeItem WHERE TypeCodeItemeType=@TypeCodeItemeType )
		INSERT  INTO [192.168.0.246].OrBitXICH.dbo.TypeCodeItem
			(
			   TypeCodeItemID,
			    TypeCodeId,
			    TypeCodeItemeType,
			    IsStart,
			    TypeCodeIteme001,
			    TypeCodeIteme002,
			    TypeCodeIteme003,
			    TypeCodeIteme004,
			    TypeCodeIteme005,
			    TypeCodeDate,
			    CreateCodeUser,
			    CreateDate
			)
			VALUES
			(  
				'JB'+RIGHT(@PKID,10),
			    'TPCX0000002T',       -- TypeCodeId - char(12)
			    @TypeCodeItemeType,      -- TypeCodeItemeType - nvarchar(100)
			    @IsStart,     -- IsStart - bit
			    @TypeCodeIteme001,      -- TypeCodeIteme001 - nvarchar(100)
			    @TypeCodeIteme002,      -- TypeCodeIteme002 - nvarchar(100)
			    @TypeCodeIteme003,      -- c - nvarchar(100)
			    @TypeCodeIteme004,      -- TypeCodeIteme004 - nvarchar(400)
			    @TypeCodeIteme005,      -- TypeCodeIteme005 - nvarchar(500)
			    N'',      -- TypeCodeDate - nvarchar(100)
			    N'',      -- CreateCodeUser - nvarchar(100)
			    GETDATE() -- CreateDate - datetime
			    )

				ELSE  
                UPDATE   [192.168.0.246].OrBitXICH.dbo.TypeCodeItem
				SET TypeCodeIteme001=@TypeCodeIteme001 ,TypeCodeIteme002=@TypeCodeIteme002,TypeCodeIteme003=@TypeCodeIteme003,TypeCodeIteme004=@TypeCodeIteme004,TypeCodeIteme005=@TypeCodeIteme005
				,IsStart=@IsStart
				WHERE TypeCodeItemeType=@TypeCodeItemeType


		END




	IF ISNULL(@I_ParentPKId,'') = 'TPCX0000000B'    -- 直通率百分比设定
	BEGIN
		
		IF ISNULL(@TypeCodeItemeType,'') =''
		BEGIN
			SET @I_ReturnMessage = 'ServerMessage:型号不能为空'
			RETURN -1
		END

		IF ISNULL(@TypeCodeIteme001,'') =''
		BEGIN
			SET @I_ReturnMessage = 'ServerMessage:不良标准不能为空'
			RETURN -1
		END
		IF ISNULL(@TypeCodeIteme002,'') =''
		BEGIN
			SET @I_ReturnMessage = 'ServerMessage:不良下限不能为空'
			RETURN -1
		END
		IF ISNULL(@TypeCodeIteme003,'') =''
		BEGIN
			SET @I_ReturnMessage = 'ServerMessage:不良上限不能为空'
			RETURN -1
		END


		IF CAST(@TypeCodeIteme002 AS DECIMAL(18,5)) < CAST(@TypeCodeIteme001 AS DECIMAL(18,5))
		BEGIN
			SET @I_ReturnMessage = 'ServerMessage:不良下限不能低于不良标准'
			RETURN -1
		END

		IF CAST(@TypeCodeIteme003 AS DECIMAL(18,5)) < CAST(@TypeCodeIteme002 AS DECIMAL(18,5))
		BEGIN
			SET @I_ReturnMessage = 'ServerMessage:不良上限不能低于不良下限'
			RETURN -1
		END
		
	END



    if not exists(SELECT TypeCodeItemId FROM TypeCodeItem WHERE TypeCodeItemId=@I_PKId)
	BEGIN
		
		IF ISNULL(@I_ParentPKId,'') = 'TPCX00000003'   -- 工种插件
		BEGIN
			IF EXISTS(SELECT * FROM dbo.TypeCodeItem WHERE TypeCodeId='TPCX00000003' AND TypeCodeItemeType=@TypeCodeItemeType AND CONVERT(VARCHAR(10),TypeCodeDate,120)=CONVERT(VARCHAR(10),@TypeCodeDate,120))
			BEGIN
				SET @I_ReturnMessage = 'ServerMessage:当前日期已存在数据，请勿重复创建！'
				RETURN -1
			END
		END

		IF ISNULL(@I_ParentPKId,'') = 'TPCX0000000A'  
		BEGIN
			IF EXISTS(SELECT * FROM dbo.TypeCodeItem WHERE TypeCodeId='TPCX0000000A' AND TypeCodeItemeType=@TypeCodeItemeType)
			BEGIN
				SET @I_ReturnMessage = 'ServerMessage:当前料号['+@TypeCodeItemeType+']已存在数据，请勿重复创建！'
				RETURN -1
			END
		END

		IF ISNULL(@I_ParentPKId,'') = 'TPCX0000000B'  
		BEGIN
			IF EXISTS(SELECT * FROM dbo.TypeCodeItem WHERE TypeCodeId='TPCX0000000B' AND TypeCodeItemeType=@TypeCodeItemeType)
			BEGIN
				SET @I_ReturnMessage = 'ServerMessage:当前机型['+@TypeCodeItemeType+']已存在数据，请勿重复创建！'
				RETURN -1
			END
		END

		PRINT  '@I_ParentPKId'
		PRINT  @I_ParentPKId


	


		Insert into TypeCodeItem(
				 TypeCodeIteme005,
				 TypeCodeId,
				 TypeCodeIteme002,
				 TypeCodeIteme003,
				 IsStart,
				 TypeCodeItemeType,
				 TypeCodeIteme001,
				 TypeCodeItemId,
				 CreateCodeUser,
				 TypeCodeIteme004
				 ,CreateDatE,
				  TypeCodeIteme101,
				 TypeCodeIteme102,
				 TypeCodeIteme103,
				 TypeCodeDate
		 )VALUES(
				 @TypeCodeIteme005,
				 @I_ParentPKId,
				 @TypeCodeIteme002,
				 @TypeCodeIteme003,
				 1,
				 @TypeCodeItemeType,
				 @TypeCodeIteme001,
				 @I_PKId,
				 @I_OrBitUserName,
				 @TypeCodeIteme004
				 ,GETDATE()
				 ,@TypeCodeIteme101,
				 @TypeCodeIteme102,
				 @TypeCodeIteme103,
				 @TypeCodeDate
				 )
			--SELECT * FROM dbo.TypeCodeItem WHERE TypeCodeId='TPCX00000002' AND TypeCodeItemId != 'TPCT0000000K' AND TypeCodeItemeType=@TypeCodeItemeType

			IF ISNULL(@I_ParentPKId,'') = 'TPCX00000002'   -- 工种插件
			BEGIN
				UPDATE dbo.TypeCodeItem SET IsStart=0 WHERE TypeCodeId='TPCX00000002' AND TypeCodeItemeType=@TypeCodeItemeType AND TypeCodeItemId <> @I_ParentPKId
			END

			IF ISNULL(@I_ParentPKId,'') = 'TPCX00000005'   -- 目标单点成本插件
			BEGIN
				UPDATE dbo.TypeCodeItem SET IsStart=0 WHERE TypeCodeId='TPCX00000005' AND TypeCodeItemId != @I_PKId AND TypeCodeItemeType=@TypeCodeItemeType AND TypeCodeIteme003=@TypeCodeIteme003

			END

			set @I_IsNewRow=1		
			set @ModifyType='Insert'
			--获取刚刚插入的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

		end
        else
		BEGIN
        
			IF ISNULL(@I_ParentPKId,'') IN ('TPCX0000000A')  
			BEGIN

				IF EXISTS(SELECT TOP 1 1 FROM TypeCodeItem WHERE TypeCodeId=@I_ParentPKId AND TypeCodeItemeType=@TypeCodeItemeType)
				AND NOT EXISTS(SELECT TOP 1 1 FROM TypeCodeItem WHERE TypeCodeItemId=@I_PKId AND TypeCodeItemeType=@TypeCodeItemeType)
				BEGIN
					SET @I_ReturnMessage = 'ServerMessage:数据重复2！'+ @TypeCodeItemeType +'--' + @TypeCodeIteme002
					RETURN -1
				END

			END 

			IF ISNULL(@I_ParentPKId,'') IN ('TPCX0000000B')  
			BEGIN

				IF EXISTS(SELECT TOP 1 1 FROM TypeCodeItem WHERE TypeCodeId=@I_ParentPKId AND TypeCodeItemeType=@TypeCodeItemeType)
				AND NOT EXISTS(SELECT TOP 1 1 FROM TypeCodeItem WHERE TypeCodeItemId=@I_PKId AND TypeCodeItemeType=@TypeCodeItemeType)
				BEGIN
					SET @I_ReturnMessage = 'ServerMessage:当前机型数据重复2！'+ @TypeCodeItemeType +'--'
					RETURN -1
				END

			END 

			--获更新前的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output
				
				Update TypeCodeItem set 
			    TypeCodeIteme005=@TypeCodeIteme005,
			    TypeCodeId=@TypeCodeId,
			    TypeCodeIteme002=@TypeCodeIteme002,
			    TypeCodeIteme003=@TypeCodeIteme003,
				TypeCodeIteme101 = @TypeCodeIteme101,
				TypeCodeIteme102 = @TypeCodeIteme102,
				TypeCodeIteme103 = @TypeCodeIteme103,
			    IsStart=@IsStart,
			    TypeCodeItemeType=@TypeCodeItemeType,
			    TypeCodeIteme001=@TypeCodeIteme001,
			    CreateCodeUser=@I_OrBitUserName,
			    TypeCodeIteme004=@TypeCodeIteme004,TypeCodeDate=@TypeCodeDate
				--,CreateDate=GETDATE() 
				WHERE TypeCodeItemId=@I_PKId


				IF ISNULL(@I_ParentPKId,'') = 'TPCX00000002'  AND ISNULL(@IsStart,0) = 1 -- 工种插件
				BEGIN
					UPDATE dbo.TypeCodeItem SET IsStart=0 WHERE TypeCodeId='TPCX00000002' AND TypeCodeItemId != @I_PKId AND TypeCodeItemeType=@TypeCodeItemeType
				END

				IF ISNULL(@I_ParentPKId,'') = 'TPCX00000005'   -- 目标单点成本插件
				BEGIN
					UPDATE dbo.TypeCodeItem SET IsStart=0 WHERE TypeCodeId='TPCX00000005' AND TypeCodeItemId != @I_PKId AND TypeCodeItemeType=@TypeCodeItemeType AND TypeCodeIteme003=@TypeCodeIteme003
				END

				-- 需求5：PCN 变更完成（研发在界面上取消「是否启用」）
				IF ISNULL(@I_ParentPKId,'') = 'TPCX0000001P' AND ISNULL(@IsStart,0) = 0 AND ISNULL(@TypeCodeItemeType,'') <> ''
				BEGIN
					UPDATE dbo.PCNFirstArticle
					   SET IsPCNChange = 1
					 WHERE SOName = @TypeCodeItemeType
					   AND ISNULL(IsPCNChange,0) = 0
					   AND ISNULL(Iscancel,0) = 0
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








