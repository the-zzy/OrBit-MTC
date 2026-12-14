
-- =============================================
-- Author:		<1001942>
-- Create date: <04  9 2020  5:04PM>
-- Description:	为ProcessRouteTV创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProcessRouteTVSaveData]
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
    @CreateUser VARCHAR(10) = '' ,
    @ProductName VARCHAR(50) ,
    @CommUsedTo VARCHAR(10) = '' ,
    @ManHour NUMERIC(18, 3) = 0 ,
    @CommStatus VARCHAR(10) = '' ,
    @MachineHour NUMERIC(18, 3) = 0 ,
    @Workcenter VARCHAR(10) = '' ,
    @OtherHour NUMERIC(18, 3) = 0 ,
    @FactoryCode VARCHAR(10) = '' ,
    @ProductId CHAR(12) = '' ,
    @ControlKey VARCHAR(10) = '' ,
    @BaseQty INT = 0 ,
    @CKSELKZ VARCHAR(10) = '' ,
    @KText NVARCHAR(60) = ''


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
    SET @ModifyObject = 'ProcessRouteTV';   --这里必须要是当前操作的表名
    SET @ModifyType = '';
	
		--没有申请到主键就退出
		IF LTRIM(@I_PKId) = ''
		BEGIN
			SET @I_ReturnMessage = 'No PKId applied';
			RETURN -1;
		END;

    IF ISNULL(@KText, '') = ''
        SELECT  @KText = LEFT(ProductDescription, 40)
        FROM    dbo.Product
        WHERE   ProductId = @ProductId;

    IF LEFT(@ProductName, 3) NOT IN ( '745', '705', '709', '536', '537', '538', '539', '506', '523' )
    BEGIN
        SET @I_ReturnMessage = '料号未维护，请检查!';
        RETURN -1;
    END; 

    IF LEFT(@ProductName, 3) = '537'
    BEGIN
        SET @Workcenter = '1000SC03';

		IF NOT EXISTS ( SELECT  1
                        FROM    Man_Hour
                        WHERE   ProductType = LEFT(@ProductName, 3) AND Model = SUBSTRING(@ProductName, 5, 4) )
        BEGIN 
            SET @I_ReturnMessage = '料号未维护，请检查!';
            RETURN -1;
        END; 

        SELECT  @ManHour = ManHour, @MachineHour = ManHour, @OtherHour = ManHour
        FROM    Man_Hour
        WHERE   ProductType = '537' AND SUBSTRING(@ProductName, 5, 4) = Model;;
    END; 

    IF LEFT(@ProductName, 3) = '539'
    BEGIN
        SET @Workcenter = '1000SC03';

        SELECT  @ManHour = ManHour, @MachineHour = ManHour, @OtherHour = ManHour
        FROM    Man_Hour
        WHERE   ProductType = '539';
    END; 

    IF LEFT(@ProductName, 3) = '506'
    BEGIN
        SET @Workcenter = '1000SC06';

        SELECT  @ManHour = ManHour, @MachineHour = ManHour, @OtherHour = ManHour
        FROM    Man_Hour
        WHERE   ProductType = '506';
    END; 

    IF LEFT(@ProductName, 3) = '523'
    BEGIN
        SET @Workcenter = '1000SC06';

        SELECT  @ManHour = ManHour, @MachineHour = ManHour, @OtherHour = ManHour
        FROM    Man_Hour
        WHERE   ProductType = '523';
    END; 
	
    IF LEFT(@ProductName, 3) IN ( '536', '538' )
    BEGIN
		
        IF NOT EXISTS ( SELECT  1
                        FROM    Man_Hour
                        WHERE   ProductType = LEFT(@ProductName, 3) AND Model = SUBSTRING(@ProductName, 5, 4) )
        BEGIN 
            SET @I_ReturnMessage = '料号未维护，请检查!';
            RETURN -1;
        END; 
		
        SET @Workcenter = CASE WHEN SUBSTRING(@ProductName, 5, 2) = '4A' THEN '1000SC03'
                               WHEN SUBSTRING(@ProductName, 5, 2) BETWEEN '40' AND '49' THEN '1000SC03'
                               WHEN SUBSTRING(@ProductName, 5, 2) BETWEEN '01' AND '39' THEN '1000SC04'
                               WHEN SUBSTRING(@ProductName, 5, 2) BETWEEN '50' AND '75' THEN '1000SC02'
                          END;
		
        SELECT  @ManHour = ManHour, @MachineHour = ManHour, @OtherHour = ManHour
        FROM    Man_Hour
        WHERE   ProductType = LEFT(@ProductName, 3) AND SUBSTRING(@ProductName, 5, 4) = Model;
    END;

    IF LEFT(@ProductName, 3) IN ( '705', '709', '745' )
    BEGIN
		
        IF NOT EXISTS ( SELECT  1
                        FROM    Man_Hour
                        WHERE   Model = SUBSTRING(@ProductName, 9, 4) )
        BEGIN 
            SET @I_ReturnMessage = '料号未维护，请检查!';
            RETURN -1;
        END; 

        SET @Workcenter = CASE WHEN SUBSTRING(@ProductName, 9, 2) = '4A' THEN '1000SC03'
                               WHEN SUBSTRING(@ProductName, 9, 2) BETWEEN '40' AND '49' THEN '1000SC03'
                               WHEN SUBSTRING(@ProductName, 9, 2) BETWEEN '01' AND '39' THEN '1000SC04'
                               WHEN SUBSTRING(@ProductName, 9, 2) BETWEEN '50' AND '75' THEN '1000SC02'
                          END;
		
        SELECT  @ManHour = ManHour, @MachineHour = ManHour, @OtherHour = ManHour
        FROM    Man_Hour
        WHERE   ProductType = LEFT(@ProductName, 3) AND SUBSTRING(@ProductName, 9, 4) = Model;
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

	

    IF NOT EXISTS ( SELECT  ProcessRouteTVId
                    FROM    ProcessRouteTV
                    WHERE   ProcessRouteTVId = @I_PKId )
    BEGIN
		IF EXISTS ( SELECT TOP 1 1 FROM dbo.ProcessRouteTV WHERE ProductId = @ProductId )
		BEGIN
			SET @I_ReturnMessage = '已存在改品号，请勿重复维护！'
			RETURN -1;
		END

        INSERT  INTO ProcessRouteTV ( BaseQty, CreateUser, CommUsedTo, ManHour, ProcessRouteTVId, CommStatus,
                                      MachineHour, Workcenter, OtherHour, FactoryCode, ProductId, ControlKey, ResourceId,
                                      CKSELKZ, KText )
        VALUES  ( @BaseQty, @I_OrBitUserName, @CommUsedTo, @ManHour, @I_PKId, @CommStatus, @MachineHour, @Workcenter,
                  @OtherHour, @FactoryCode, @ProductId, @ControlKey, @I_ResourceId, @CKSELKZ, @KText );

        SET @I_IsNewRow = 1;		
        SET @ModifyType = 'Insert';
			--获取刚刚插入的记录
        EXEC SysGetTableFieldsCombine
            @ModifyObject ,
            @I_PKId ,
            @FieldsChanged OUTPUT;

    END;
    ELSE
    BEGIN
			--获更新前的记录
        EXEC SysGetTableFieldsCombine
            @ModifyObject ,
            @I_PKId ,
            @FieldsValueOld OUTPUT;

        UPDATE  ProcessRouteTV
        SET     BaseQty = @BaseQty, CreateUser = @I_OrBitUserName, CommUsedTo = @CommUsedTo, ManHour = @ManHour,
                CommStatus = @CommStatus, MachineHour = @MachineHour, Workcenter = @Workcenter, OtherHour = @OtherHour,
                FactoryCode = @FactoryCode, ProductId = @ProductId, ControlKey = @ControlKey, CKSELKZ = @CKSELKZ,
                KText = @KText
        WHERE   ProcessRouteTVId = @I_PKId;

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

    IF EXISTS ( SELECT  1
                FROM    dbo.ProcessRouteItem
                WHERE   ProcessRouteId = @I_PKId )
    BEGIN
        DELETE  FROM dbo.ProcessRouteItem
        WHERE   ProcessRouteId = @I_PKId;
    END; 
	
    DECLARE @ProcessRouteItemId CHAR(12) = '';
    EXEC SysGetObjectPKId
        '' ,
        'ProcessRouteItem' ,
        @ProcessRouteItemId OUTPUT; 

    INSERT  INTO dbo.ProcessRouteItem ( ProcessRouteItemId, ProcessRouteId, MATNR, WERKS, ARBPL, STEUS, VGW01, BMSCH,
                                        VGW02, VGW03, CKSELKZ, KTEXT, IsUpload, UploadDesc, UploadDate, CreateUser,
                                        CreateDate )
    VALUES  ( @ProcessRouteItemId, @I_PKId, @ProductName, @FactoryCode, @Workcenter, @ControlKey, @ManHour, @BaseQty,
              @ManHour, @OtherHour, @CKSELKZ, @KText, 0, N'', '', @I_OrBitUserId, GETDATE() );
	

    	--最后将所做的修改入修改历史中
    IF @FieldsChanged <> ''
        EXEC [dbo].[SysWriteInModifyHistory]
            @ObjectName = @ModifyObject ,
            @TablePKId = @I_PKId ,
            @ModifyType = @ModifyType ,
            @UserName = @I_OrBitUserName ,
            @ModifyHistory = @FieldsChanged;

    RETURN 0;

END;

