
-- =============================================
-- Author:		<yf1002>
-- Create date: <01 24 2019  4:51PM>
-- Description:	为IQCReportRohs创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[IQCReportRohsSaveData]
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

@IQCReportRohsid varchar(12)='',
@RohsReportName  nvarchar(50)='',
@productid  VARCHAR(12)='',
@productname VARCHAR(12)='',
@VendorAbbr NVARCHAR(50)='',
@MaxName NVARCHAR(50)='',
@MinName NVARCHAR(50)='',
@RohsFlag VARCHAR(5)='',
@TestResult VARCHAR(10)='',
@Weight   NVARCHAR(20)='',
@DeliveryDate Datetime = NULL,
@TestDate     DATETIME =NULL,
@EnableDate DATETIME =NULL,
@CIppm  DECIMAL(18,5)=0,
@CRppm DECIMAL(18,5)=0,
@ASppm DECIMAL(18,5)=0,
@CDppm DECIMAL(18,5) = 0,
@Hgppm DECIMAL(18,5) =0,
@BRppm DECIMAL(18,5) = 0,
@PBppm DECIMAL(18,5)=0,
@Note  NVARCHAR(200)='',
@WorkPath NVARCHAR(30)='',
@TestType NVARCHAR(50)='',
@SafeMaterial BIT = 0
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
	DECLARE @Vendorid VARCHAR(12)=''

	set @I_ReturnMessage=''
	set @I_IsNewRow = 0
	set @I_ExceptionFieldName=''
	set @ModifyObject='IQCReportRohs'   --这里必须要是当前操作的表名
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
	SELECT @RohsFlag = rohsflag FROM dbo.IQCReport WHERE IQCReportid = @I_ParentPKId
	--select dateadd(d,-day(getdate()),dateadd(m,2,getdate()))

		IF ISNULL(@RohsFlag,1) ='H'
		 SET  @EnableDate =  DATEADD(DAY,15,@TestDate)    ----DATEADD(d,-day(getdate()),dateadd(m,1,getdate()))
		ELSE  
		IF ISNULL(@RohsFlag,1) ='S'
		  SET  @EnableDate = DATEADD(DAY,30,@TestDate) 
		ELSE
		SET  @EnableDate = DATEADD(DAY,60,@TestDate)   ---DATEADD(d,-day(getdate()),dateadd(m,3,getdate()))

        IF @TestType='盐雾测试'
		   SET @EnableDate =  DATEADD(DAY,7,@TestDate) 
		--SELECT CONVERT(CHAR,GETDATE(),23)

    if not exists(SELECT IQCReportRohsId FROM IQCReportRohs WHERE IQCReportRohsId=@I_PKId)
		BEGIN
       

		--SELECT @RohsReportName = 'GB/MTC' + CONVERT(CHAR(9),RIGHT(MAX(RohsReportName),9) + 1)  FROM dbo.IQCReportRohs 
		SET @productid = ''
		SELECT  @productid =  Productid FROM product WHERE prdname = @productname 
		IF ISNULL(@productid,'')=''
		BEGIN
            set @I_ReturnMessage='ServerMessage:请输入有效的产品料号！'
			SET @I_ExceptionFieldName = 'Productname'
		    RETURN -1
		end

		

	
	 	SELECT @vendorid = VendorId FROM dbo.Vendor WHERE VendorAbbr = @VendorAbbr

		Insert into dbo.IQCReportRohs (IQCReportRohsid, IQCReportid, RohsReportName, Productid, RohsFlag, MaxName, MinName, TestResult, WorkPath, Vendorid, [Weight],
		                                 DeliveryDate, TestDate, Note, Createuserid, CreateUserName, CreateDate, CIppm, 
										 CRppm, ASppm, CDppm, HGppm, BRppm, PBppm,EnableDate,TestType)
		VALUES   (@I_PKId,@I_ParentPKId,@RohsReportName,@productid,@RohsFlag,@MaxName,@MinName,@TestResult,@WorkPath,@Vendorid,@Weight,@DeliveryDate,@TestDate,@Note,
		          @I_OrBitUserId,@I_OrBitUserName,GETDATE(),@CIppm,@CRppm,@ASppm,@CDppm,@HGppm,@BRppm,@PBppm,@EnableDate,@TestType
				 )

		--set @I_ReturnMessage='Servermessage:'+ @RohsReportName + '/' + @I_PKId
		--return -1

			set @I_IsNewRow=1		
			set @ModifyType='Insert'
			--获取刚刚插入的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

		end
        else
		begin
			--获更新前的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

				--set @I_ReturnMessage='ServerMessage:' + CONVERT(CHAR,@EnableDate,23) + @i_pkid
		        --  RETURN -1

				Update IQCReportRohs set rohsreportname = @rohsreportName,
			    Note=@Note,
			    ASppm=@ASppm,
			    BRppm=@BRppm,
			    CIppm=@CIppm,
			    DeliveryDate=@DeliveryDate,
			    CDppm=@CDppm,
			    Createuserid=@I_OrBitUserId,
			    WorkPath=@WorkPath,
			    PBppm=@PBppm,EnableDate = @EnableDate,
			    CreateUserName=@I_OrBitUserName,
			    Vendorid=@Vendorid,
			    TestDate=@TestDate,TestType=@TestType,
			    HGppm=@HGppm,
			    TestResult=@TestResult,
			    CRppm=@CRppm,
			    [Weight]=@Weight WHERE IQCReportRohsId=@I_PKId

			 set @ModifyType='Update'
			--获更新后的记录,并进行比较
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueNew output
			EXEC	SysGetTableFieldsCompare @FieldsValueOld,@FieldsValueNew,@FieldsChanged OUTPUT

		END
         UPDATE dbo.Product SET SafeMaterial = @SafeMaterial  WHERE ProductId = @productid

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



