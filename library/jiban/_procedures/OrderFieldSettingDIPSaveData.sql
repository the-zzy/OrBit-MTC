
-- =============================================
-- Author:		<Billy>
-- Create date: <2018.11.30>
-- Description:	为OrderFieldSetting DIP 预置数据保存视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[OrderFieldSettingDIPSaveData]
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
    @MOId CHAR(12) = '' ,
    @MOName NVARCHAR(50) = '' ,
    @CreateDate DATETIME = NULL ,
    @CreateUserName NVARCHAR(50) = '' ,
    @ModifyDate DATETIME = NULL ,
    @OrderName NVARCHAR(50) = '' ,
    @ProductId CHAR(12) = '' ,
    @ProductName NVARCHAR(50) = '' ,
    @Quantity DECIMAL(18, 2) = 0 ,
    @SOName NVARCHAR(50) = '' ,
    @CustomerModel NVARCHAR(100) = '' ,   --客户机型
    @ROKUPID VARCHAR(20) = '' ,
    @Country VARCHAR(30) = '' ,
    @SOName1 VARCHAR(20) = '' ,
    @Trademark NVARCHAR(500) = '' ,
    @SwVersion NVARCHAR(50) = '' ,
    @HwVersion NVARCHAR(50) = '' ,
    @OrderSort VARCHAR(10) = '' , -- 订单类型 DH
    @RemoteControlType VARCHAR(20) = '' ,  -- 遥控器类型
    @KeyName VARCHAR(30) = '' , --- 烧录的KEYNAME
    @Device VARCHAR(20) = '' , -- 烧录的Device
    @PID VARCHAR(20) = ''  -- 烧录的PID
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
    DECLARE @PProductName NVARCHAR(100)= '';
    DECLARE @SendMsg NVARCHAR(MAX);

    DECLARE @FieldsValueOld NVARCHAR(MAX);
    DECLARE @FieldsValueNew NVARCHAR(MAX);
    DECLARE @FieldsChanged NVARCHAR(MAX);

    SET @I_ReturnMessage = '';
    SET @I_IsNewRow = 0;
    SET @I_ExceptionFieldName = '';
    SET @ModifyObject = 'OrderFieldSetting';   --这里必须要是当前操作的表名
    SET @ModifyType = '';

    DECLARE @InterfaceAutoExecId CHAR(12)= '';
    DECLARE @LineSequence NVARCHAR(20)= '';
    DECLARE @SOItemId CHAR(12)= '';
	
	--没有申请到主键就退出
    IF LTRIM(@I_PKId) = ''
    BEGIN
        SET @I_ReturnMessage = 'No PKId applied';
        RETURN -1;
    END;

    IF ISNULL(@SOName, '') = ''
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:请输入销售订单号!';
        SET @I_ExceptionFieldName = 'SOName';
        RETURN -1;
    END;






    IF ISNULL(@ProductId, '') = ''
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:请输入产品ID!';
        SET @I_ExceptionFieldName = 'SOName';
        RETURN -1;
    END;

    IF ISNULL(@ProductName, '') = ''
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:请输入产品料号!';
        SET @I_ExceptionFieldName = 'SOName';
        RETURN -1;
    END;
	
    IF NOT EXISTS ( SELECT  1
                    FROM    SO
                    WHERE   SOName = @SOName ) AND NOT EXISTS ( SELECT  1
                                                                FROM    MO
              WHERE   SOName = @SOName )
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:销售订单号 [' + @SOName + '] 无效,请重新输入';
        SET @I_ExceptionFieldName = 'SOName';
        RETURN -1;
    END;
	
	--按品号建立检查
    IF ISNULL(@ProductId, '') <> ''
    BEGIN
        IF EXISTS ( SELECT  1
                    FROM    OrderFieldSetting
                    WHERE   SOName = @SOName AND ProductId = @ProductId AND OrderFieldSettingId <> @I_PKId AND OrderType = 'DIP' )
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:销售订单 [' + @SOName + '] 品号 [' + @ProductName + '] 记录已存在，不允许重复!' + @ProductId;
            RETURN -1;
        END;
    END;

		------根据订单号，从OA得出2个参数
    DECLARE @ServiceUrl VARCHAR(500)= '';
    DECLARE @ResponseText NVARCHAR(MAX)= '';
    DECLARE @FunName VARCHAR(30)= '';
    DECLARE @IntlCode NVARCHAR(2000)= '';
    DECLARE @i NVARCHAR(1000)= '';
    DECLARE @LabelExtras NVARCHAR(2000)= '';

 --   SET @ServiceUrl = 'http://oa.szmtc.com.cn:88/westvalley/qw/query/0301.jsp?dh=' + @SOName;
    

    SET @ServiceUrl = 'http://192.168.70.21/westvalley/qw/query/0301.jsp?dh=' + @SOName;
    SET @FunName = 'getMobileCodeInfo';

    EXEC @ResponseText = dbo.MESCallHelperHttp_ExecRequest
        @url = @ServiceUrl , -- nvarchar(500)
        @reqData = N'' , -- nvarchar(max)
        @headers = N'' , -- nvarchar(max)
        @reqMethod = N'POST'; -- nvarchar(50)
    --END;
	
    SET @i = REPLACE(REPLACE(@ResponseText, CHAR(10), ''), CHAR(13), '');
	PRINT @i -- <html><head><meta http-equiv="Content-Type" content="text/html; charset=utf-8" /><title>禁止上网提示</title><link href="../css/terminal.css" rel="stylesheet" type="text/css" /></head><script language="JavaScript" type="text/JavaScript">// Added by csz in [2011-9-13] for the customize for malaysia: access denied page should show ip addr information etc.var strShow = "According to the access control policy, you are not allowed to access this website. If you have any doubt, please contact the network administrator.";function defendXSSReplace(str){  	var s = "";	if(str.length == 0) return "";	s = str.replace(/&/g,"&amp;");	s = s.replace(/</g,"&lt;");	s = s.replace(/>/g,"&gt;");	s = s.replace(/ /g,"&nbsp;");	s = s.replace(/\'/g,"&#39;");	s = s.replace(/\"/g,"&quot;");	return s;  }function getParamString(name){    var strHref = window.location.href;	var intPos = strHref.indexOf("?");    if(-1 == intPos)    {        return '';    }    	var strRight = strHref.substr(intPos + 1);  // get the paramete


    IF ISNULL(@i, '') <> '{"dataArray":[]}' AND CHARINDEX('[[', @i) >0
    BEGIN

        SELECT  @i = SUBSTRING(@i, CHARINDEX('[[', @i) + 2, CHARINDEX(']]', @i) - CHARINDEX('[[', @i) - 2);

        DECLARE @TempParam TABLE
            (
              Seq INT IDENTITY(1, 1) ,
              ParamValue NVARCHAR(200)
            );

        INSERT  INTO @TempParam ( ParamValue )
        SELECT value
		FROM OPENJSON(@ResponseText, '$.dataArray[0]');

		--商标
        IF ISNULL(@Trademark, '') = ''
        BEGIN              
            SELECT  @Trademark = ParamValue
            FROM    @TempParam
            WHERE   Seq = 1; 
        END;

		--客户型号
        IF ISNULL(@CustomerModel, '') = ''
        BEGIN   
            SELECT  @CustomerModel = ParamValue
            FROM    @TempParam
            WHERE   Seq = 2;           
        END;

		--国家
        IF ISNULL(@Country, '') = ''
        BEGIN       
            SELECT  @Country = ParamValue
            FROM    @TempParam
            WHERE   Seq = 3;       
        END;

	
		-- 遥控器类型
        IF ISNULL(@RemoteControlType, '') = ''
        BEGIN   
            SELECT  @RemoteControlType = ParamValue
            FROM    @TempParam
            WHERE   Seq = 4;      
        END;

		--国际码
        SELECT  @IntlCode = ParamValue
        FROM    @TempParam
        WHERE   Seq = 5;

		--标签附加信息
      SELECT  @LabelExtras = ParamValue
        FROM    @TempParam
        WHERE   Seq = 6;

        --EXEC sp_OADestroy
        --    @Object;

    END;   --- oa 中同步

    SELECT  @PProductName = ProductRoot.ProductName
    FROM    Product
    INNER JOIN ProductRoot ON ProductRoot.ProductRootId = Product.ProductRootId
    WHERE   ProductId = @ProductId;

    IF NOT EXISTS ( SELECT  OrderFieldSettingId
                    FROM    OrderFieldSetting
                    WHERE   OrderFieldSettingId = @I_PKId )
    BEGIN
		--关联品号
        IF ISNULL(@ProductId, '') <> ''
        BEGIN
            DECLARE @ProductCount INT = 0;
            SELECT  @ProductCount = ISNULL(COUNT(OrderFieldSettingId), 0)
            FROM    OrderFieldSetting
            WHERE   SOName = @SOName AND OrderType = 'DIP';
			--如果是新建的第一个，则默认添加00
            IF @ProductCount = 0
            BEGIN
                SET @OrderName = @SOName + '10';
            END;
            ELSE
          BEGIN
                IF @ProductCount <= 9
                    SET @OrderName = @SOName + '1' + CAST(@ProductCount AS VARCHAR);
                ELSE
                    SET @OrderName = @SOName + CAST(@ProductCount AS VARCHAR);
            END;
        END;

        IF EXISTS ( SELECT  OrderFieldSettingId
                    FROM    OrderFieldSetting
                    WHERE   OrderName = @OrderName AND OrderType = 'DIP' AND OrderFieldSettingId != @I_PKId )
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:订单号+行项目号不能重复'+@OrderName;
            SET @I_ExceptionFieldName = 'OrderName';
            RETURN -1;
        END;

		---写入订单预置表
        INSERT  INTO OrderFieldSetting ( OrderFieldSettingId, OrderName, SOName, SOItemId, ProductId, ProductName,
                                         CustomerModel, Quantity, OrderType, CreateUserId, ModifyUserId, ROKUPId,
                                         Country, SwVersion, HwVersion, Trademark, OrderSort, RemoteControlType, KeyName,
                                         Device, PID )
        VALUES  ( @I_PKId, @OrderName, @SOName, @SOItemId, @ProductId, @PProductName, @CustomerModel, @Quantity, 'DIP',
                  @I_OrBitUserId, @I_OrBitUserId, @ROKUPID, @Country, @SwVersion, @HwVersion, @Trademark, @OrderSort,
                  @RemoteControlType, ISNULL(@KeyName, ''), ISNULL(@Device, ''), ISNULL(@PID, '') );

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
		--锁定，不允许修改
        IF EXISTS ( SELECT TOP 1
                            OrderFieldSettingId
                    FROM    OrderFieldSetting
                    WHERE   IsLock = 1 AND OrderFieldSettingId = @I_PKId )
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:订单设置已被锁定，不允许修改!';
            RETURN -1;
        END;

		--获更新前的记录
        EXEC SysGetTableFieldsCombine
            @ModifyObject ,
            @I_PKId ,
            @FieldsValueOld OUTPUT;

        UPDATE  OrderFieldSetting
        SET     SOName = @SOName, SOItemId = @SOItemId, ProductId = @ProductId, ProductName = @PProductName,
                CustomerModel = @CustomerModel, Quantity = @Quantity, SwVersion = @SwVersion, HwVersion = @HwVersion,
                ModifyUserId = @I_OrBitUserId, ModifyDate = GETDATE(), ROKUPId = @ROKUPID, Country = @Country,
                Trademark = @Trademark, OrderSort = @OrderSort, RemoteControlType = @RemoteControlType,
                KeyName = ISNULL(@KeyName, ''), Device = ISNULL(@Device, ''), PID = ISNULL(@PID, '')
        WHERE   OrderFieldSettingId = @I_PKId;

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
   --- UPDATE so SET LCBH = @LCBH,sb = @sb,xsgj = @XSGJ,gsxh=@GSXH,KHXH=@KHXH WHERE SOName = @SOName
   
    -- add by lzh 订单设置增加品质审核
    IF NOT EXISTS (
    	SELECT 1 FROM OrderFieldSettingCheck WHERE OrderFieldSettingId = @I_PKId AND IsAudit = 0
    )
    BEGIN
	    SET @SendMsg = '订单【' + @OrderName + '】已创建，请品质审核!';
	    
	    DECLARE @OrderFieldSettingCheckId CHAR(12);
		EXEC SysGetObjectPKId '', 'OrderFieldSettingCheckId', @OrderFieldSettingCheckId OUTPUT;
	    
    	INSERT INTO OrderFieldSettingCheck(OrderFieldSettingCheckId, OrderFieldSettingId, ModifyDate)
    	VALUES(@OrderFieldSettingCheckId, @I_PKId, GETDATE())
    END
    ELSE 
    BEGIN
	    SET @SendMsg = '订单【' + @OrderName + '】已更新，请品质审核!';
	    
    	UPDATE OrderFieldSettingCheck SET ModifyDate = GETDATE() WHERE OrderFieldSettingId = @I_PKId AND IsAudit = 0
    END
    
    EXEC API_SendWXGroupMsg
		@Key = 'e880d3ad-4711-4e7e-a3b4-6b454a328bc6',
		@Msg  = @SendMsg,
		@Workcode = '',
		@Type = 'text';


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





