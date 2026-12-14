
-- =============================================
-- Author:		<1001714>
-- Create date: <05 21 2020  7:57PM>
-- Description:	为SMTICBurnItem创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SMTICBurnItemSaveData]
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
@WorkcenterName  varchar(10)='',
@ICProductName NVARCHAR(50) = '',
@ICProductId NVARCHAR(12)='',
@MOName  NVARCHAR(50)='',
@SOName  varchar(10)='',
@SoftPath  nvarchar(300)='',
@SoftStatus  int=0,
@CreateUserId  char(12)='',
--@UsedDate  datetime=null,
@BurnType  nvarchar(20)='',
@MD51 NVARCHAR(50) = '',
@MD52 NVARCHAR(50) = '',
@CompileTime NVARCHAR(50) = '',
@RepeatRrder NVARCHAR(50) = '',
@ProjectName NVARCHAR(50) = '',
@ProjectChecksum NVARCHAR(50) = '',
@TaskName NVARCHAR(50) = '',
@ICPackage NVARCHAR(50) = '',
@DCode NVARCHAR(50) = '',
@SoftVer NVARCHAR(800) = '',
@LotQty DECIMAL(18, 4) = 0,
@UsedDate DATETIME = NULL,
@MarkNo NVARCHAR(50) = '',
@MD51URL NVARCHAR(500) = '',
@MD52URL NVARCHAR(500) = '',
@UpdateCount NVARCHAR(50) = '',
@OANumber VARCHAR(50) = ''
--用户变量结束
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行SaveData,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解SaveData过程如何编写，请参考我们提供的示例_SampleProjectSaveData
	
	INSERT INTO InterfaceExecLog(itemname, LogContent) VALUES ('SMTICBurnItemSaveData', @I_PKId)

	declare @ModifyObject nvarchar(50)
	declare @ModifyType nvarchar(20)
	declare	@return_value int
	declare @S_ReturnMessage nvarchar(100)
	DECLARE @ProductName NVARCHAR(50)

	declare @FieldsValueOld nvarchar(max)
	declare @FieldsValueNew nvarchar(max)
	declare @FieldsChanged nvarchar(max)

	set @I_ReturnMessage=''
	set @I_IsNewRow = 0
	set @I_ExceptionFieldName=''
	set @ModifyObject='SMTICBurnItem'   --这里必须要是当前操作的表名
	set @ModifyType =''
	
	--SET @I_ParentPKId = 'ICBH000000VU';
	
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end

	IF ISNULL(@MOName,'') = ''
	begin
		set @I_ReturnMessage='ServerMessage:工单号为必输项：'+@MOName
		return -1
	END

		IF @ICProductName NOT IN (
		SELECT DISTINCT p.prdname
		FROM    dbo.MO A WITH ( NOLOCK )
		INNER JOIN MOItem B ( NOLOCK ) ON B.MOId = A.MOId 
		INNER JOIN dbo.Product p ON p.ProductId = B.ProductId
		WHERE A.MOName = @MOName
		AND  ProductDescription LIKE'%IC%'
	)
	BEGIN
    
	DECLARE @serviceMsg  NVARCHAR(max)
	 EXEC [dbo].[Proc_CallWebServiceDoId]
            @I_ReturnMessage = @serviceMsg OUTPUT ,
            @parameter = @MOName ,
            @methodName = N'UpDateMO';	


	
	END
    
	
	IF NOT EXISTS(SELECT TOP 1 1 FROM dbo.MO WHERE MOName=@MOName)
	begin
		set @I_ReturnMessage='ServerMessage:工单号不存在，请重新输入：'+@MOName
		return -1
	end

	--IF NOT EXISTS(SELECT SMTICBurnItemId FROM SMTICBurnItem WHERE SMTICBurnItemId=@I_PKId)
	--BEGIN
	--	IF EXISTS(SELECT TOP 1 1 FROM dbo.SMTICBurnItem WHERE MOName=@MOName AND SMTICBurnId=@I_ParentPKId AND ICProductId=@ICProductId)
	--	begin
	--		set @I_ReturnMessage='ServerMessage:已存在该工单数据：'+@MOName
	--		return -1
	--	end
	--END 


	IF ISNULL(@ICProductName,'') = ''
	begin
		set @I_ReturnMessage='ServerMessage:料号为必输项：'+@ICProductName
		return -1
	END



	

	
	
	
	IF NOT EXISTS(
		SELECT DISTINCT p.prdname
		FROM    dbo.MO A WITH ( NOLOCK )
		INNER JOIN MOItem B ( NOLOCK ) ON B.MOId = A.MOId 
		INNER JOIN dbo.Product p ON p.ProductId = B.ProductId
		WHERE A.MOName = @MOName AND p.prdname = @ICProductName
		--AND  ProductDescription LIKE'%IC%'
	)
	BEGIN
    


		set @I_ReturnMessage='ServerMessage:输入的料号无效，请检查1!'+@ICProductName+@MOName;
		return -1
	END
	
	SELECT @ICProductId=ProductId FROM dbo.Product WHERE prdname= @ICProductName

	IF NOT EXISTS(SELECT TOP 1 1 FROM dbo.Product WHERE prdname= @ICProductName) 
	begin
		set @I_ReturnMessage='ServerMessage:料号不存在，请检查：'+@ICProductName
		return -1
	END

	DECLARE @MoId CHAR(12)='',@ProductId CHAR(12) = ''
	SELECT TOP 1 @MoId=moid FROM dbo.MO WHERE MOName=@MOName
	SELECT TOP 1 @ProductId=ProductId FROM dbo.Product WHERE prdname= @ICProductName
	
	SELECT @ProductName = b.prdname
	FROM MO a 
	INNER JOIN Product b ON a.ProductId = b.ProductId
	WHERE a.MOId = @MOId;

	IF NOT EXISTS (SELECT TOP 1 1  FROM  dbo.MO m WITH(NOLOCK) 
					INNER JOIN dbo.MOItem i WITH(NOLOCK)ON i.MOId = m.MOId
					WHERE m.MOID=@MOID AND i.ProductId=@ProductId 
				   )
	BEGIN
		SET @I_ReturnMessage = 'ServerMessage:当前扫描料号与当前工单BOM物料不匹配，请检查！';
        RETURN -1;
	END
		


	IF ISNULL(@MD51,'') = ''
	begin
		set @I_ReturnMessage='ServerMessage:MD5值1为必输项：'+@MD51
		return -1
	END

	IF ISNULL(@MD52,'') = ''
	begin
		set @I_ReturnMessage='ServerMessage:MD5值2为必输项：'+@MD51
		return -1
	END

	IF '/' IN(@MD51,@MD52)
	begin
		set @I_ReturnMessage='ServerMessage:MD5值1/MD5值2不允许用斜杠，若此工单无数据，请用横杠 - 代替：'+@MD51
		return -1
	END


	/*IF ISNULL(@CompileTime,'') = ''
	begin
		set @I_ReturnMessage='ServerMessage:编译时间为必输项：'
		return -1
	END*/

	SELECT TOP 1 @SOName=SOName FROM dbo.MO WHERE MOName= @MOName

	--各种规则检查段开始
	--判断是否有命名冲突
	-- if exists(select XXXXId from XXXX 
	--	where XXXXName=@XXXXName and XXXId  != @I_PKId)		
	--	begin
	--		set @I_ReturnMessage='NamingConflicts'
	--		set @I_ExceptionFieldName='XXXName'
	--		return -1
	--	end

    if NOT EXISTS(SELECT SMTICBurnItemId FROM SMTICBurnItem WHERE SMTICBurnItemId=@I_PKId)
	BEGIN

		IF EXISTS(SELECT TOP 1 1 FROM dbo.SMTICBurnItem WHERE MOName=@MOName AND SMTICBurnId=@I_ParentPKId AND ICProductId=@ProductId)
		begin
			set @I_ReturnMessage='ServerMessage:已存在该工单数据,工单+料号重复：'+@MOName +'--'+@ProductId
			return -1
		end


		Insert into SMTICBurnItem(
				 WorkcenterName,
				 SMTICBurnItemId,
				 SMTICBurnId,
				 ICProductId,
				 MOName,
				 SoftPath,
				 SoftVer,
				 CustModel,
				 SoftStatus,
				 CreateUserId,
				 --LotQty,
				 --UsedDate,
				 SOName,
				 BurnType,
				 MD51,MD52,CompileTime
				  ,RepeatRrder
				,ProjectName
				,ProjectChecksum
				,TaskName
				,ICPackage
				,DCode
				,MD51URL
				,MD52URL
				,updateCount
      )Values(
				 @WorkcenterName,
				 @I_PKId,
				 @I_ParentPKId,
				 @ICProductId,
				 @MOName,
				 @SoftPath,
				 @SoftVer,
				 @ProductName,
				 @SoftStatus,
				 @I_OrBitUserId,
				 --@LotQty,
				 --@UsedDate,
				 @SOName,
				 @BurnType ,@MD51,@MD52,@CompileTime
				 ,@RepeatRrder
				,@ProjectName
				,@ProjectChecksum
				,@TaskName
				,@ICPackage
				,@DCode
				,@MD51URL
				,@MD52URL
				,@updateCount
				 --WHEN '贴片前，前端IC房烧录' THEN 0
				 --WHEN '贴片后，后端PC房烧录' THEN 1 
				 --WHEN '母片读出后烧录' THEN 2
				 --WHEN '其他' THEN 3 END
				 )

			set @I_IsNewRow=1		
			set @ModifyType='Insert'
			--获取刚刚插入的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

		end
        else
		begin
			
			DECLARE @SMTICBurnItemId CHAR(12) = ''
			SELECT TOP 1 @SMTICBurnItemId=SMTICBurnItemId FROM dbo.SMTICBurnItem WHERE MOName=@MOName AND SMTICBurnId=@I_ParentPKId AND ICProductId=@ProductId

			if ISNULL(@SMTICBurnItemId,'') <> ''
			BEGIN
				IF ISNULL(@SMTICBurnItemId,'') <> @I_PKId
				BEGIN
					set @I_ReturnMessage='ServerMessage:已存在该工单数据,工单+料号重复：'+@MOName +'--'+@ProductId
					RETURN -1
				END
				
			END


			--获更新前的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

				Update SMTICBurnItem set 
			    WorkcenterName=@WorkcenterName,
			    ICProductId=@ProductId,
			    MOName=@MOName,
			    SoftPath=@SoftPath,
			    SoftVer=@SoftVer,
			    SoftStatus=@SoftStatus,
			    CreateUserId=@I_OrBitUserId,
			    --LotQty=@LotQty,
			    --UsedDate=@UsedDate,
			    SOName=@SOName,
			    BurnType=@BurnType,MD51=@MD51,MD52=@MD52,CompileTime=@CompileTime ,MD52URL=@MD52URL,MD51URL=@MD51URL
				,RepeatRrder=@RepeatRrder
				,ProjectName=@ProjectName
				,ProjectChecksum=@ProjectChecksum
				,TaskName=@TaskName
				,ICPackage = @ICPackage
				,DCode=@DCode
				,updateCount=@updateCount
				--WHEN '贴片前，前端IC房烧录' THEN 0
				-- WHEN '贴片后，后端PC房烧录' THEN 1 
				-- WHEN '母片读出后烧录' THEN 2
				-- WHEN '其他' THEN 3 END 
				 WHERE SMTICBurnItemId=@I_PKId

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

				
			INSERT INTO InterfaceExecLog(itemname, LogContent) VALUES ('SMTICBurnItemSaveData', @I_PKId)

		return 0

END















