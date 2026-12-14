
-- =============================================
-- Author:		<1001714>
-- Create date: <06 30 2020  9:38PM>
-- Description:	为LineMatReturnLot创建保存过程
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
EXEC LineMatReturnLotSaveData
    @I_ReturnMessage = @p1 OUTPUT ,
    @I_IsNewRow = @p2 OUTPUT ,
    @I_ExceptionFieldName = @p3 OUTPUT ,
    @I_LanguageId = N'2' ,
    @I_OrBitUserId = N'SUR1000004TG' ,
    @I_OrBitUserName = N'1001942' ,
    @I_ResourceId = N'RES10000026Z' ,
    @I_ResourceName = N'PC-20190718SQDU' ,
    @I_PlugInCommand = N'LMRT' ,
    @I_SourcePKId = N'' ,
    @I_PKId = N'LMRL000000S0' ,
    @I_ParentPKId = N'LMRT000000TT' ,
    @I_Parameter = DEFAULT ,
    @ProductName = N'316JE695R31' ,
    @LotSN = N'JE695R3HB9LGS96Q26900' ,
    @WorkcenterName = N'Z307' ,
    @VendorCode = N'JHFS0' ,
    @VendorName = N'夏普1' ,
    @MatSize = N'69.5' ,
    @NGLocation = N'' ,
    @NGType = N'来料不良' ,
    @NGDesc = N'花/白/蓝/(屏B13)' ,
    @NGRemark = N'' ,
    @QCChecker = N'2001989' ,
    @QCCheckDate = '2020-07-01 10:59:59.163';
SELECT  @p1, @p2, @p3;

*/

CREATE PROCEDURE [dbo].[LineMatReturnLotSaveData]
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
    @NGDesc NVARCHAR(30) = '' ,
    @WorkcenterName VARCHAR(10) = '' ,
    @QCCheckDate DATETIME = NULL ,
    @CreateUserId CHAR(12) = '' ,
    @ProductionDateCode VARCHAR(20) = '' ,
    @MatSize VARCHAR(10) = '' ,
    @NGRemark NVARCHAR(50) = '' ,
    @LotSN VARCHAR(30) = '' ,
    @QCChecker VARCHAR(10) = '' ,
    @NGType NVARCHAR(10) = '' ,
    @VendorName NVARCHAR(20) = '' ,
    @ProductName VARCHAR(20) = '' ,
    @NGLocation NVARCHAR(10) = '' ,
    @VendorCode NVARCHAR(20) = ''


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
    DECLARE @PrintCount INT= 0;

    DECLARE @NGTypeInt INT = 0;
    SELECT  @NGTypeInt = CASE WHEN @NGType = '来料不良' THEN 1
                              WHEN @NGType = '来料破屏' THEN 2
                              WHEN @NGType = '制程不良' THEN 3
                              WHEN @NGType = '制程破屏' THEN 4
                              ELSE 5
                         END;
    DECLARE @TableNGtype INT = 0;

    SET @I_ReturnMessage = '';
    SET @I_IsNewRow = 0;
    SET @I_ExceptionFieldName = '';
    SET @ModifyObject = 'LineMatReturnLot';   --这里必须要是当前操作的表名
    SET @ModifyType = '';
	
    --SET @I_ReturnMessage = '不能修改！';
    --RETURN -1;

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

    IF NOT EXISTS ( SELECT  LineMatReturnLotId
                    FROM    LineMatReturnLot
                    WHERE   LineMatReturnLotId = @I_PKId )
    BEGIN

        SET @I_ReturnMessage = '不能插入！';
        RETURN -1;

        INSERT  INTO LineMatReturnLot ( NGDesc, WorkcenterName, QCCheckDate, CreateUserId, ProductionDateCode, MatSize,
                                        NGRemark, LotSN, QCChecker, NGType, VendorName, ProductName, NGLocation,
                                        LineMatReturnLotId )
        VALUES  ( @NGDesc, @WorkcenterName, @QCCheckDate, @CreateUserId, @ProductionDateCode, @MatSize, @NGRemark,
                  @LotSN, @QCChecker, @NGType, @VendorName, @ProductName, @NGLocation, @I_PKId );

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

        DECLARE @BoxNGType INT= 0; 
        DECLARE @LineMatReturnId VARCHAR(20)= '';

        SELECT  @PrintCount = ISNULL(a.PrintCount, 0), @BoxNGType = ISNULL(a.NGType, 0),
                @LineMatReturnId = ISNULL(a.LineMatReturnId, '')
        FROM    dbo.LineMatReturn a ( NOLOCK )
        INNER JOIN dbo.LineMatReturnLot b ( NOLOCK ) ON b.LineMatReturnId = a.LineMatReturnId
        WHERE   b.LineMatReturnLotId = @I_PKId;

        SELECT  @TableNGtype = NGType
        FROM    dbo.LineMatReturnLot
        WHERE   LineMatReturnLotId = @I_PKId;



        IF ISNULL(@BoxNGType, 0) <> ISNULL(@NGTypeInt, 0) AND ISNULL(@LineMatReturnId, '') <> ''
        BEGIN 

            IF ISNULL(@PrintCount, 0) > 0
            BEGIN 
                SET @I_ReturnMessage = '已经打印， 不能修改不良类别！';
                RETURN -1;
            END; 

            UPDATE  LineMatReturn
            SET     NGType = @NGTypeInt
            WHERE   LineMatReturnId = @LineMatReturnId;
        END; 

        --IF @NGTypeInt NOT IN ( 1, 2, 3, 4 )
        --BEGIN
        --    SET @I_ReturnMessage = '不良类别错误';
        --    RETURN -1;
        --END;

        --IF (
        --     @TableNGtype >= 1 AND @TableNGtype <= 2
        --   ) AND (
        --           @NGTypeInt >= 3 AND @NGTypeInt <= 4
        --         )
        --BEGIN
        --    SET @I_ReturnMessage = '不能从来料不良改成制程不良！';
        --    RETURN -1;
        --END;

        --IF (
        --     @TableNGtype >= 3 AND @TableNGtype <= 4
        --   ) AND (
        --           @NGTypeInt >= 1 AND @NGTypeInt <= 2
        --         )
        --BEGIN
        --    SET @I_ReturnMessage = '不能从制程不良改成来料不良！';
        --    RETURN -1;
        --END;

        UPDATE  LineMatReturnLot
        SET      NGType = @NGTypeInt, WorkcenterName = @WorkcenterName,
                VendorId = @VendorCode, VendorName = @VendorName, MatSize = @MatSize, NGLocation = @NGLocation,
                ProductionDateCode = @ProductionDateCode, NGDesc = @NGDesc, NGRemark = @NGRemark
        WHERE   LineMatReturnLotId = @I_PKId;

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




