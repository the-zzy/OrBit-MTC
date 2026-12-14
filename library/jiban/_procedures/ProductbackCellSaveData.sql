-- =============================================
-- Author:		<benson>
-- Create date: <06 22 2016 11:33AM>
-- Description:	为Model_Product创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductbackCellSaveData]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_IsNewRow BIT = 0 OUTPUT ,				--向客户端报告是否是新行
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT , --向客户端报告引起冲突的字段
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKId CHAR(12) = '' ,				--主键
    @I_SourcePKId CHAR(12) = '' ,			--执行拷贝时传入的源主键  
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(100) = '' ,		--插件参数
--以上变量为服务固定接口参数，必须在每一个Save过程中实现。
--以下参与必须与该元对象数据在MetadataField表中提供的字段一一对应。

--警告:	以下变量请一定要赋以默认值，否则前台程序会报错
--提示：元数据在MetadataField表中提供的所有字段必须全部包含在Save过程中
--      否则会导致因在更新时为参数不找到出前台程序报错。>
--提示：以下是用户变量定义段，如有用户变量定义段，请将上面@I_Parameter nvarchar(100)=''后面加上,号！
@ProductId CHAR(12) = '' ,
@ProductName NVARCHAR(50) = '' ,
@ProductRootId NVARCHAR(12) = '' ,
@BackCellName NVARCHAR(20)=''
--@ProductRevision NVARCHAR(20) = '' ,
--@ProductDescription NVARCHAR(100) = '' ,
--@IsDefaultProduct BIT = 0 ,
--@IsActivity BIT = 0 ,
--@SafeStorageTime FLOAT ,
--@ProductFIFOid NVARCHAR(1) = '' ,
--@ProductFIFO NVARCHAR(1) = '0' ,
--@WorkcenterID NVARCHAR(12) = '' ,
--@WorkcenterName NVARCHAR(50) = '' ,
--@Locationid NVARCHAR(12) = '' ,
--@locationName NVARCHAR(50) = '' ,
--@AgeTestTime FLOAT = 0 ,
--@materialtype VARCHAR(1) = '' ,
--@MaterialtypeName NVARCHAR(50) = '' ,
--@ComponentFlag CHAR(1) = '',
--@PlanType nvarchar(50)='',
--@EngDesc NVARCHAR(200)='',

--@ProductTypeSTDID CHAR(12) = '',
--@ProductTypeName  NVARCHAR(50)='' ,
--@ProductTypeDescription	 nvarchar(1000) = '' ,
--@WHPerson   NVARCHAR(50) = '',
--@PWHPerson nvarchar(50)=''
--用户变量结束
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行SaveData,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解SaveData过程如何编写，请参考我们提供的示例_SampleProjectSaveData

    DECLARE @ModifyObject NVARCHAR(50);
    DECLARE @ModifyType NVARCHAR(20);
    DECLARE @return_value INT;
    DECLARE @S_ReturnMessage NVARCHAR(100);

    DECLARE @FieldsValueOld NVARCHAR(MAX);
    DECLARE @FieldsValueNew NVARCHAR(MAX);
    DECLARE @FieldsChanged NVARCHAR(MAX);

    SET @I_ReturnMessage = '';
    SET @I_IsNewRow = 0;
    SET @I_ExceptionFieldName = '';
    SET @ModifyObject = 'Product';   --这里必须要是当前操作的表名
    SET @ModifyType = '';
	
	--set @I_ReturnMessage='No PKId applied' + @ProductFIFOid
   -- return -1
 --  set @I_ReturnMessage='不存在该产品料号：［'+ @I_PKId +']'+ CONVERT(CHAR,ISNULL(@materialtype,'')) + '/' + ISNULL(@ProductName,'')
	--return -1
		

	--没有申请到主键就退出
    IF LTRIM(@I_PKId) = ''
    BEGIN
        SET @I_ReturnMessage = 'No PKId applied';
        RETURN -1;
    END;

	--各种规则检查段开始
	--判断是否有命名冲突
	-- if exists(select XXXXId from XXXX 
	--	where XXXXName=@XXXXName and XXXId  != @I_PKId)		
	--	begin
	--		set @I_ReturnMessage='NamingConflicts'
	--		set @I_ExceptionFieldName='XXXName'
	--		return -1
	--	end

    IF NOT EXISTS ( SELECT  ProductId
                    FROM    Product
                    WHERE   prdname = @ProductName )
    BEGIN	
        SET @I_ReturnMessage = '不存在该产品料号：［' + @ProductName + ']';
        RETURN -1;
    END;
    ELSE
    BEGIN
		--获更新前的记录

	UPDATE PRODUCT SET BACKCELLNAME=@BACKCELLNAME
	WHERE prdname=@ProductName


        SET @ModifyType = 'Update';
		--获更新后的记录,并进行比较
        EXEC SysGetTableFieldsCombine
            @ModifyObject ,
            @I_PKId ,
            @FieldsValueNew OUTPUT;
        EXEC SysGetTableFieldsCompare
            @FieldsValueOld ,
            @FieldsValueNew ,
            @FieldsChanged OUTPUT;

    END;

    
    RETURN 0;

END;



