
-- =============================================
-- Author:		<yf1002>
-- Create date: <07  4 2022 11:54AM>
-- Description:	为FirstConfirm创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[FirstConfirmSaveData]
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
@Moname  varchar(20)='',
@CreateUser  nchar(30)='',
@Soid  varchar(12)='',
@Productid  varchar(12)='',
@Customerid  varchar(12)='',
@SoName  varchar(20)=''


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
	set @ModifyObject='FirstConfirm'   --这里必须要是当前操作的表名
	set @ModifyType =''
	
	SELECT @Soid = SOID FROM SO WHERE SOName = @SoName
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

    if not exists(SELECT FirstConfirmId FROM FirstConfirm WHERE FirstConfirmId=@I_PKId)
		begin
		Insert into FirstConfirm(
				 Moname,
				 CreateUser,
				 Soid,
				 Productid,
				 FirstConfirmID,
				 Customerid,
				 SoName
      )Values(
				 @Moname,
				 @I_OrBitUserId,
				 @Soid,
				 @Productid,
				 @I_PKId,
				 @Customerid,
				 @SoName)

			set @I_IsNewRow=1		
			set @ModifyType='Insert'
			--获取刚刚插入的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

		end
        else
		begin
			--获更新前的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

				Update FirstConfirm set 
			    Moname=@Moname,
			    CreateUser=@I_OrBitUserId,
			    Soid=@Soid,
			    Productid=@Productid,
			    Customerid=@Customerid,
			    SoName=@SoName WHERE FirstConfirmId=@I_PKId

			 set @ModifyType='Update'
			--获更新后的记录,并进行比较
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueNew output
			EXEC	SysGetTableFieldsCompare @FieldsValueOld,@FieldsValueNew,@FieldsChanged OUTPUT

		END
        IF NOT EXISTS(SELECT TOP 1 1 FROM dbo.ConfirmObject WHERE FirstConfirmID = @I_PKId)
		BEGIN
		   DECLARE @pkid TABLE(id INT,pkid VARCHAR(12))
		   
		   DECLARE @i INT 
		   DECLARE @addlist TABLE(id INT IDENTITY(1,1),Usercodeid VARCHAR(12),UserCodeName NVARCHAR(20),ComfirmName NVARCHAR(50),Procename VARCHAR(50))
		   SELECT @i = COUNT(1) FROM dbo.UserCode WHERE ParentUserCodeId ='URC1000002NP'
		   INSERT INTO @pkid
		           ( id, pkid )
		   EXEC dbo.SysGetObjectPKIdBatch @ObjectId = '', -- char(12)
		       @ObjectName = N'ConfirmObject', -- nvarchar(100)
		       @RowCount = @i -- int
			INSERT INTO @addlist
			        ( Usercodeid,UserCodeName,	ComfirmName,  Procename )
		    SELECT UserCodeId, UserCodeName,dbo.ConvertStrToClumn(UserCodeDescription,'/',1),dbo.ConvertStrToClumn(UserCodeDescription,'/',2) 
			FROM dbo.UserCode WHERE ParentUserCodeId = 'URC1000002NP'

		   
		  INSERT INTO dbo.ConfirmObject
		          ( ConfirmObjectId,
                      FirstConfirmID,ConfirmCodeid,ComfirmName,ObjectDescription,ProceName,
                      ObjectResult,PathFile,JesonTxt,CreateDate,CreteUsername,ConfirmUser,ConfirmDate)
		  SELECT a.pkid,@I_PKId,b.Usercodeid,b.UserCodeName,b.ComfirmName,		      
		      b.Procename,'',
			    CASE WHEN b.UserCodeName ='BOM' THEN 'SAP->Z_PP04PN-PP通用查询->BOM查询与批量导出'
				     WHEN b.UserCodeName ='工单抛料' THEN 'SAP->CO02生产订单信息系统'
					 WHEN b.UserCodeName ='软件发放卡' THEN 'OA->流程[AV-1502/TV 1505)->流程查询(->流程标题中输入订单号'
					 WHEN b.UserCodeName ='ECN/DCN' THEN 'lm.mtc.local/PLM/ChangeManagement.aspx,PLM>ECN,DCN'  
				END,  
			  '',GETDATE(),@I_OrBitUserName,'',null FROM @pkid a
		      INNER JOIN @addlist b ON b.id = a.id  
		END
--		SELECT * FROM dbo.UserCode WHERE UserCodeId IN
--(
--'URC1000002NQ',
--'URC1000002NR',
--'URC1000002NS',
--'URC1000002NT'
--)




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