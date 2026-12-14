
-- =============================================
-- Author:		<benson>
-- Create date: <06 22 2016 11:33AM>
-- Description:	为Model_Product创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductInvSaveData]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,      --返回的信息,支持多语言
    @I_IsNewRow BIT = 0 OUTPUT ,                      --向客户端报告是否是新行
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT , --向客户端报告引起冲突的字段
    @I_LanguageId CHAR(1) = '1' ,                     --客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,                --插件命令
    @I_OrBitUserId CHAR(12) = '' ,                    --用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,             --用户名
    @I_ResourceId CHAR(12) = '' ,                     --资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,              --资源名
    @I_PKId CHAR(12) = '' ,                           --主键
    @I_SourcePKId CHAR(12) = '' ,                     --执行拷贝时传入的源主键  
    @I_ParentPKId CHAR(12) = '' ,                     --父级主键
    @I_Parameter NVARCHAR(100) = '' ,                 --插件参数
--以上变量为服务固定接口参数，必须在每一个Save过程中实现。
--以下参与必须与该元对象数据在MetadataField表中提供的字段一一对应。

--警告:	以下变量请一定要赋以默认值，否则前台程序会报错
--提示：元数据在MetadataField表中提供的所有字段必须全部包含在Save过程中
--      否则会导致因在更新时为参数不找到出前台程序报错。>
--提示：以下是用户变量定义段，如有用户变量定义段，请将上面@I_Parameter nvarchar(100)=''后面加上,号！
    @ProductId CHAR(12) = '' ,
    @ProductName NVARCHAR(50) = '' ,
    @ProductRootId NVARCHAR(12) = '' ,
    @ProductRevision NVARCHAR(20) = '' ,
    @ProductDescription NVARCHAR(100) = '' ,
    @IsDefaultProduct BIT = 0 ,
    @IsActivity BIT = 0 ,
    @SafeStorageTime FLOAT ,
    @WaitStayCyCle INT = 0 ,
    @ProductFIFOid NVARCHAR(1) = '' ,
    @ProductFIFO NVARCHAR(1) = '0' ,
    @WorkcenterID NVARCHAR(12) = '' ,
    @WorkcenterName NVARCHAR(50) = '' ,
    @Locationid NVARCHAR(12) = '' ,
    @locationName NVARCHAR(50) = '' ,
    @AgeTestTime FLOAT = 0 ,
    @materialtype VARCHAR(1) = '' ,
    @MaterialtypeName NVARCHAR(50) = '' ,
    @ComponentFlag CHAR(1) = '' ,
    @PlanType NVARCHAR(50) = '' ,
    @EngDesc NVARCHAR(200) = '' ,
    @EngVendorAddr NVARCHAR(100) = '' ,
    @EngVendorname NVARCHAR(100) = '' ,
    @EngModel NVARCHAR(100) = '' ,
    @ProductTypeSTDID CHAR(12) = '' ,
    @ProductTypeName NVARCHAR(50) = '' ,
    @ProductTypeDescription NVARCHAR(1000) = '' ,
    @WHPerson NVARCHAR(50) = '' ,
    @whpersonname NVARCHAR(30) = '' ,
    @PWHPerson NVARCHAR(50) = '' ,
	@PWHPersonname NVARCHAR(50) = '',
    @ArrivalTerm NVARCHAR(50) = '' ,
    @factoryid CHAR(12) = '' ,
    @factoryname NVARCHAR(50) = '' ,
    @lgort NVARCHAR(10) = '' ,
    @Grade VARCHAR(5) = '',
	@IsAgvCell BIT = 0,
	@ToolGroupid VARCHAR(12) ='',
	@ToolGroupname NVARCHAR(50)='',
	@CellType VARCHAR(10)='',
	@ProductUsageAddress VARCHAR(50) = '',
	@IsBigTray BIT =0,
	@BigTrayDeposit NVARCHAR(20)=''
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
    SET @ModifyObject = N'Product'; --这里必须要是当前操作的表名
    SET @ModifyType = N'';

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

	IF @ProductTypeName  NOT IN('A类','AB类') AND @BigTrayDeposit <> ''
	   BEGIN
        SET @I_ReturnMessage = '只有A类，AB类物料才允许大盘料寄存';
        RETURN -1;
    END;

	IF @ProductTypeName NOT IN('A类','AB类') AND @IsBigTray =1
	   BEGIN
        SET @I_ReturnMessage = '只有A类，AB类物料才存在大盘物料';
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
    DECLARE @PersonInfoID CHAR(12);
    IF ISNULL(@WHPerson, '') <> ''
    BEGIN
        SELECT  @PersonInfoID = PersonInfoId
        FROM    dbo.PersonInfo WITH ( NOLOCK )
        WHERE   PersonNumber = @WHPerson;

        IF ISNULL(@PersonInfoID, '') = ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:仓管员不存在：［' + @WHPerson + ']';
            RETURN -1;
        END;

        DECLARE @WareWorkcenterid CHAR(12);

        IF NOT EXISTS ( SELECT  1
                        FROM    dbo.PersonInfo WITH ( NOLOCK )
                        WHERE   PersonDescription = '基板资材部' AND IsActivity = '1' AND PersonNumber = @WHPerson )
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:仓管员［' + @WHPerson + ']不属于基板资材部或该仓管员没有激活，请检查！！！';
            RETURN -1;
        END;
    END;
    IF NOT EXISTS ( SELECT  ProductId
                    FROM    Product WITH ( NOLOCK )
                    WHERE   ProductId = @I_PKId )
    BEGIN

        SET @I_ReturnMessage = 'ServerMessage:不存在该产品料号：［' + @I_PKId + ']';
        RETURN -1;


    END;
    ELSE
    BEGIN
        --获更新前的记录
        EXEC SysGetTableFieldsCombine
            @ModifyObject ,
            @I_PKId ,
            @FieldsValueOld OUTPUT;

        UPDATE  Product
        SET     ProductFIFO = @ProductFIFOid, ModifyUserId = @I_OrBitUserId, SafeStorageTime = @SafeStorageTime,
                WaitStayCyCle = @WaitStayCyCle, WorkCenterId = @WorkcenterID, LocationId = @Locationid,
                AgeTestTime = @AgeTestTime, EngDesc = @EngDesc, EngVendorname = @EngVendorname,
                EngVendorAddr = @EngVendorAddr, EngModel = @EngModel, MaterialType = @materialtype,
                ModifyDate = GETDATE(), ComponentFlag = ISNULL(@ComponentFlag, '0'),IsAgvCell = @IsAgvCell,
                ProductDescription = @ProductDescription, PlanType = @PlanType, ProductTypeSTDID = @ProductTypeSTDID,
                WHPerson = @WHPerson, PWHPerson = @PWHPerson, ArrivalTerm = @ArrivalTerm,CellType=@CellType,
			--EngModel = CASE WHEN ISNULL(EngModel,'') = '' THEN @EngDesc ELSE EngModel END,
                FactoryID = @factoryid, Grade = @Grade,ToolGroupid = @ToolGroupid, ProductUsageAddress = @ProductUsageAddress,
				IsBigTray=@IsBigTray,BigTrayDeposit=@BigTrayDeposit
        WHERE   ProductId = @I_PKId;


        --当有KG的物料时，同步更新物料的仓管及类别，add by 1001570 2021-04-06
        IF EXISTS ( SELECT  1
                    FROM    dbo.Product WITH ( NOLOCK )
                    WHERE   prdname = 'KG' + @ProductName )
        BEGIN
            UPDATE  dbo.Product
            SET     WHPerson = @WHPerson,ModifyDate = GETDATE(), ProductTypeSTDID = @ProductTypeSTDID
            WHERE   prdname = 'KG' + @ProductName;
        END;

        DECLARE @KGProductName NVARCHAR(50);
        IF LEFT(@ProductName, 2) = 'KG'
        BEGIN
            SET @KGProductName = RIGHT(@ProductName, LEN(@ProductName) - 2);
            UPDATE  dbo.Product
            SET     WHPerson = @WHPerson,ModifyDate = GETDATE(),ProductTypeSTDID = @ProductTypeSTDID
            WHERE   prdname = @KGProductName;
        END;

        --同步WMS物料类别仓管员 add by 1001942 20210-04-26
        UPDATE  a
        SET     a.WHPerson = b.WHPerson
        FROM    dbo.Product a
        INNER JOIN dbo.Product b ON a.prdname = 'KG' + b.prdname
        WHERE   a.prdname LIKE 'KG%' AND ISNULL(a.WHPerson, '') = '' AND ISNULL(a.WHPerson, '') <> ISNULL(b.WHPerson, '');

        UPDATE  a
        SET   ModifyDate = GETDATE(),  a.ProductTypeSTDID = b.ProductTypeSTDID 
        FROM    dbo.Product a
        INNER JOIN dbo.Product b ON a.prdname = 'KG' + b.prdname
        WHERE   a.prdname LIKE 'KG%' AND ISNULL(a.ProductTypeSTDID, '') = '' AND ISNULL(a.ProductTypeSTDID, '') <> ISNULL(b.ProductTypeSTDID,
            '');

        SET @ModifyType = N'Update';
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

    DECLARE @Product_LGORTId CHAR(12);
    EXEC SysGetObjectPKId
        '' ,
        'Product_LGORT' ,
        @Product_LGORTId OUTPUT;

    IF ISNULL(@WareWorkcenterid, '') <> ''
    BEGIN

        IF NOT EXISTS ( SELECT  1
                        FROM    dbo.Product_LGORT
                        WHERE   ProductId = @I_PKId AND FactoryId = 'FAC10000000L' )
        BEGIN
            INSERT  INTO dbo.Product_LGORT ( Product_LGORTId, ProductId, FactoryId, LGORT, CreateDate, DivisionId,
                                             modifydate, EnableQty, FixQty )
            VALUES  ( @Product_LGORTId, -- Product_LGORTId - char(12)
                      @ProductId,       -- ProductId - char(12)
                      'FAC10000000L',   -- FactoryId - char(12)
                      @lgort,           -- LGORT - nvarchar(50)
                      GETDATE(),        -- CreateDate - datetime
                      '',               -- DivisionId - char(12)
                      GETDATE(),        -- modifydate - datetime
                      NULL,             -- EnableQty - decimal
                      NULL              -- FixQty - decimal
                      );

        END;
        ELSE
        BEGIN
            UPDATE  dbo.Product_LGORT
            SET     LGORT = @lgort
            WHERE   ProductId = @I_PKId AND FactoryId = 'FAC10000000L';
        END;
    END;

	--2022/2/14刘伟杰，选择湿敏度等级以后，将数据自动保存到MSLGradeItem
    DECLARE @MSLGradeId CHAR(12)= '';
    SELECT  @MSLGradeId = MSLGradeId
    FROM    dbo.MSLGrade
    WHERE   Grade = @Grade;

    IF NOT EXISTS ( SELECT TOP 1
                            1
                    FROM    dbo.MSLGradeItem WITH ( NOLOCK )
                    WHERE   ProductId = @ProductId )
    BEGIN
        DECLARE @MSLGradeItemId CHAR(12);
        EXEC SysGetObjectPKId
            '' ,
            'MSLGradeItem' ,
            @MSLGradeItemId OUTPUT;
        INSERT  dbo.MSLGradeItem ( MSLGradeItemId, MSLGradeId, ProductId, IsCancel, CreateDate )
                SELECT  @MSLGradeItemId,       -- MSLGradeItemId - char(12)
                        @MSLGradeId,       -- MSLGradeId - char(12)
                        ProductId,       -- ProductId - char(12)
                        0,        -- IsCancel - int
                        GETDATE() -- CreateDate - datetime
                FROM    dbo.Product
                WHERE   ProductId = @I_PKId;
    END;
    ELSE
    BEGIN	    

        UPDATE  dbo.MSLGradeItem
        SET     MSLGradeId = @MSLGradeId
        WHERE   ProductId = @I_PKId;
	
    END;
	

    RETURN 0;

END;















