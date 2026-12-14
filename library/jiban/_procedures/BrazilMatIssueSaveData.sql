
-- =============================================
-- Author:		<1001714>
-- Create date: <01  3 2020  4:27PM>
-- Description:	为BrazilMatIssue创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
/*
DECLARE @p1 NVARCHAR(4000);
SET @p1 = NULL;
DECLARE @p2 BIT;
SET @p2 = NULL;
DECLARE @p3 NVARCHAR(100);
SET @p3 = NULL;
EXEC BrazilMatIssueSaveData
    @I_ReturnMessage = @p1 OUTPUT ,
    @I_IsNewRow = @p2 OUTPUT ,
    @I_ExceptionFieldName = @p3 OUTPUT ,
    @I_LanguageId = N'2' ,
    @I_OrBitUserId = N'SUR1000004LJ' ,
    @I_OrBitUserName = N'1001714' ,
    @I_ResourceId = N'RES1000001ZD' ,
    @I_ResourceName = N'A4003997N' ,
    @I_PlugInCommand = N'BMIS' ,
    @I_SourcePKId = N'' ,
    @I_PKId = N'BMIS000000RX' ,
    @I_ParentPKId = N'' ,
    @I_Parameter = DEFAULT ,
    @CustomerId = N'CUS10000009Z' ,
    @MatIssueNo = N'' ,
    @CustomerName = N'DCX01' ,
    @CustomerAbbr = N'长兴广电' ,
    @MOId = N'MOD100006S3K' ,
    @MOName = N'001010367099' ,
    @IssueFlag = 0 ,
    @IsNew = 0;BrazilMatIssueSaveData
SELECT  @p1, @p2, @p3;

*/
CREATE PROCEDURE [dbo].[BrazilMatIssueSaveData]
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
    @CustomerId VARCHAR(20) = '' ,
    @MatIssueNo VARCHAR(20) = '' ,
    @CustomerName VARCHAR(20) = '' ,
    @CustomerAbbr NVARCHAR(50) = '' ,
    @IssueFlag BIT = 0 ,
    @IsNew BIT = 0,
	@SAPPickNo VARCHAR(50)='',
	@ModelName NVARCHAR(50)='',
	@PoNo NVARCHAR(50) = '',
	@PickingFrom NVARCHAR(50)='',
	@Remark    NVARCHAR(500)='',
	@MaterialIssuanceId VARCHAR(12)='',
	@MaterialIssuanceNO VARCHAR(50)=''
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
    DECLARE @CurrMatIssueNo VARCHAR(50)= '';

    DECLARE @FieldsValueOld NVARCHAR(MAX);
    DECLARE @FieldsValueNew NVARCHAR(MAX);
    DECLARE @FieldsChanged NVARCHAR(MAX);

    SET @I_ReturnMessage = '';
    SET @I_IsNewRow = 0;
    SET @I_ExceptionFieldName = '';
    SET @ModifyObject = 'BrazilMatIssue';   --这里必须要是当前操作的表名
    SET @ModifyType = '';
	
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


    IF ISNULL(@CustomerId, '') = ''
    BEGIN
        SET @I_ReturnMessage = '客户和工单必须选择！';
        RETURN -1;
    END;

    SELECT  @CustomerName = CustomerName
    FROM    dbo.Customer(NOLOCK)
    WHERE   CustomerId = @CustomerId;

    --IF NOT EXISTS ( SELECT  *
    --                FROM    dbo.MO(NOLOCK)
   --                WHERE   MOName = '00' + @MOName )
    --BEGIN 
    --    SET @I_ReturnMessage = '工单号在系统中不存在！';
    --    RETURN -1;
    --END; 
    --ELSE
    --BEGIN 
    --    SELECT  @MOId = MOId
    --    FROM    dbo.MO(NOLOCK)
    --    WHERE   MOName = '00' + @MOName;
    --END; 

    IF ISNULL(@MatIssueNo, '') <> ''
    BEGIN 
        IF NOT EXISTS ( SELECT  *
                        FROM    BrazilMatIssue(NOLOCK)
                        WHERE   MatIssueNo = ISNULL(@MatIssueNo, '') )
        BEGIN 
            SET @I_ReturnMessage = '发料单号在系统中不存在，请生成！';
            RETURN -1;
        END; 
    END;
    ELSE
    BEGIN 
        IF ISNULL(@IsNew, 0) = 0
            SET @MatIssueNo = @CustomerName + CONVERT(VARCHAR(8), GETDATE(), 112) + '001'; 
        ELSE
        BEGIN 
            SELECT  @CurrMatIssueNo = MatIssueNo
            FROM    dbo.BrazilMatIssue
            WHERE   MatIssueNo LIKE @CustomerName + CONVERT(VARCHAR(8), GETDATE(), 112) + '%';

            IF ISNULL(@CurrMatIssueNo, '') = ''
            BEGIN 
                SET @I_ReturnMessage = '该客户今天没有发料单，请取消连号选项，重新生成！';
                RETURN -1;
            END; 

            SET @MatIssueNo = @CustomerName + CONVERT(VARCHAR(8), GETDATE(), 112) + RIGHT('000' + CAST(CAST(RIGHT(@CurrMatIssueNo,
                                                                                                        3) AS INT) + 1 AS VARCHAR(20)),
                                                                                          3);
        END; 

        IF EXISTS ( SELECT  *
                    FROM    BrazilMatIssue(NOLOCK)
                    WHERE   MatIssueNo = ISNULL(@MatIssueNo, '') )
        BEGIN 
            SET @I_ReturnMessage = '该单号在系统中已经存在，请输入前一个单号，或者生成下一个单号！';
            RETURN -1;
        END; 
    END; 


    IF NOT EXISTS ( SELECT  BrazilMatIssueId
                    FROM    BrazilMatIssue
                    WHERE   BrazilMatIssueId = @I_PKId )
    BEGIN
        INSERT  INTO BrazilMatIssue ( BrazilMatIssueId, MatIssueNo, CustomerId, IssueFlag, IsCancel, CreateUserId,
                                      CreateDate,SAPPickNo,ModelName,PoNo,PickingFrom,MaterialIssuanceId )
        VALUES  ( @I_PKId, @MatIssueNo, @CustomerId, 0, 0, @I_OrBitUserId, GETDATE(),@SAPPickNo,
		          @ModelName,@PoNo,@PickingFrom,@MaterialIssuanceId );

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

        UPDATE  BrazilMatIssue
        SET     MatIssueNo = @MatIssueNo, CustomerId = @CustomerId,SAPPickNo = @SAPPickNo,
		       ModelName = @ModelName,PoNo=@PoNo,PickingFrom=@PickingFrom,MaterialIssuanceId = @MaterialIssuanceId
        WHERE   BrazilMatIssueId = @I_PKId;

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



